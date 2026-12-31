public with sharing class loginController {
    @AuraEnabled
    public static Convox_User__c getUserDetails() {
        try {
            if (!canReadAgent()) {
                return null;
            }
            Id currentUserId = UserInfo.getUserId();
            List<Convox_User__c> rows = (List<Convox_User__c>) Database.queryWithBinds(
                'SELECT Name, Agent_Station__c, Convox_User_Id__c, Active__c FROM Convox_User__c ' +
                'WHERE salesforce_user__c = :currentUserId AND Active__c = true LIMIT 1',
                new Map<String, Object>{ 'currentUserId' => currentUserId },
                AccessLevel.USER_MODE
            );
            return rows.isEmpty() ? null : rows[0];
        } catch (Exception e) {
            return null;
        }
    }

    @AuraEnabled
    public static Map<String, Object> loginUser(String username, String password, String station) {
        try {
            if (!canReadAgent()) {
                return loginError('You do not have permission to log in.');
            }
            Id currentUserId = UserInfo.getUserId();
            List<Convox_User__c> visible = (List<Convox_User__c>) Database.queryWithBinds(
                'SELECT Id, Name, Convox_User_Id__c, Agent_Station__c, Active__c FROM Convox_User__c ' +
                'WHERE salesforce_user__c = :currentUserId AND Name = :username AND Active__c = true ' +
                'LIMIT 1',
                new Map<String, Object>{ 'currentUserId' => currentUserId, 'username' => username },
                AccessLevel.USER_MODE
            );
            if (visible.isEmpty()) {
                return loginError('Login failed. Contact your administrator.');
            }
            Id agentId = visible[0].Id;
            List<Convox_User__c> secretRows = (List<Convox_User__c>) Database.queryWithBinds(
                'SELECT Convox_Password__c FROM Convox_User__c WHERE Id = :agentId LIMIT 1',
                new Map<String, Object>{ 'agentId' => agentId },
                AccessLevel.SYSTEM_MODE
            );
            String stored = null;
            if (!secretRows.isEmpty() && String.isNotBlank(secretRows[0].Convox_Password__c)) {
                stored = PasswordEncryptionUtil.decryptPassword(secretRows[0].Convox_Password__c);
            }
            String entered = password == null ? '' : password;
            String enteredStation = station == null ? '' : station.trim();
            if (String.isBlank(stored) || stored != entered) {
                return loginError('Login failed. Contact your administrator.');
            }
            if (String.isBlank(enteredStation) || visible[0].Agent_Station__c != enteredStation) {
                return loginError('Login failed. Contact your administrator.');
            }
            return new Map<String, Object>{
                'success' => true,
                'userId' => visible[0].Convox_User_Id__c
            };
        } catch (Exception e) {
            return loginError('Login failed. Contact your administrator.');
        }
    }

    @AuraEnabled
    public static void logoutUser(String userId) {
        if (!isOwnAgent(userId)) {
            throw new AuraHandledException('Logout failed. Contact your administrator.');
        }
        try {
            CallControlHandler.closeOpenCalls(userId);
        } catch (Exception e) {
            throw new AuraHandledException('Logout failed. Contact your administrator.');
        }
    }

    private static Boolean canReadAgent() {
        return Schema.sObjectType.Convox_User__c.isAccessible()
            && Schema.sObjectType.Convox_User__c.fields.Name.isAccessible()
            && Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()
            && Schema.sObjectType.Convox_User__c.fields.Agent_Station__c.isAccessible()
            && Schema.sObjectType.Convox_User__c.fields.Active__c.isAccessible()
            && Schema.sObjectType.Convox_User__c.fields.salesforce_user__c.isAccessible();
    }

    private static Boolean isOwnAgent(String userId) {
        if (!canReadAgent() || String.isBlank(userId)) {
            return false;
        }
        Id currentUserId = UserInfo.getUserId();
        List<Convox_User__c> rows = (List<Convox_User__c>) Database.queryWithBinds(
            'SELECT Id FROM Convox_User__c WHERE salesforce_user__c = :currentUserId ' +
            'AND Convox_User_Id__c = :userId LIMIT 1',
            new Map<String, Object>{ 'currentUserId' => currentUserId, 'userId' => userId },
            AccessLevel.USER_MODE
        );
        return !rows.isEmpty();
    }

    private static Map<String, Object> loginError(String message) {
        return new Map<String, Object>{
            'success' => false,
            'message' => message
        };
    }
}
