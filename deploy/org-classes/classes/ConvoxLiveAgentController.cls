public with sharing class ConvoxLiveAgentController {
    @AuraEnabled
    public static Map<String, Object> getLiveAgents() {
        try {
            List<Convox_User__c> agents = [
                SELECT Id, Convox_User_Id__c
                FROM Convox_User__c
                WHERE salesforce_user__c = :UserInfo.getUserId() AND Active__c = true
                LIMIT 1
            ];
            if (agents.isEmpty()) return failure('Map this Salesforce user to a ConVox agent.');
            List<Convox_User_Session__c> sessions = [
                SELECT Call_Credential__c
                FROM Convox_User_Session__c
                WHERE Convox_User_name__c = :agents[0].Id AND Is_logged_in__c = true
                LIMIT 1
            ];
            if (sessions.isEmpty()) return failure('Log in to ConVoxCTI to see live agents.');
            Map<String, String> namesByAgent = salesforceNamesByAgent();
            return normalize(
                callLiveAgents(agents[0].Convox_User_Id__c, sessionToken(sessions[0]), namesByAgent.keySet()),
                namesByAgent
            );
        } catch (Exception ex) {
            return failure(ex.getMessage());
        }
    }

    private static String sessionToken(Convox_User_Session__c session) {
        String stored = session.Call_Credential__c;
        if (String.isBlank(stored) || (!stored.startsWith('v2:') && !stored.startsWith('v3:'))) {
            return '';
        }
        return PasswordEncryptionUtil.decryptPassword(stored);
    }

    private static Map<String, String> salesforceNamesByAgent() {
        Map<String, String> names = new Map<String, String>();
        for (Convox_User__c agent : [
            SELECT Convox_User_Id__c, salesforce_user__r.Name
            FROM Convox_User__c
            WHERE Active__c = true AND salesforce_user__c != null AND Convox_User_Id__c != null
            WITH SYSTEM_MODE
        ]) {
            names.put(
                agent.Convox_User_Id__c.trim().toLowerCase(),
                agent.salesforce_user__r == null ? '' : agent.salesforce_user__r.Name
            );
        }
        return names;
    }

    private static String callLiveAgents(String userId, String accessToken, Set<String> mappedAgents) {
        HttpRequest request = new HttpRequest();
        request.setEndpoint(ConvoxSettingsUtil.getNamedEndpoint('/ConVoxCCS/rest/sfdc/api/v1/CallManagement'));
        request.setMethod('POST');
        request.setHeader('Content-Type', 'application/json');
        request.setHeader('Access-Token', ConvoxSettingsUtil.getAccessToken());
        request.setHeader('Authorization', 'Bearer ' + accessToken);
        request.setTimeout(120000);
        request.setBody(JSON.serialize(new Map<String, Object>{
            'action' => 'LISTLIVEAGENTS',
            'userid' => userId,
            'mappedAgents' => new List<String>(mappedAgents),
            'refno' => String.valueOf(System.currentTimeMillis())
        }));
        HttpResponse response = ConvoxApiLog.send(request, 'Live Agents');
        if (response.getStatusCode() < 200 || response.getStatusCode() > 299) {
            return JSON.serialize(new Map<String, String>{
                'STATUS' => 'LA500',
                'MESSAGE' => 'ConVox did not return live agents.'
            });
        }
        return response.getBody();
    }

    private static Map<String, Object> normalize(String body, Map<String, String> namesByAgent) {
        Set<String> mappedAgents = namesByAgent.keySet();
        Object parsed = JSON.deserializeUntyped(body);
        if (!(parsed instanceof Map<String, Object>)) return failure('ConVox did not return live agent data.');
        Map<String, Object> payload = (Map<String, Object>) parsed;
        if ((String) payload.get('STATUS') != 'LA000') {
            String message = (String) payload.get('MESSAGE');
            return failure(String.isBlank(message) ? 'Live agents are not available.' : message);
        }
        List<Object> rows = payload.get('agents') instanceof List<Object>
            ? (List<Object>) payload.get('agents') : new List<Object>();
        Set<String> masked = maskedProcessNames();
        List<Object> mappedRows = new List<Object>();
        Map<String, Integer> summary = new Map<String, Integer>{
            'totalAgents' => 0, 'login' => 0, 'notLogin' => 0, 'idle' => 0, 'onCall' => 0,
            'ringing' => 0, 'dialing' => 0, 'wrapup' => 0, 'break' => 0, 'missed' => 0,
            'conference' => 0, 'hold' => 0, 'mute' => 0, 'outbound' => 0
        };
        for (Object item : rows) {
            if (!(item instanceof Map<String, Object>)) continue;
            Map<String, Object> row = (Map<String, Object>) item;
            String agentId = row.get('agentId') == null ? '' : String.valueOf(row.get('agentId')).trim().toLowerCase();
            if (String.isBlank(agentId) || !mappedAgents.contains(agentId)) continue;
            if (masked.contains((String) row.get('process'))) row.put('phone', maskPhone((String) row.get('phone')));
            String salesforceName = namesByAgent.get(agentId);
            if (String.isNotBlank(salesforceName)) row.put('salesforceName', salesforceName);
            mappedRows.add(row);
            Boolean loggedIn = row.get('loggedIn') == true;
            String status = row.get('status') == null ? '' : String.valueOf(row.get('status')).toUpperCase();
            summary.put('totalAgents', summary.get('totalAgents') + 1);
            summary.put(loggedIn ? 'login' : 'notLogin', summary.get(loggedIn ? 'login' : 'notLogin') + 1);
            if (status == 'IDLE') summary.put('idle', summary.get('idle') + 1);
            else if (status == 'ONCALL') summary.put('onCall', summary.get('onCall') + 1);
            else if (status == 'RINGING') summary.put('ringing', summary.get('ringing') + 1);
            else if (status == 'DIALING') summary.put('dialing', summary.get('dialing') + 1);
            else if (status == 'WRAPUP') summary.put('wrapup', summary.get('wrapup') + 1);
            else if (status == 'BREAK') summary.put('break', summary.get('break') + 1);
            else if (status == 'MISSED') summary.put('missed', summary.get('missed') + 1);
            if (row.get('conference') == true) summary.put('conference', summary.get('conference') + 1);
            if (row.get('hold') == true) summary.put('hold', summary.get('hold') + 1);
            if (row.get('mute') == true) summary.put('mute', summary.get('mute') + 1);
            if (row.get('outbound') == true) summary.put('outbound', summary.get('outbound') + 1);
        }
        return new Map<String, Object>{
            'ok' => true,
            'message' => '',
            'summary' => summary,
            'agents' => mappedRows
        };
    }

    private static Map<String, Object> failure(String message) {
        return new Map<String, Object>{
            'ok' => false,
            'message' => message,
            'summary' => new Map<String, Object>(),
            'agents' => new List<Object>()
        };
    }

    private static Set<String> maskedProcessNames() {
        Set<String> names = new Set<String>();
        for (Process__c processRecord : [
            SELECT Name, convox_Process_Name__c
            FROM Process__c
            WHERE Number_Masking__c = true
        ]) {
            if (String.isNotBlank(processRecord.Name)) names.add(processRecord.Name);
            if (String.isNotBlank(processRecord.convox_Process_Name__c)) names.add(processRecord.convox_Process_Name__c);
        }
        return names;
    }

    private static String maskPhone(String phone) {
        if (String.isBlank(phone) || phone.length() <= 5) return phone;
        return phone.substring(0, 2) + 'X'.repeat(phone.length() - 6) + phone.substring(phone.length() - 4);
    }
}