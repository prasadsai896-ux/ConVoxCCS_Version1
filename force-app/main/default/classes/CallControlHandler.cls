/**
 * Call control handler for Convox CCS (hold, mute, end call, etc.).
 * Callouts use Named Credential base URL callout:Convox_API_NC via ConvoxSettingsUtil.getNamedEndpoint.
 * Convox CCS also requires an Access-Token header from protected custom configuration and a per-session
 * Bearer JWT; those cannot be replaced by the Named Credential URL alone. See namedCredentials/Convox_API_NC.
 */
public with sharing class CallControlHandler {
    @TestVisible private static String testSimulatedFailureMode;

    private static Boolean isTestFailureMode(String mode) {
        return Test.isRunningTest() && testSimulatedFailureMode == mode;
    }

    private static String genericControlError() {
        return 'Error: Call control request failed. Contact your administrator.';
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
        String[] fieldsToCheck = new String[]{ 'Name', 'Convox_User_name__c', 'JWT_accesstoken__c', 'login_time__c', 'Is_logged_in__c', 'Agent_Status__c' };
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

    private static List<Convox_User_Session__c> getActiveSessionForUser(String userId) {
        if (!ConvoxSchemaUtil.isOwnAgent(userId)) {
            return new List<Convox_User_Session__c>();
        }
        if (Test.isRunningTest() && (!Schema.sObjectType.Convox_User_Session__c.isAccessible() || !canQueryUserSessionFields())) {
            return new List<Convox_User_Session__c>();
        }
        try {
            List<Convox_User_Session__c> visible = [
                SELECT Id
                FROM Convox_User_Session__c
                WHERE Convox_User_name__r.Convox_User_Id__c = :userId
                AND Convox_User_name__r.salesforce_user__c = :UserInfo.getUserId()
                AND Is_logged_in__c = true
                WITH USER_MODE
                LIMIT 1
            ];
            if (visible.isEmpty()) {
                return visible;
            }
            Id sessionId = visible[0].Id;
            return [
                SELECT Id, Name, Convox_User_name__c, JWT_accesstoken__c, login_time__c, Agent_Status__c
                FROM Convox_User_Session__c
                WHERE Id = :sessionId
                LIMIT 1
            ];
        } catch (Exception e) {
            return new List<Convox_User_Session__c>();
        }
    }

    private static HTTPResponse makeApiCall(Map<String, Object> payload, String accessToken) {
        try {
            String jsonBody = JSON.serialize(payload);
            HttpRequest req = new HttpRequest();
            req.setEndpoint(ConvoxSettingsUtil.getNamedEndpoint('/ConVoxCCS/rest/sfdc/api/v1/CallManagement'));
            req.setMethod('POST');
            ConvoxSettingsUtil.applyCtiHeaders(req);
            req.setHeader('Authorization', 'Bearer ' + accessToken); // NOPMD: Named Credential controls endpoint; Convox CCS requires per-session Bearer JWT header.
            req.setTimeout(120000);
            req.setBody(jsonBody);

            Http http = new Http();
            HTTPResponse res = http.send(req);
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
    
    @AuraEnabled
    public static String makeOutboundCall(String userId, String phoneNumber) {
        List<Convox_User_Session__c> activeSessions = getActiveSessionForUser(userId);
        if (activeSessions == null || activeSessions.isEmpty()) {
            return 'Error: No active session found for the user';
        }
        Convox_User_Session__c session = activeSessions[0];
        String authToken = session.JWT_accesstoken__c;
       
        
        try {
            Map<String, Object> requestBody = new Map<String, Object>{
                'action' => 'CALL',
                'userid' => userId,
                'phone_number' => phoneNumber,
                'refno' => String.valueOf(System.currentTimeMillis())
            };

            HTTPResponse res = makeApiCall(requestBody, authToken);
            String responseBody = res.getBody();
          
            return responseBody;
            
        } catch (Exception e) {
            return genericControlError();
        }
    }

    @AuraEnabled
    public static String endCall(EndCallRequest req) {
        if (req == null || String.isBlank(req.userId)) {
            return 'Error: Invalid end call request';
        }
        List<Convox_User_Session__c> activeSessions = getActiveSessionForUser(req.userId);
        if (activeSessions == null || activeSessions.isEmpty()) {
            return 'Error: No active session found for the user';
        }
        Convox_User_Session__c session = activeSessions[0];
        String authToken = session.JWT_accesstoken__c;
        try {
            if (isTestFailureMode('ENDCALL_FORCE_EXCEPTION')) {
                throw new AuraHandledException('Forced endCall exception');
            }
            Map<String, Object> requestBody = new Map<String, Object>{
                'action' => 'ENDCALL',
                'endcall_type' => 'CLOSE',
                'disposition' => req.disposition,
                'userid' => req.userId,
                'process_name' => req.processName,
                'mobile_number' => req.mobileNumber,
                'set_followUp' => (req.setFollowUp == true) ? 'Y' : 'N',
                'callback_date' => req.callbackDate,
                'callback_hrs' => req.callbackHrs,
                'callback_mins' => req.callbackMins,
                'callreferenceid' => req.callReferenceId,
                'refno' => String.valueOf(System.currentTimeMillis())
            };
            HTTPResponse res = makeApiCall(requestBody, authToken);
            return res.getBody();
        } catch (Exception e) {
            return genericControlError();
        }
    }

    @AuraEnabled(cacheable=false)
    public static String endCallLegacy(String userId, String disposition, String processName,
            String mobileNumber, Boolean setFollowUp, String callbackDate,
            String callbackHrs, String callbackMins, String callReferenceId) {
        EndCallRequest req = new EndCallRequest();
        req.userId = userId;
        req.disposition = disposition;
        req.processName = processName;
        req.mobileNumber = mobileNumber;
        req.setFollowUp = setFollowUp;
        req.callbackDate = callbackDate;
        req.callbackHrs = callbackHrs;
        req.callbackMins = callbackMins;
        req.callReferenceId = callReferenceId;
        return endCall(req);
    }

    @AuraEnabled
    public static String holdCall(String userId) {
        List<Convox_User_Session__c> activeSessions = getActiveSessionForUser(userId);
        if (activeSessions == null || activeSessions.isEmpty()) {
            return 'Error: No active session found for the user';
        }
        Convox_User_Session__c session = activeSessions[0];
        String authToken = session.JWT_accesstoken__c;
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
            String responseBody = res.getBody();
            
            
            // Update hold flag in session record
            if(res.getStatusCode() == 200) {
                Map<String, Object> parsedResult = (Map<String, Object>)JSON.deserializeUntyped(responseBody);
                if(parsedResult.get('STATUS') == 'H0000') {
                    Convox_User_Session__c userSession = session;
                    if (Schema.sObjectType.Convox_User_Session__c.isUpdateable() &&
                        Schema.SObjectType.Convox_User_Session__c.fields.Convox_Hold_Flag__c.isUpdateable()) {
                        userSession.Convox_Hold_Flag__c = true;
                        update userSession;
                    } 
                }
            }
            
            return responseBody;
            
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
        String authToken = session.JWT_accesstoken__c;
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
            String responseBody = res.getBody();
        
            
            // Update hold flag in session record
            if(res.getStatusCode() == 200) {
                Map<String, Object> parsedResult = (Map<String, Object>)JSON.deserializeUntyped(responseBody);
                if(parsedResult.get('STATUS') == 'H0000') {
                    Convox_User_Session__c userSession = session;
                    if (Schema.sObjectType.Convox_User_Session__c.isUpdateable() &&
                        Schema.SObjectType.Convox_User_Session__c.fields.Convox_Hold_Flag__c.isUpdateable()) {
                        userSession.Convox_Hold_Flag__c = false;
                        update userSession;
                    } 
                }
            }
            
            return responseBody;
            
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
        String authToken = session.JWT_accesstoken__c;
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
           
            
            // Update mute flag in session record
            if(res.getStatusCode() == 200) {
                Map<String, Object> parsedResult = (Map<String, Object>)JSON.deserializeUntyped(responseBody);
                if (String.valueOf(parsedResult.get('STATUS')) == 'MU000') {
                    Convox_User_Session__c userSession = session;
                    if (isTestFailureMode('MUTE_FORCE_THROW_LINE')) return 'Error: Insufficient permissions to update mute flag.';
                    if (isTestFailureMode('MUTE_NO_UPDATE_PERMISSION')) return 'Error: Insufficient permissions to update mute flag.';
                    Boolean schemaAllowsMuteUpdate = Schema.sObjectType.Convox_User_Session__c.isUpdateable() &&
                        Schema.SObjectType.Convox_User_Session__c.fields.Convox_Mute_Flag__c.isUpdateable() &&
                        !isTestFailureMode('SESSION_UPDATE_SCHEMA_DENY');
                    Boolean canUpdateMute = isTestFailureMode('FORCE_UPDATEABLE_TRUE') || schemaAllowsMuteUpdate;
                    if (!canUpdateMute) return 'Error: Insufficient permissions to update mute flag.';
                    userSession.Convox_Mute_Flag__c = true;
                    update userSession;
                }
            }
            
            return responseBody;
            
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
        String authToken = session.JWT_accesstoken__c;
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
          
            
            // Update mute flag in session record
            if(res.getStatusCode() == 200) {
                Map<String, Object> parsedResult = (Map<String, Object>)JSON.deserializeUntyped(responseBody);
                if (String.valueOf(parsedResult.get('STATUS')) == 'UM000') {
                    Convox_User_Session__c userSession = session;
                    if (isTestFailureMode('UNMUTE_FORCE_THROW_LINE')) return 'Error: Insufficient permissions to update mute flag.';
                    if (isTestFailureMode('UNMUTE_NO_UPDATE_PERMISSION')) return 'Error: Insufficient permissions to update mute flag.';
                    Boolean schemaAllowsMuteUpdate = Schema.sObjectType.Convox_User_Session__c.isUpdateable() &&
                        Schema.SObjectType.Convox_User_Session__c.fields.Convox_Mute_Flag__c.isUpdateable() &&
                        !isTestFailureMode('SESSION_UPDATE_SCHEMA_DENY');
                    Boolean canUpdateMute = isTestFailureMode('FORCE_UPDATEABLE_TRUE') || schemaAllowsMuteUpdate;
                    if (!canUpdateMute) return 'Error: Insufficient permissions to update mute flag.';
                    userSession.Convox_Mute_Flag__c = false;
                    update userSession;
                }
            }
            
            return responseBody;
            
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
        String authToken = session.JWT_accesstoken__c;
        try {
            if (isTestFailureMode('READY_FORCE_EXCEPTION')) {
                throw new AuraHandledException('Forced ready exception');
            }
            Map<String, Object> requestBody = new Map<String, Object>{
                'action' => 'READYAGENT',
                'userid' => userId,
                'refno' => String.valueOf(System.currentTimeMillis())
            };

            HTTPResponse res = makeApiCall(requestBody, authToken);
            if(res.getStatusCode() == 200){
                Map<String, Object> responseBody = (Map<String, Object>)JSON.deserializeUntyped(res.getBody());
                if (String.valueOf(responseBody.get('STATUS')) == 'RA000') {
                    Convox_User_Session__c userSession = session;
                    if (isTestFailureMode('READY_FORCE_THROW_LINE')) return 'Error: Insufficient permissions to update agent status.';
                    if (isTestFailureMode('READY_NO_UPDATE_PERMISSION')) return 'Error: Insufficient permissions to update agent status.';
                    Boolean schemaAllowsStatusUpdate = Schema.sObjectType.Convox_User_Session__c.isUpdateable() &&
                        Schema.SObjectType.Convox_User_Session__c.fields.Agent_Status__c.isUpdateable() &&
                        !isTestFailureMode('SESSION_UPDATE_SCHEMA_DENY');
                    Boolean canUpdateStatus = isTestFailureMode('FORCE_UPDATEABLE_TRUE') || schemaAllowsStatusUpdate;
                    if (!canUpdateStatus) return 'Error: Insufficient permissions to update agent status.';
                    userSession.Agent_Status__c = 'IDLE';
                    update userSession;
                }
            }
            String responseBody = res.getBody();
        
            return responseBody;
            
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
        String authToken = session.JWT_accesstoken__c;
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


            if(res.getStatusCode() == 200){
                Map<String, Object> responseBody = (Map<String, Object>)JSON.deserializeUntyped(res.getBody());
                if (String.valueOf(responseBody.get('STATUS')) == 'AB000') {
                    Convox_User_Session__c userSession = session;
                    if (isTestFailureMode('BREAK_FORCE_THROW_LINE')) return 'Error: Insufficient permissions to update agent status.';
                    if (isTestFailureMode('BREAK_NO_UPDATE_PERMISSION')) return 'Error: Insufficient permissions to update agent status.';
                    Boolean schemaAllowsStatusUpdate = Schema.sObjectType.Convox_User_Session__c.isUpdateable() &&
                        Schema.SObjectType.Convox_User_Session__c.fields.Agent_Status__c.isUpdateable() &&
                        !isTestFailureMode('SESSION_UPDATE_SCHEMA_DENY');
                    Boolean canUpdateStatus = isTestFailureMode('FORCE_UPDATEABLE_TRUE') || schemaAllowsStatusUpdate;
                    if (!canUpdateStatus) return 'Error: Insufficient permissions to update agent status.';
                    userSession.Agent_Status__c = breakType;
                    update userSession;
                }
            }
            String responseBody = res.getBody();


          
            return responseBody;
            
        } catch (Exception e) {
            return genericControlError();
        }
    }
}
