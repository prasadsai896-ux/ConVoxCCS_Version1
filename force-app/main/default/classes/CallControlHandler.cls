public with sharing class CallControlHandler {
    @AuraEnabled
    public static String makeOutboundCall(String userId, String phoneNumber) {
        try {
            Convox_User__c agent = requireOwnAgent(userId);
            if (agent == null || String.isBlank(phoneNumber)) {
                return errorBody('Call could not be started.');
            }
            if (openLog(userId) != null) {
                return errorBody('A call is already in progress.');
            }
            if (!canCreateLog()) {
                return errorBody('You do not have permission to save the call log.');
            }
            String reference = 'SAMPLE-' + String.valueOf(System.currentTimeMillis());
            Convox_Call_Log__c logRecord = new Convox_Call_Log__c(
                Name = reference.left(80),
                Convox_User__c = agent.Id,
                Salesforce_User__c = UserInfo.getUserId(),
                Customer_Number__c = phoneNumber,
                Direction__c = 'Outbound',
                Call_Status__c = 'DIALING',
                Start_Time__c = System.now(),
                Call_Reference__c = reference
            );
            Database.insert(logRecord, AccessLevel.USER_MODE);
            return JSON.serialize(new Map<String, String>{
                'STATUS' => 'CL000',
                'convoxid' => reference,
                'callLogId' => logRecord.Id,
                'callStatus' => 'DIALING',
                'MESSAGE' => 'Sample call started in Salesforce.'
            });
        } catch (Exception e) {
            return errorBody('Call could not be started.');
        }
    }

    @AuraEnabled
    public static String updateCallStatus(String userId, String statusValue) {
        try {
            if (String.isBlank(statusValue)) {
                return errorBody('No open call log.');
            }
            if (!canUpdateLog()) {
                return errorBody('You do not have permission to update the call log.');
            }
            if (statusValue == 'COMPLETED') {
                List<Convox_Call_Log__c> openLogs = openLogs(userId);
                if (openLogs.isEmpty()) {
                    return errorBody('No open call log.');
                }
                closeOpenCalls(userId);
                return JSON.serialize(new Map<String, String>{
                    'STATUS' => 'OK000',
                    'callLogId' => openLogs[0].Id,
                    'callStatus' => 'COMPLETED'
                });
            }
            Convox_Call_Log__c logRecord = openLog(userId);
            if (logRecord == null) {
                return errorBody('No open call log.');
            }
            logRecord.Call_Status__c = statusValue;
            if (statusValue == 'WRAPUP') {
                logRecord.End_Time__c = System.now();
            }
            Database.update(logRecord, AccessLevel.USER_MODE);
            return JSON.serialize(new Map<String, String>{
                'STATUS' => 'OK000',
                'callLogId' => logRecord.Id,
                'callStatus' => statusValue
            });
        } catch (Exception e) {
            return errorBody('Call status could not be updated.');
        }
    }

    @AuraEnabled
    public static String holdCall(String userId) {
        return updateCallStatus(userId, 'HOLD');
    }

    @AuraEnabled
    public static String unholdCall(String userId) {
        return updateCallStatus(userId, 'ONCALL');
    }

    @AuraEnabled
    public static String muteCall(String userId) {
        return updateCallStatus(userId, 'MUTE');
    }

    @AuraEnabled
    public static String unmuteCall(String userId) {
        return updateCallStatus(userId, 'ONCALL');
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

    @AuraEnabled
    public static String endCall(EndCallRequest req) {
        String userId = req == null ? null : req.userId;
        return updateCallStatus(userId, 'WRAPUP');
    }

    @AuraEnabled
    public static String readyAgent(String userId) {
        return updateCallStatus(userId, 'READY');
    }

    @AuraEnabled
    public static String agentBreak(String userId, String breakType) {
        return updateCallStatus(userId, 'BREAK');
    }

    public static void closeOpenCalls(String userId) {
        if (!canUpdateLog()) {
            return;
        }
        List<Convox_Call_Log__c> openLogs = openLogs(userId);
        for (Convox_Call_Log__c logRecord : openLogs) {
            logRecord.Call_Status__c = 'COMPLETED';
            logRecord.End_Time__c = System.now();
        }
        if (!openLogs.isEmpty()) {
            Database.update(openLogs, AccessLevel.USER_MODE);
        }
    }

    private static Convox_Call_Log__c openLog(String userId) {
        List<Convox_Call_Log__c> rows = openLogs(userId);
        return rows.isEmpty() ? null : rows[0];
    }

    private static List<Convox_Call_Log__c> openLogs(String userId) {
        Convox_User__c agent = requireOwnAgent(userId);
        if (agent == null || !canReadLog()) {
            return new List<Convox_Call_Log__c>();
        }
        return [
            SELECT Id, Call_Status__c, End_Time__c
            FROM Convox_Call_Log__c
            WHERE Convox_User__c = :agent.Id
            AND Salesforce_User__c = :UserInfo.getUserId()
            AND Call_Status__c != 'COMPLETED'
            WITH USER_MODE
            ORDER BY CreatedDate DESC
        ];
    }

    private static Convox_User__c requireOwnAgent(String userId) {
        if (String.isBlank(userId)
            || !Schema.sObjectType.Convox_User__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.salesforce_user__c.isAccessible()) {
            return null;
        }
        List<Convox_User__c> rows = [
            SELECT Id, Convox_User_Id__c
            FROM Convox_User__c
            WHERE salesforce_user__c = :UserInfo.getUserId()
            AND Convox_User_Id__c = :userId
            WITH USER_MODE
            LIMIT 1
        ];
        return rows.isEmpty() ? null : rows[0];
    }

    private static Boolean canCreateLog() {
        return Schema.sObjectType.Convox_Call_Log__c.isCreateable()
            && Schema.sObjectType.Convox_Call_Log__c.fields.Convox_User__c.isCreateable()
            && Schema.sObjectType.Convox_Call_Log__c.fields.Salesforce_User__c.isCreateable()
            && Schema.sObjectType.Convox_Call_Log__c.fields.Customer_Number__c.isCreateable()
            && Schema.sObjectType.Convox_Call_Log__c.fields.Direction__c.isCreateable()
            && Schema.sObjectType.Convox_Call_Log__c.fields.Call_Status__c.isCreateable()
            && Schema.sObjectType.Convox_Call_Log__c.fields.Start_Time__c.isCreateable()
            && Schema.sObjectType.Convox_Call_Log__c.fields.Call_Reference__c.isCreateable();
    }

    private static Boolean canReadLog() {
        return Schema.sObjectType.Convox_Call_Log__c.isAccessible()
            && Schema.sObjectType.Convox_Call_Log__c.fields.Call_Status__c.isAccessible()
            && Schema.sObjectType.Convox_Call_Log__c.fields.End_Time__c.isAccessible();
    }

    private static Boolean canUpdateLog() {
        return Schema.sObjectType.Convox_Call_Log__c.isUpdateable()
            && Schema.sObjectType.Convox_Call_Log__c.fields.Call_Status__c.isUpdateable()
            && Schema.sObjectType.Convox_Call_Log__c.fields.End_Time__c.isUpdateable();
    }

    private static String errorBody(String message) {
        return JSON.serialize(new Map<String, String>{
            'STATUS' => 'ERR',
            'MESSAGE' => message
        });
    }
}
