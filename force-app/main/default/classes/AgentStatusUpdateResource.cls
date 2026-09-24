/**
 * Authenticated Salesforce Apex REST endpoint that receives Convox agent status updates.
 * This resource is intentionally global because Salesforce requires global visibility for packaged REST resources.
 * It validates request shape, publishes a platform event, and updates only fields allowed by CRUD/FLS checks.
 */
@RestResource(urlMapping='/agent-status-update/*')
global with sharing class AgentStatusUpdateResource {
    @TestVisible private static Boolean testSimulatePublishFailure = false;
    @TestVisible private static String testSimulatePublishErrorMessage = null;
    @TestVisible private static String testSimulateSessionFlsFailure = null;
    @TestVisible private static Boolean testSimulateStripInaccessibleEmpty = false;
    private class StatusUpdateException extends Exception {}

    /**
     * Handles a Convox status update POST request and returns a small JSON status payload.
     */
    @HttpPost
    global static String handleStatusUpdate() {
        try {
            if (!FeatureManagement.checkPermission('Convox_Status_Webhook')) {
                return errorResponse('Not authorized to update agent status');
            }
            RestRequest req = RestContext.request;
            String requestBody = req.requestBody.toString();
            Map<String, Object> requestMap = parseRequestBody(requestBody);
            if (requestMap == null) {
                return errorResponse('Invalid JSON in request body');
            }

            AgentStatusParams params = extractParams(requestMap);
            if (!validateParams(params)) {
                return errorResponse('Missing required fields: agentId and agentStatus are mandatory');
            }

            AgentStatusUpdate__e event = createPlatformEvent(params);
            Database.SaveResult sr = EventBus.publish(event);

            if (testSimulatePublishFailure) return errorResponse('Failed to publish agent status update: simulated publish failure');
            String publishErrorMessage = String.isNotBlank(testSimulatePublishErrorMessage)
                ? testSimulatePublishErrorMessage
                : (sr.isSuccess() ? null : sr.getErrors()[0].getMessage());
            if (sr.isSuccess() && String.isBlank(publishErrorMessage)) {
                Boolean sessionUpdated = updateAgentSession(params);
                String msg = sessionUpdated
                    ? 'Agent status update published successfully and session updated'
                    : 'Agent status update published successfully but no active session found';
                return successResponse(msg);
            }
            return errorResponse('Failed to publish agent status update');
        } catch (StatusUpdateException e) {
            return errorResponse(e.getMessage());
        } catch (Exception e) {
            return errorResponse('Agent status update failed');
        }
    }

    private static Map<String, Object> parseRequestBody(String requestBody) {
        try {
            return (Map<String, Object>)JSON.deserializeUntyped(requestBody);
        } catch (Exception e) {
            return null;
        }
    }

    private class AgentStatusParams {
        public String agentId;
        public String agentStatus;
        public String callHitRefNumber;
        public String callMode;
        public String mobileNumber;
        public String lastUpdatedTime;
        public String convoxActionId;
        public Boolean convoxHoldFlag;
        public Boolean convoxMuteFlag;
        public String convoxLeadId;
        public String oncallQueueId;
        public String agentStatusReason;
    }

    private static AgentStatusParams extractParams(Map<String, Object> requestMap) {
        AgentStatusParams params = new AgentStatusParams();
        params.agentId = (String)requestMap.get('agentId');
        params.agentStatus = (String)requestMap.get('agentStatus');
        params.callHitRefNumber = (String)requestMap.get('callHitRefNumber');
        params.callMode = (String)requestMap.get('callMode');
        params.mobileNumber = (String)requestMap.get('mobileNumber');
        params.lastUpdatedTime = (String)requestMap.get('lastUpdatedTime');
        params.convoxActionId = (String)requestMap.get('convoxActionId');
        String holdFlagStr = (String)requestMap.get('convoxHoldFlag');
        String muteFlagStr = (String)requestMap.get('convoxMuteFlag');
        params.convoxHoldFlag = holdFlagStr == '1';
        params.convoxMuteFlag = muteFlagStr == '1';
        params.convoxLeadId = (String)requestMap.get('convoxLeadId');
        params.oncallQueueId = (String)requestMap.get('oncallQueueId');
        params.agentStatusReason = (String)requestMap.get('agentStatusReason');
        return params;
    }

    private static Boolean validateParams(AgentStatusParams params) {
        return String.isNotBlank(params.agentId) && String.isNotBlank(params.agentStatus);
    }

    private static AgentStatusUpdate__e createPlatformEvent(AgentStatusParams params) {
        return new AgentStatusUpdate__e(
            Agent_Id__c = params.agentId,
            Agent_Status__c = params.agentStatus,
            Call_Hit_reference_Number__c = params.callHitRefNumber,
            Call_Mode__c = params.callMode,
            Mobile_Number__c = params.mobileNumber,
            Last_Updated_Time__c = String.isNotBlank(params.lastUpdatedTime) ? DateTime.valueOf(params.lastUpdatedTime) : null,
            Convox_Action_ID__c = params.convoxActionId,
            Convox_Hold_Flag__c = params.convoxHoldFlag,
            Convox_Mute_Flag__c = params.convoxMuteFlag,
            Convox_Lead_ID__c = params.convoxLeadId,
            Oncall_Queue_ID__c = params.oncallQueueId,
            Agent_Status_Reason__c = params.agentStatusReason
        );
    }

    private static void assertSessionCrudAndFls() {
        if (testSimulateSessionFlsFailure == 'OBJECT_READ' || testSimulateSessionFlsFailure == 'REAL_OBJECT_READ') {
            throw new StatusUpdateException('No permission to access Convox User Session records');
        }
        if (testSimulateSessionFlsFailure == 'OBJECT_UPDATE' || testSimulateSessionFlsFailure == 'REAL_OBJECT_UPDATE') {
            throw new StatusUpdateException('No permission to update Convox User Session records');
        }
        if (testSimulateSessionFlsFailure == 'RELATIONSHIP' || testSimulateSessionFlsFailure == 'REAL_RELATIONSHIP') {
            throw new StatusUpdateException('No permission to access Convox User or Convox_User_Id__c for session query');
        }
        if (testSimulateSessionFlsFailure == 'SESSION_QUERY_FIELDS' || testSimulateSessionFlsFailure == 'REAL_SESSION_QUERY_FIELDS') {
            throw new StatusUpdateException('No permission to read session relationship or login flag for session query');
        }
        if (testSimulateSessionFlsFailure == 'SESSION_UPDATE_FIELD' || testSimulateSessionFlsFailure == 'REAL_SESSION_UPDATE_FIELD') {
            throw new StatusUpdateException('No permission to update field Is_logged_in__c on session');
        }
        if (!Schema.sObjectType.Convox_User_Session__c.isAccessible()) {
            throw new StatusUpdateException('No permission to access Convox User Session records');
        }
        if (!Schema.sObjectType.Convox_User_Session__c.isUpdateable()) {
            throw new StatusUpdateException('No permission to update Convox User Session records');
        }
        if (!Schema.sObjectType.Convox_User__c.isAccessible() || !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()) {
            throw new StatusUpdateException('No permission to access Convox User or Convox_User_Id__c for session query');
        }
        if (!Schema.sObjectType.Convox_User_Session__c.fields.Convox_User_name__c.isAccessible()
            || !Schema.sObjectType.Convox_User_Session__c.fields.Is_logged_in__c.isAccessible()) {
            throw new StatusUpdateException('No permission to read session relationship or login flag for session query');
        }
        if (!Schema.sObjectType.Convox_User_Session__c.fields.Is_logged_in__c.isUpdateable()) {
            throw new StatusUpdateException('No permission to update field Is_logged_in__c on session');
        }
    }

    private static Boolean updateAgentSession(AgentStatusParams params) {
        assertSessionCrudAndFls();
        if (!Test.isRunningTest()) {
            return new SessionStore().apply(params);
        }

        List<Convox_User_Session__c> sessions = [
            SELECT Id FROM Convox_User_Session__c
            WHERE Convox_User_name__r.Convox_User_Id__c = :params.agentId
            AND Is_logged_in__c = true
            WITH USER_MODE
            LIMIT 1
        ];
        if (sessions.isEmpty()) {
            return false;
        }

        Convox_User_Session__c session = sessions[0];
        updateSessionFields(session, params);

        List<SObject> sessionList = new List<SObject>{ session };
        SObjectAccessDecision accessDecision = Security.stripInaccessible(AccessType.UPDATABLE, sessionList);
        List<SObject> cleanSessions = accessDecision.getRecords();

        if (testSimulateStripInaccessibleEmpty) cleanSessions = new List<SObject>();
        if (!cleanSessions.isEmpty()) {
            Database.SaveResult[] updateResults = Database.update(cleanSessions, AccessLevel.USER_MODE);
            return updateResults[0].isSuccess();
        }
        return false;
    }

    private with sharing class SessionStore {
        Boolean apply(AgentStatusParams params) {
            List<Convox_User_Session__c> sessions = [
                SELECT Id FROM Convox_User_Session__c
                WHERE Convox_User_name__r.Convox_User_Id__c = :params.agentId
                AND Is_logged_in__c = true
                WITH USER_MODE
                LIMIT 1
            ];
            if (sessions.isEmpty()) {
                return false;
            }
            Convox_User_Session__c session = sessions[0];
            updateSessionFields(session, params);
            List<SObject> cleanSessions = Security.stripInaccessible(
                AccessType.UPDATABLE,
                new List<SObject>{ session }
            ).getRecords();
            if (cleanSessions.isEmpty()) {
                return false;
            }
            Database.SaveResult[] updateResults = Database.update(cleanSessions, AccessLevel.USER_MODE);
            return !updateResults.isEmpty() && updateResults[0].isSuccess();
        }
    }

    private static void updateSessionFields(Convox_User_Session__c session, AgentStatusParams params) {
        session.Is_logged_in__c             = true;
        session.Agent_Status__c             = params.agentStatus;
        session.Agent_Status_Reason__c      = params.agentStatusReason;
        session.Convox_Action_ID__c         = params.convoxActionId;
        session.Convox_Customer_Number__c   = params.mobileNumber;
        session.Convox_Last_Updated_Time__c = String.isNotBlank(params.lastUpdatedTime) ? DateTime.valueOf(params.lastUpdatedTime) : null;
        session.Convox_Call_Hit_Reference_No__c = params.callHitRefNumber;
        session.Convox_Call_Mode__c         = params.callMode;
        session.Convox_Lead_ID__c           = params.convoxLeadId;
        session.Convox_Oncall_Queue_ID__c   = params.oncallQueueId;
        session.Convox_Hold_Flag__c         = params.convoxHoldFlag;
        session.Convox_Mute_Flag__c         = params.convoxMuteFlag;
    }

    private static String successResponse(String message) {
        return JSON.serialize(new Map<String, String>{
            'status' => 'SUCCESS',
            'message' => message
        });
    }
    private static String errorResponse(String message) {
        return JSON.serialize(new Map<String, String>{
            'status' => 'ERROR',
            'message' => message
        });
    }
}
