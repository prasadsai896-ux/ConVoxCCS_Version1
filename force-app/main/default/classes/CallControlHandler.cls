public with sharing class CallControlHandler {
    @AuraEnabled
    public static Map<String, Object> makeOutboundCall(String userId, String phoneNumber) {
        try {
            Convox_User__c agent = requireOwnAgent(userId);
            String cleanedNumber = phoneNumber == null ? '' : phoneNumber.trim();
            if (agent == null || !isValidPhone(cleanedNumber)) {
                return callError('Call could not be started.');
            }
            if (openLog(userId) != null) {
                return callError('A call is already in progress.');
            }
            if (!canCreateLog()) {
                return callError('You do not have permission to save the call log.');
            }
            String reference = 'SAMPLE-' + String.valueOf(System.currentTimeMillis());
            Convox_Call_Log__c logRecord = new Convox_Call_Log__c(
                Name = reference.left(80),
                Convox_User__c = agent.Id,
                Salesforce_User__c = UserInfo.getUserId(),
                Customer_Number__c = cleanedNumber,
                Direction__c = 'Outbound',
                Call_Status__c = 'DIALING',
                Start_Time__c = System.now(),
                Call_Reference__c = reference
            );
            Database.insert(logRecord, AccessLevel.USER_MODE);
            return new Map<String, Object>{
                'success' => true,
                'callStatus' => 'DIALING'
            };
        } catch (Exception e) {
            return callError('Call could not be started.');
        }
    }

    @AuraEnabled
    public static Map<String, Object> getOpenCall(String userId) {
        try {
            Convox_Call_Log__c logRecord = openLog(userId);
            if (logRecord == null) {
                return new Map<String, Object>{
                    'success' => true,
                    'callStatus' => 'IDLE'
                };
            }
            return new Map<String, Object>{
                'success' => true,
                'callStatus' => logRecord.Call_Status__c,
                'phoneNumber' => logRecord.Customer_Number__c
            };
        } catch (Exception e) {
            return callError('Open call could not be loaded.');
        }
    }

    @AuraEnabled
    public static Map<String, Object> updateCallStatus(String userId, String statusValue) {
        try {
            if (String.isBlank(statusValue) || !isAllowedStatus(statusValue)) {
                return callError('Call status could not be updated.');
            }
            if (!canUpdateLog()) {
                return callError('You do not have permission to update the call log.');
            }
            if (statusValue == 'COMPLETED') {
                List<Convox_Call_Log__c> openLogs = openLogs(userId);
                if (openLogs.isEmpty()) {
                    return callError('No open call log.');
                }
                closeOpenCalls(userId);
                return new Map<String, Object>{
                    'success' => true,
                    'callStatus' => 'COMPLETED'
                };
            }
            Convox_Call_Log__c logRecord = openLog(userId);
            if (logRecord == null) {
                return callError('No open call log.');
            }
            if (!isAllowedTransition(logRecord.Call_Status__c, statusValue)) {
                return callError('Call status could not be updated.');
            }
            logRecord.Call_Status__c = statusValue;
            if (statusValue == 'WRAPUP') {
                logRecord.End_Time__c = System.now();
            }
            Database.update(logRecord, AccessLevel.USER_MODE);
            return new Map<String, Object>{
                'success' => true,
                'callStatus' => statusValue
            };
        } catch (Exception e) {
            return callError('Call status could not be updated.');
        }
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
        Id currentUserId = UserInfo.getUserId();
        return (List<Convox_Call_Log__c>) Database.queryWithBinds(
            'SELECT Id, Call_Status__c, End_Time__c, Customer_Number__c FROM Convox_Call_Log__c ' +
            'WHERE Convox_User__c = :agentId AND Salesforce_User__c = :currentUserId ' +
            'AND Call_Status__c != \'COMPLETED\' ORDER BY CreatedDate DESC',
            new Map<String, Object>{ 'agentId' => agent.Id, 'currentUserId' => currentUserId },
            AccessLevel.USER_MODE
        );
    }

    private static Convox_User__c requireOwnAgent(String userId) {
        if (String.isBlank(userId)
            || !Schema.sObjectType.Convox_User__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.salesforce_user__c.isAccessible()) {
            return null;
        }
        Id currentUserId = UserInfo.getUserId();
        List<Convox_User__c> rows = (List<Convox_User__c>) Database.queryWithBinds(
            'SELECT Id, Convox_User_Id__c FROM Convox_User__c WHERE salesforce_user__c = :currentUserId ' +
            'AND Convox_User_Id__c = :userId LIMIT 1',
            new Map<String, Object>{ 'currentUserId' => currentUserId, 'userId' => userId },
            AccessLevel.USER_MODE
        );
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

    private static Boolean isAllowedStatus(String statusValue) {
        return statusValue == 'ONCALL' || statusValue == 'WRAPUP' || statusValue == 'COMPLETED';
    }

    public static Boolean isAllowedTransition(String fromStatus, String toStatus) {
        if (toStatus == 'COMPLETED') {
            return fromStatus == 'DIALING' || fromStatus == 'ONCALL' || fromStatus == 'WRAPUP';
        }
        if (toStatus == 'ONCALL') {
            return fromStatus == 'DIALING';
        }
        if (toStatus == 'WRAPUP') {
            return fromStatus == 'ONCALL';
        }
        return false;
    }

    private static Boolean isValidPhone(String phoneNumber) {
        return String.isNotBlank(phoneNumber) && Pattern.matches('[0-9]{7,15}', phoneNumber);
    }

    private static Boolean canReadLog() {
        return Schema.sObjectType.Convox_Call_Log__c.isAccessible()
            && Schema.sObjectType.Convox_Call_Log__c.fields.Call_Status__c.isAccessible()
            && Schema.sObjectType.Convox_Call_Log__c.fields.End_Time__c.isAccessible()
            && Schema.sObjectType.Convox_Call_Log__c.fields.Customer_Number__c.isAccessible();
    }

    private static Boolean canUpdateLog() {
        return Schema.sObjectType.Convox_Call_Log__c.isUpdateable()
            && Schema.sObjectType.Convox_Call_Log__c.fields.Call_Status__c.isUpdateable()
            && Schema.sObjectType.Convox_Call_Log__c.fields.End_Time__c.isUpdateable();
    }

    private static Map<String, Object> callError(String message) {
        return new Map<String, Object>{
            'success' => false,
            'message' => message
        };
    }
}
