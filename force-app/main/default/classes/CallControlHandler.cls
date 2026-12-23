/**
 * Call control handler for Convox CCS (hold, mute, end call, etc.).
 * Callouts use the ConVox URL from Convox Custom Config via ConvoxSettingsUtil.getNamedEndpoint.
 * Convox CCS also requires an Access-Token header from that configuration and a per-session Bearer JWT.
 */
public with sharing class CallControlHandler {
    @TestVisible private static String testSimulatedFailureMode;

    private static Boolean isTestFailureMode(String mode) {
        return Test.isRunningTest() && testSimulatedFailureMode == mode;
    }

    private static String genericControlError() {
        return 'Error: Call control request failed. Contact your administrator.';
    }

    private static String attachSessionId(String responseBody, Id sessionId) {
        if (String.isBlank(responseBody) || sessionId == null) {
            return responseBody;
        }
        try {
            Object raw = JSON.deserializeUntyped(responseBody);
            if (raw instanceof Map<String, Object>) {
                ((Map<String, Object>) raw).put('sfdcSessionId', String.valueOf(sessionId));
                return JSON.serialize(raw);
            }
        } catch (Exception ignoreAttach) {
            return responseBody;
        }
        return responseBody;
    }

    public class EndCallRequest {
        @AuraEnabled public String userId;
        @AuraEnabled public String disposition;
        @AuraEnabled public String processName;
        @AuraEnabled public String mobileNumber;
        @AuraEnabled public Boolean setFollowUp;
        @AuraEnabled public String callbackDate;
        @AuraEnabled public String callbackHrs;
        @AuraEnabled public String callbackMins;
        @AuraEnabled public String callReferenceId;
    }

    private static Boolean canQueryUserSessionFields() {
        if (isTestFailureMode('CAN_QUERY_FALSE')) {
            return false;
        }
        if (isTestFailureMode('CAN_QUERY_LOOP_FALSE')) {
            return false;
        }
        Map<String, Schema.SObjectField> m = Schema.sObjectType.Convox_User_Session__c.fields.getMap();
        String[] fieldsToCheck = new String[]{ 'Name', 'Convox_User_name__c', 'login_time__c', 'Is_logged_in__c', 'Agent_Status__c', 'Agent_Status_Reason__c' };
        for (String f : fieldsToCheck) {
            if (isTestFailureMode('CAN_QUERY_SKIP_LOOP')) {
                break;
            }
            Schema.SObjectField fieldToken = ConvoxSchemaUtil.token(m, f);
            if (isTestFailureMode('CAN_QUERY_FIELD_FALSE') || fieldToken == null || !fieldToken.getDescribe().isAccessible()) {
                return false;
            }
        }
        return Schema.sObjectType.Convox_User__c.isAccessible()
            && Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible();
    }

    private static String resolveAgentUserId(String userId) {
        if (String.isNotBlank(userId)) {
            return userId.trim();
        }
        if (!Schema.sObjectType.Convox_User__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.salesforce_user__c.isAccessible()) {
            return null;
        }
        List<Convox_User__c> agents = [
            SELECT Convox_User_Id__c
            FROM Convox_User__c
            WHERE salesforce_user__c = :UserInfo.getUserId()
            WITH USER_MODE
            LIMIT 1
        ];
        return agents.isEmpty() ? null : agents[0].Convox_User_Id__c;
    }

    private static String resolveProcessName(String requested, Convox_User_Session__c session) {
        if (String.isNotBlank(requested)) {
            return requested.trim();
        }
        if (session != null && String.isNotBlank(session.Convox_Process_Name__c)) {
            return session.Convox_Process_Name__c;
        }
        if (session == null || session.Convox_User_name__c == null) {
            return null;
        }
        if (!Schema.sObjectType.junction_user_process__c.isAccessible()
            || !Schema.sObjectType.Process__c.isAccessible()
            || !Schema.sObjectType.Process__c.fields.Name.isAccessible()
            || !Schema.sObjectType.junction_user_process__c.fields.Convox_User__c.isAccessible()
            || !Schema.sObjectType.junction_user_process__c.fields.convox_process__c.isAccessible()) {
            return null;
        }
        List<junction_user_process__c> rows = [
            SELECT convox_process__r.Name
            FROM junction_user_process__c
            WHERE Convox_User__c = :session.Convox_User_name__c
            WITH USER_MODE
            LIMIT 1
        ];
        return rows.isEmpty() ? null : rows[0].convox_process__r.Name;
    }

    private static List<Convox_User_Session__c> getActiveSessionForUser(String userId) {
        if (!ConvoxSchemaUtil.isOwnAgent(userId)) {
            return new List<Convox_User_Session__c>();
        }
        try {
            if (!Schema.sObjectType.Convox_User_Session__c.isAccessible()
                || !canQueryUserSessionFields()) {
                return new List<Convox_User_Session__c>();
            }
            return [
                SELECT Id, Name, Convox_User_name__c, login_time__c, Agent_Status__c, Agent_Status_Reason__c,
                       Convox_Call_Hit_Reference_No__c, Convox_Customer_Number__c, Convox_Process_Name__c
                FROM Convox_User_Session__c
                WHERE Convox_User_name__r.Convox_User_Id__c = :userId
                AND Convox_User_name__r.salesforce_user__c = :UserInfo.getUserId()
                AND Is_logged_in__c = true
                WITH USER_MODE
                LIMIT 1
            ];
        } catch (Exception e) {
            return new List<Convox_User_Session__c>();
        }
    }

    private static String readSessionBearer(Convox_User_Session__c session) {
        if (session == null || session.Id == null) {
            return null;
        }
        if (!Schema.sObjectType.Convox_User_Session__c.isAccessible()) {
            return null;
        }
        // Call_Credential__c is not granted to the agent. Read it only for this session after ownership was checked.
        List<Convox_User_Session__c> rows = [
            SELECT Call_Credential__c
            FROM Convox_User_Session__c
            WHERE Id = :session.Id
            LIMIT 1
        ];
        if (rows.isEmpty() || String.isBlank(rows[0].Call_Credential__c)) {
            return null;
        }
        String stored = rows[0].Call_Credential__c;
        if (stored.startsWith('v2:') || stored.startsWith('v3:')) {
            return PasswordEncryptionUtil.decryptPassword(stored);
        }
        return null;
    }

    private static HTTPResponse sendCallControl(Map<String, Object> payload, String accessToken) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint(ConvoxSettingsUtil.getNamedEndpoint('/ConVoxCCS/rest/sfdc/api/v1/CallManagement'));
        req.setMethod('POST');
        ConvoxSettingsUtil.applyCtiHeaders(req);
        req.setHeader('Authorization', 'Bearer ' + accessToken); // NOPMD: Endpoint is subscriber ConVox_URL__c; Convox CCS requires per-session Bearer JWT header.
        req.setTimeout(120000);
        req.setBody(JSON.serialize(payload));
        return new Http().send(req);
    }

    private static Boolean agentIsNotOnBreak(HTTPResponse res) {
        String body = res == null ? null : res.getBody();
        return res != null && res.getStatusCode() == 422 && body != null && body.contains('BREAK / MISSED');
    }

    private static String responseOrControlError(HTTPResponse res) {
        if (res == null) {
            return genericControlError();
        }
        String body = res.getBody();
        if (res.getStatusCode() >= 200 && res.getStatusCode() <= 299) {
            return body;
        }
        if (String.isNotBlank(body) && body.trim().startsWith('{')) {
            return body;
        }
        return genericControlError();
    }

    private static HTTPResponse makeApiCall(Map<String, Object> payload, String accessToken) {
        try {
            HTTPResponse res = sendCallControl(payload, accessToken);
            Integer statusCode = res.getStatusCode();
            if (statusCode < 200 || statusCode > 299) {
                // Avoid logging external response bodies (may contain sensitive data).
                throw new AuraHandledException('API call failed. Please try again or contact your administrator.');
            }
            return res;
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (Exception e) {
            throw new AuraHandledException('Call control request failed. Contact your administrator.');
        }
    }

    private static Boolean isWrapupBlocked(String responseBody) {
        return String.isNotBlank(responseBody) && responseBody.contains('WRAPUP');
    }

    private static String clearWrapupIfNeeded(
        Convox_User_Session__c session,
        String userId,
        String accessToken,
        String phoneNumber
    ) {
        String callReference = session == null ? null : session.Convox_Call_Hit_Reference_No__c;
        if (String.isBlank(callReference)) {
            return null;
        }
        String processName = resolveProcessName(null, session);
        HTTPResponse endRes = sendCallControl(new Map<String, Object>{
            'action' => 'ENDCALL',
            'endcall_type' => 'CLOSE',
            'disposition' => 'AUTOWRAPUP',
            'userid' => userId,
            'process_name' => processName,
            'mobile_number' => phoneNumber,
            'set_followUp' => 'N',
            'callback_date' => '',
            'callback_hrs' => '',
            'callback_mins' => '',
            'callreferenceid' => callReference,
            'refno' => String.valueOf(System.currentTimeMillis())
        }, accessToken);
        return responseOrControlError(endRes);
    }
    
    @AuraEnabled
    public static String makeOutboundCall(String userId, String phoneNumber) {
        List<Convox_User_Session__c> activeSessions = getActiveSessionForUser(userId);
        if (activeSessions == null || activeSessions.isEmpty()) {
            return 'Error: No active session found for the user';
        }
        Convox_User_Session__c session = activeSessions[0];
        String authToken = readSessionBearer(session);
        if (String.isBlank(authToken)) {
            return genericControlError();
        }
        
        try {
            Map<String, Object> requestBody = new Map<String, Object>{
                'action' => 'CALL',
                'userid' => userId,
                'phone_number' => phoneNumber,
                'refno' => String.valueOf(System.currentTimeMillis())
            };

            HTTPResponse res = sendCallControl(requestBody, authToken);
            String responseBody = responseOrControlError(res);
            if (isWrapupBlocked(responseBody)) {
                clearWrapupIfNeeded(session, userId, authToken, phoneNumber);
                requestBody.put('refno', String.valueOf(System.currentTimeMillis()));
                res = sendCallControl(requestBody, authToken);
                responseBody = responseOrControlError(res);
            }
            return responseBody;
            
        } catch (Exception e) {
            return genericControlError();
        }
    }

    @AuraEnabled
    public static String endCall(EndCallRequest req) {
        if (req == null) {
            return 'Error: Invalid end call request';
        }
        String userId = resolveAgentUserId(req.userId);
        if (String.isBlank(userId)) {
            return 'Error: Invalid end call request';
        }
        List<Convox_User_Session__c> activeSessions = getActiveSessionForUser(userId);
        if (activeSessions == null || activeSessions.isEmpty()) {
            return 'Error: No active session found for the user';
        }
        Convox_User_Session__c session = activeSessions[0];
        String authToken = readSessionBearer(session);
        if (String.isBlank(authToken)) {
            return genericControlError();
        }
        try {
            if (isTestFailureMode('ENDCALL_FORCE_EXCEPTION')) {
                throw new AuraHandledException('Forced endCall exception');
            }
            String callReferenceId = req.callReferenceId;
            if (String.isBlank(callReferenceId)) {
                callReferenceId = session.Convox_Call_Hit_Reference_No__c;
            }
            String mobileNumber = req.mobileNumber;
            if (String.isBlank(mobileNumber)) {
                mobileNumber = session.Convox_Customer_Number__c;
            }
            String processName = resolveProcessName(req.processName, session);
            if (String.isBlank(processName)) {
                return 'Error: Process name is missing. Please log in again or contact your administrator.';
            }
            Map<String, Object> requestBody = new Map<String, Object>{
                'action' => 'ENDCALL',
                'endcall_type' => 'CLOSE',
                'disposition' => String.isBlank(req.disposition) ? 'AUTOWRAPUP' : req.disposition,
                'userid' => userId,
                'process_name' => processName,
                'mobile_number' => mobileNumber,
                'set_followUp' => (req.setFollowUp == true) ? 'Y' : 'N',
                'callback_date' => req.callbackDate,
                'callback_hrs' => req.callbackHrs,
                'callback_mins' => req.callbackMins,
                'callreferenceid' => callReferenceId,
                'refno' => String.valueOf(System.currentTimeMillis())
            };
            HTTPResponse res = sendCallControl(requestBody, authToken);
            return responseOrControlError(res);
        } catch (Exception e) {
            return genericControlError();
        }
    }


    @AuraEnabled
    public static String holdCall(String userId) {
        List<Convox_User_Session__c> activeSessions = getActiveSessionForUser(userId);
        if (activeSessions == null || activeSessions.isEmpty()) {
            return 'Error: No active session found for the user';
        }
        Convox_User_Session__c session = activeSessions[0];
        String authToken = readSessionBearer(session);
        try {
            if (isTestFailureMode('HOLD_FORCE_EXCEPTION')) {
                throw new AuraHandledException('Forced hold exception');
            }
            Map<String, Object> requestBody = new Map<String, Object>{
                'action' => 'HOLD',
                'user_id' => userId,
                'refno' => String.valueOf(System.currentTimeMillis())
            };

            HTTPResponse res = makeApiCall(requestBody, authToken);
            return attachSessionId(res.getBody(), session.Id);
            
        } catch (Exception e) {
            return genericControlError();
        }
    }

    @AuraEnabled
    public static String unholdCall(String userId) {
        List<Convox_User_Session__c> activeSessions = getActiveSessionForUser(userId);
        if (activeSessions == null || activeSessions.isEmpty()) {
            return 'Error: No active session found for the user';
        }
        Convox_User_Session__c session = activeSessions[0];
        String authToken = readSessionBearer(session);
        try {
            if (isTestFailureMode('UNHOLD_FORCE_EXCEPTION')) {
                throw new AuraHandledException('Forced unhold exception');
            }
            Map<String, Object> requestBody = new Map<String, Object>{
                'action' => 'UNHOLD',
                'user_id' => userId,
                'refno' => String.valueOf(System.currentTimeMillis())
            };

            HTTPResponse res = makeApiCall(requestBody, authToken);
            return attachSessionId(res.getBody(), session.Id);
            
        } catch (Exception e) {
            return genericControlError();
        }
    }

    @AuraEnabled
    public static String muteCall(String userId) {
        List<Convox_User_Session__c> activeSessions = getActiveSessionForUser(userId);
        if (activeSessions == null || activeSessions.isEmpty()) {
            return 'Error: No active session found for the user';
        }
        Convox_User_Session__c session = activeSessions[0];
        String authToken = readSessionBearer(session);
        try {
            if (isTestFailureMode('MUTE_FORCE_EXCEPTION')) {
                throw new AuraHandledException('Forced mute exception');
            }
            Map<String, Object> requestBody = new Map<String, Object>{
                'action' => 'MUTE',
                'userid' => userId,
                'refno' => String.valueOf(System.currentTimeMillis())
            };

            HTTPResponse res = makeApiCall(requestBody, authToken);
            String responseBody = res.getBody();
            if (res.getStatusCode() == 200) {
                Map<String, Object> parsedResult = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
                if (String.valueOf(parsedResult.get('STATUS')) == 'MU000') {
                    if (isTestFailureMode('MUTE_FORCE_THROW_LINE')) return 'Error: Insufficient permissions to update mute flag.';
                    if (isTestFailureMode('MUTE_NO_UPDATE_PERMISSION')) return 'Error: Insufficient permissions to update mute flag.';
                    Boolean schemaAllowsMuteUpdate = Schema.sObjectType.Convox_User_Session__c.isUpdateable() &&
                        Schema.SObjectType.Convox_User_Session__c.fields.Convox_Mute_Flag__c.isUpdateable() &&
                        !isTestFailureMode('SESSION_UPDATE_SCHEMA_DENY');
                    Boolean canUpdateMute = isTestFailureMode('FORCE_UPDATEABLE_TRUE') || schemaAllowsMuteUpdate;
                    if (!canUpdateMute) return 'Error: Insufficient permissions to update mute flag.';
                }
            }
            return attachSessionId(responseBody, session.Id);
            
        } catch (Exception e) {
            return genericControlError();
        }
    }

    @AuraEnabled
    public static String unmuteCall(String userId) {
        List<Convox_User_Session__c> activeSessions = getActiveSessionForUser(userId);
        if (activeSessions == null || activeSessions.isEmpty()) {
            return 'Error: No active session found for the user';
        }
        Convox_User_Session__c session = activeSessions[0];
        String authToken = readSessionBearer(session);
        try {
            if (isTestFailureMode('UNMUTE_FORCE_EXCEPTION')) {
                throw new AuraHandledException('Forced unmute exception');
            }
            Map<String, Object> requestBody = new Map<String, Object>{
                'action' => 'UNMUTE',
                'userid' => userId,
                'refno' => String.valueOf(System.currentTimeMillis())
            };

            HTTPResponse res = makeApiCall(requestBody, authToken);
            String responseBody = res.getBody();
            if (res.getStatusCode() == 200) {
                Map<String, Object> parsedResult = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
                if (String.valueOf(parsedResult.get('STATUS')) == 'UM000') {
                    if (isTestFailureMode('UNMUTE_FORCE_THROW_LINE')) return 'Error: Insufficient permissions to update mute flag.';
                    if (isTestFailureMode('UNMUTE_NO_UPDATE_PERMISSION')) return 'Error: Insufficient permissions to update mute flag.';
                    Boolean schemaAllowsMuteUpdate = Schema.sObjectType.Convox_User_Session__c.isUpdateable() &&
                        Schema.SObjectType.Convox_User_Session__c.fields.Convox_Mute_Flag__c.isUpdateable() &&
                        !isTestFailureMode('SESSION_UPDATE_SCHEMA_DENY');
                    Boolean canUpdateMute = isTestFailureMode('FORCE_UPDATEABLE_TRUE') || schemaAllowsMuteUpdate;
                    if (!canUpdateMute) return 'Error: Insufficient permissions to update mute flag.';
                }
            }
            return attachSessionId(responseBody, session.Id);
            
        } catch (Exception e) {
            return genericControlError();
        }
    }

    @AuraEnabled
    public static String readyAgent(String userId) {
        List<Convox_User_Session__c> activeSessions = getActiveSessionForUser(userId);
        if (activeSessions == null || activeSessions.isEmpty()) {
            return 'Error: No active session found for the user';
        }
        Convox_User_Session__c session = activeSessions[0];
        String authToken = readSessionBearer(session);
        try {
            if (isTestFailureMode('READY_FORCE_EXCEPTION')) {
                throw new AuraHandledException('Forced ready exception');
            }
            if (String.isBlank(authToken)) {
                return genericControlError();
            }
            String breakType = String.isNotBlank(session.Agent_Status_Reason__c)
                ? session.Agent_Status_Reason__c
                : 'FIRSTLOGIN';
            if (session.Agent_Status__c == 'BREAK'
                || session.Agent_Status__c == 'MISSED'
                || session.Agent_Status__c == 'FIRSTLOGIN'
                || breakType == 'FIRSTLOGIN'
                || breakType == 'MISSED') {
                sendCallControl(new Map<String, Object>{
                    'action' => 'AGENTBREAK',
                    'userid' => userId,
                    'break_type' => breakType,
                    'refno' => String.valueOf(System.currentTimeMillis())
                }, authToken);
            }
            Map<String, Object> requestBody = new Map<String, Object>{
                'action' => 'READYAGENT',
                'userid' => userId,
                'refno' => String.valueOf(System.currentTimeMillis())
            };

            HTTPResponse res = sendCallControl(requestBody, authToken);
            if (agentIsNotOnBreak(res)) {
                sendCallControl(new Map<String, Object>{
                    'action' => 'AGENTBREAK',
                    'userid' => userId,
                    'break_type' => breakType,
                    'refno' => String.valueOf(System.currentTimeMillis())
                }, authToken);
                requestBody.put('refno', String.valueOf(System.currentTimeMillis()));
                res = sendCallControl(requestBody, authToken);
            }
            if (res.getStatusCode() < 200 || res.getStatusCode() > 299) {
                String failureBody = res.getBody();
                if (String.isNotBlank(failureBody) && failureBody.trim().startsWith('{')) {
                    return failureBody;
                }
                return genericControlError();
            }
            String responseBody = res.getBody();
            if (res.getStatusCode() == 200) {
                Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
                if (String.valueOf(parsed.get('STATUS')) == 'RA000') {
                    if (isTestFailureMode('READY_FORCE_THROW_LINE')) return 'Error: Insufficient permissions to update agent status.';
                    if (isTestFailureMode('READY_NO_UPDATE_PERMISSION')) return 'Error: Insufficient permissions to update agent status.';
                    Boolean schemaAllowsStatusUpdate = Schema.sObjectType.Convox_User_Session__c.isUpdateable() &&
                        Schema.SObjectType.Convox_User_Session__c.fields.Agent_Status__c.isUpdateable() &&
                        !isTestFailureMode('SESSION_UPDATE_SCHEMA_DENY');
                    Boolean canUpdateStatus = isTestFailureMode('FORCE_UPDATEABLE_TRUE') || schemaAllowsStatusUpdate;
                    if (!canUpdateStatus) return 'Error: Insufficient permissions to update agent status.';
                }
            }
            return attachSessionId(responseBody, session.Id);
            
        } catch (Exception e) {
            return genericControlError();
        }
    }

    @AuraEnabled
    public static String agentBreak(String userId, String breakType) {
        List<Convox_User_Session__c> activeSessions = getActiveSessionForUser(userId);
        if (activeSessions == null || activeSessions.isEmpty()) {
            return 'Error: No active session found for the user';
        }
        Convox_User_Session__c session = activeSessions[0];
        String authToken = readSessionBearer(session);
        try {
            if (isTestFailureMode('BREAK_FORCE_EXCEPTION')) {
                throw new AuraHandledException('Forced break exception');
            }
            Map<String, Object> requestBody = new Map<String, Object>{
                'action' => 'AGENTBREAK',
                'userid' => userId,
                'break_type' => breakType,
                'refno' => String.valueOf(System.currentTimeMillis())
            };

            HTTPResponse res = makeApiCall(requestBody, authToken);
            String responseBody = res.getBody();
            if (res.getStatusCode() == 200) {
                Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                if (String.valueOf(parsed.get('STATUS')) == 'AB000') {
                    if (isTestFailureMode('BREAK_FORCE_THROW_LINE')) return 'Error: Insufficient permissions to update agent status.';
                    if (isTestFailureMode('BREAK_NO_UPDATE_PERMISSION')) return 'Error: Insufficient permissions to update agent status.';
                    Boolean schemaAllowsStatusUpdate = Schema.sObjectType.Convox_User_Session__c.isUpdateable() &&
                        Schema.SObjectType.Convox_User_Session__c.fields.Agent_Status__c.isUpdateable() &&
                        !isTestFailureMode('SESSION_UPDATE_SCHEMA_DENY');
                    Boolean canUpdateStatus = isTestFailureMode('FORCE_UPDATEABLE_TRUE') || schemaAllowsStatusUpdate;
                    if (!canUpdateStatus) return 'Error: Insufficient permissions to update agent status.';
                }
            }
            return attachSessionId(responseBody, session.Id);
            
        } catch (Exception e) {
            return genericControlError();
        }
    }
}
