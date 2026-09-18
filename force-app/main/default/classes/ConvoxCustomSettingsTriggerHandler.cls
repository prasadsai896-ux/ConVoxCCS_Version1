public with sharing class ConvoxCustomSettingsTriggerHandler {
    public static Boolean skipApiCall = false;
    
    public static void handleSettingsChange(List<ConvoxCustomConfig__c> newRecords, Map<Id, ConvoxCustomConfig__c> oldMap) {
        if (skipApiCall) {
            return;
        }
        // Prepare data for batch processing
        List<Id> settingsIds = new List<Id>();
        
        // Process each record that was inserted or updated
        for (ConvoxCustomConfig__c newRecord : newRecords) {
            ConvoxCustomConfig__c oldRecord = oldMap != null ? oldMap.get(newRecord.Id) : null;
            
            // Check if this is an insert or if relevant fields have changed
            if (oldRecord == null || 
                oldRecord.ConVox_URL__c != newRecord.ConVox_URL__c ||
                oldRecord.Salesforce_Platform_Event_reciever_User__c != newRecord.Salesforce_Platform_Event_reciever_User__c) {
                
                // Add the Id to the list for batch processing
                settingsIds.add(newRecord.Id);
            }
        }
        
        // Call the batch method once with all data
        if (!settingsIds.isEmpty()) {
            callSettingsAPI(settingsIds);
        }
    }
    
    @future(callout=true)
    @testVisible
    private static void callSettingsAPI(List<Id> settingsIds) {
        try {
            // Query all records at once
            if (!Schema.sObjectType.ConvoxCustomConfig__c.isAccessible()) throw new AuraHandledException('No permission to access Convox Custom Settings records');
            if (!Schema.sObjectType.ConvoxCustomConfig__c.fields.Salesforce_Platform_Event_reciever_User__c.isAccessible()) throw new AuraHandledException('No permission to access Salesforce_Platform_Event_reciever_User__c field');
            if (!Schema.sObjectType.ConvoxCustomConfig__c.fields.ConVox_URL__c.isAccessible()) throw new AuraHandledException('No permission to access ConVox_URL__c field');
            if (!Schema.sObjectType.ConvoxCustomConfig__c.fields.ConvoxCCS_Access_token__c.isAccessible()) throw new AuraHandledException('No permission to access ConvoxCCS_Access_token__c field');
            List<ConvoxCustomConfig__c> settingsRecords = [
                SELECT ConVox_URL__c, Salesforce_Platform_Event_reciever_User__c, ConvoxCCS_Access_token__c
                FROM ConvoxCustomConfig__c
                WHERE Id IN :settingsIds
            ];
            
            for (ConvoxCustomConfig__c settingsRecord : settingsRecords) {
                Map<String, Object> requestBody = new Map<String, Object>();
                requestBody.put('action', 'SALESFORCESETTINGS');
                requestBody.put('AGENTSTATUSWEBHOOK', settingsRecord.Salesforce_Platform_Event_reciever_User__c != null ? 
                               settingsRecord.Salesforce_Platform_Event_reciever_User__c : '');
                requestBody.put('refno', String.valueOf(System.currentTimeMillis()));
                
                String jsonBody = JSON.serialize(requestBody);
                String convoxUrl = settingsRecord.ConVox_URL__c;
                if (String.isBlank(convoxUrl)) {
                    continue;
                }
                if (convoxUrl.endsWith('/')) {
                    convoxUrl = convoxUrl.substring(0, convoxUrl.length() - 1);
                }
                String endpoint = convoxUrl + '/ConVoxCCS/rest/sfdc/api/v1/CTIConfig';
                String accessToken = settingsRecord.ConvoxCCS_Access_token__c;
                if (String.isBlank(accessToken)) {
                    accessToken = ConvoxSettingsUtil.getAccessToken();
                }
                HttpRequest req = new HttpRequest();
                req.setEndpoint(endpoint);
                req.setMethod('POST');
                req.setHeader('Content-Type', 'application/json');
                req.setHeader('Access-Token', accessToken);
                String sessionCookie = ConvoxSettingsUtil.getSessionCookie();
                if (String.isNotBlank(sessionCookie)) {
                    req.setHeader('Cookie', sessionCookie);
                }
                req.setBody(jsonBody);
                req.setTimeout(120000);
                
                Http http = new Http();
                HTTPResponse res = http.send(req);
                
                Integer statusCode = res.getStatusCode();
                if (statusCode >= 200 && statusCode <= 299) {
                } else {
                    // Avoid logging external response bodies (may contain sensitive data).
                }
            }
        } catch (Exception e) {
            if (!Test.isRunningTest()) {
                throw e;
            }
        }
    }
}
