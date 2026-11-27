public with sharing class ConvoxSetupDiagnosticsController {
    public class Result {
        @AuraEnabled public Boolean settingsConfigured;
        @AuraEnabled public Boolean tokenConfigured;
        @AuraEnabled public Integer processCount;
        @AuraEnabled public Integer queueCount;
        @AuraEnabled public Integer activeAgentCount;
        @AuraEnabled public Integer mappedAgentCount;
        @AuraEnabled public Integer synchronizedCallCount;
        @AuraEnabled public List<String> incomingLookupPriority;
    }
    public class ConnectionResult {
        @AuraEnabled public Boolean success;
        @AuraEnabled public Integer statusCode;
        @AuraEnabled public Long elapsedMs;
        @AuraEnabled public Datetime testedAt;
        @AuraEnabled public String host;
        @AuraEnabled public String message;
    }
    @AuraEnabled(cacheable=true) public static Result runChecks() {
        Result r=new Result(); r.settingsConfigured=false; r.tokenConfigured=false;
        List<ConvoxCustomConfig__c> rows=[SELECT ConVox_URL__c FROM ConvoxCustomConfig__c ORDER BY LastModifiedDate DESC LIMIT 1];
        if(!rows.isEmpty()){r.settingsConfigured=String.isNotBlank(rows[0].ConVox_URL__c);}
        try { r.tokenConfigured = String.isNotBlank(ConvoxSettingsUtil.getAccessToken()); } catch (Exception ignored) { r.tokenConfigured = false; }
        r.processCount=[SELECT COUNT() FROM Process__c];
        r.queueCount=[SELECT COUNT() FROM Convox_Queue__c];
        r.activeAgentCount=[SELECT COUNT() FROM Convox_User__c];
        r.mappedAgentCount=[SELECT COUNT() FROM Convox_User__c WHERE salesforce_user__c!=null AND Convox_User_Id__c!=null];
        r.synchronizedCallCount=[SELECT COUNT() FROM Task WHERE Convox_Call_Reference__c!=null];
        r.incomingLookupPriority = new List<String>();
        return r;
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getOperationalLogs() {
        List<Map<String, Object>> logs = new List<Map<String, Object>>();
        Datetime cutoff = System.now().addDays(-7);
        if (Schema.sObjectType.Convox_User_Session_History__c.isAccessible()) {
            for (Convox_User_Session_History__c item : [
                SELECT Id, Agent_Status__c, Agent_Status_Reason__c,
                       Convox_Call_Hit_Reference_No__c, Convox_Last_Updated_Time__c,
                       Convox_User_name__r.Convox_User_Id__c
                FROM Convox_User_Session_History__c
                WHERE Convox_Last_Updated_Time__c >= :cutoff
                ORDER BY Convox_Last_Updated_Time__c DESC NULLS LAST, CreatedDate DESC LIMIT 150
            ]) logs.add(logRow(item.Id, 'Agent Status Sync', 'Status transition', 'Success',
                item.Convox_User_name__r?.Convox_User_Id__c, item.Convox_Call_Hit_Reference_No__c,
                item.Convox_Last_Updated_Time__c,
                String.isBlank(item.Agent_Status__c) ? 'Session event recorded' : item.Agent_Status__c + (String.isBlank(item.Agent_Status_Reason__c) ? '' : ' — ' + item.Agent_Status_Reason__c)));
        }
        for (Task callTask : [
            SELECT Id, Status, WhoId, WhatId, Owner.Name, Convox_Call_Reference__c,
                   Convox_Call_Start_Time__c, CreatedDate
            FROM Task WHERE Convox_Call_Reference__c != null
                AND (Convox_Call_Start_Time__c >= :cutoff OR (Convox_Call_Start_Time__c = null AND CreatedDate >= :cutoff))
            ORDER BY Convox_Call_Start_Time__c DESC NULLS LAST, CreatedDate DESC LIMIT 150
        ]) logs.add(logRow(callTask.Id, 'Incoming Call & Task', callTask.WhoId != null || callTask.WhatId != null ? 'Lookup matched' : 'Task synchronized',
            'Success', callTask.Owner?.Name, callTask.Convox_Call_Reference__c,
            callTask.Convox_Call_Start_Time__c == null ? callTask.CreatedDate : callTask.Convox_Call_Start_Time__c,
            callTask.Status));
        if (FeatureManagement.checkPermission('Convox_Admin_Configuration') && Schema.sObjectType.Convox_Api_Log__c.isAccessible()) {
            List<Convox_Api_Log__c> apiLogs = [
                SELECT Id, Module__c, Operation__c, Status__c, Correlation_Id__c,
                    Http_Status__c, Occurred_At__c, Details__c
                FROM Convox_Api_Log__c WHERE Occurred_At__c >= :cutoff ORDER BY Occurred_At__c DESC LIMIT 150
            ];
            apiLogs = (List<Convox_Api_Log__c>)Security.stripInaccessible(AccessType.READABLE, apiLogs).getRecords();
            for (Convox_Api_Log__c item : apiLogs) {
                if (String.isBlank(item.Details__c)) continue;
                try {
                    ConvoxApiLog.Entry entry = (ConvoxApiLog.Entry)JSON.deserialize(item.Details__c, ConvoxApiLog.Entry.class);
                    Map<String,Object> row = logRow(item.Id, item.Module__c, item.Operation__c, item.Status__c,
                        entry.actorName, item.Correlation_Id__c, item.Occurred_At__c,
                        entry.httpStatus == null ? entry.error : 'HTTP ' + entry.httpStatus + ' · ' + entry.elapsedMs + ' ms');
                    row.put('httpStatus', entry.httpStatus);
                    row.put('apiDetails', JSON.deserializeUntyped(item.Details__c));
                    logs.add(row);
                } catch (Exception ignored) { /* A malformed log must not hide the remaining activity. */ }
            }
        }
        logs.sort(new LogTimeComparator());
        while (logs.size() > 200) logs.remove(logs.size() - 1);
        return logs;
    }

    private static Map<String, Object> logRow(Id idValue, String module, String operation, String status,
        String agent, String reference, Datetime eventTime, String message) {
        return new Map<String, Object>{ 'id' => idValue, 'module' => module, 'operation' => operation,
            'status' => status, 'agent' => agent, 'reference' => reference, 'eventTime' => eventTime,
            'message' => message };
    }
    private class LogTimeComparator implements Comparator<Map<String, Object>> {
        public Integer compare(Map<String, Object> left, Map<String, Object> right) {
            Datetime l = (Datetime) left.get('eventTime'); Datetime r = (Datetime) right.get('eventTime');
            if (l == r) return 0; if (l == null) return 1; if (r == null) return -1;
            return l > r ? -1 : 1;
        }
    }

    @AuraEnabled
    public static ConnectionResult testConnection() {
        ConnectionResult result = new ConnectionResult();
        result.testedAt = System.now();
        Long startedAt = System.currentTimeMillis();
        try {
            String baseUrl = ConvoxSettingsUtil.getBaseUrl();
            result.host = new Url(baseUrl).getHost();
            HttpRequest request = new HttpRequest();
            request.setEndpoint(baseUrl);
            request.setMethod('HEAD');
            request.setHeader('Access-Token', ConvoxSettingsUtil.getAccessToken());
            request.setTimeout(15000);
            HttpResponse response = ConvoxApiLog.send(request, 'Connection Test');
            result.statusCode = response.getStatusCode();
            result.success = result.statusCode >= 200 && result.statusCode < 400;
            result.message = result.success
                ? 'ConVox host is reachable from Salesforce.'
                : 'ConVox returned HTTP ' + result.statusCode + '. Verify the URL, token and server configuration.';
        } catch (Exception ignored) {
            result.success = false;
            result.message = 'Connection failed. Verify Settings, Remote Site Settings, DNS/TLS and ConVox availability.';
        }
        result.elapsedMs = System.currentTimeMillis() - startedAt;
        return result;
    }

}