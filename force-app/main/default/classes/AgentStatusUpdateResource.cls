/**
 * Authenticated Salesforce Apex REST endpoint that receives Convox agent status updates.
 * This resource is intentionally global because Salesforce requires global visibility for packaged REST resources.
 * The site guest may only publish AgentStatusUpdate__e. The session update runs in the platform-event trigger.
 */
@RestResource(urlMapping='/agent-status-update/*')
global with sharing class AgentStatusUpdateResource {
    @TestVisible private static Boolean testSimulatePublishFailure = false;
    @TestVisible private static String testSimulatePublishErrorMessage = null;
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

            if (!Schema.sObjectType.AgentStatusUpdate__e.isCreateable()) {
                return errorResponse('Not authorized to update agent status');
            }
            AgentStatusUpdate__e event = createPlatformEvent(params);
            Database.SaveResult sr = EventBus.publish(event);

            if (testSimulatePublishFailure) return errorResponse('Failed to publish agent status update: simulated publish failure');
            String publishErrorMessage = String.isNotBlank(testSimulatePublishErrorMessage)
                ? testSimulatePublishErrorMessage
                : (sr.isSuccess() ? null : sr.getErrors()[0].getMessage());
            if (sr.isSuccess() && String.isBlank(publishErrorMessage)) {
                return successResponse('Agent status update published successfully');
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
            Last_Updated_Time__c = parseStatusTime(params.lastUpdatedTime),
            Convox_Action_ID__c = params.convoxActionId,
            Convox_Hold_Flag__c = params.convoxHoldFlag,
            Convox_Mute_Flag__c = params.convoxMuteFlag,
            Convox_Lead_ID__c = params.convoxLeadId,
            Oncall_Queue_ID__c = params.oncallQueueId,
            Agent_Status_Reason__c = params.agentStatusReason
        );
    }

    private static DateTime parseStatusTime(String raw) {
        if (String.isBlank(raw)) {
            return null;
        }
        String value = raw.trim();
        Boolean gmt = value.endsWith('Z');
        if (gmt) {
            value = value.substring(0, value.length() - 1);
        }
        value = value.replace('T', ' ');
        Integer fraction = value.indexOf('.');
        if (fraction > 0) {
            value = value.substring(0, fraction);
        }
        return gmt ? DateTime.valueOfGmt(value) : DateTime.valueOf(value);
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
