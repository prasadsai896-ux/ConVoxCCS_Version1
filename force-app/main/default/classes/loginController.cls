public with sharing class loginController {
    @AuraEnabled
    public static Convox_User__c getUserDetails() {
        try {
            if (!canReadAgent()) {
                return null;
            }
            List<Convox_User__c> rows = [
                SELECT Name, Agent_Station__c, Convox_User_Id__c, Active__c
                FROM Convox_User__c
                WHERE salesforce_user__c = :UserInfo.getUserId()
                AND Active__c = true
                WITH USER_MODE
                LIMIT 1
            ];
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
            List<Convox_User__c> visible = [
                SELECT Id, Name, Convox_User_Id__c, Agent_Station__c, Active__c
                FROM Convox_User__c
                WHERE salesforce_user__c = :UserInfo.getUserId()
                AND Name = :username
                AND Active__c = true
                WITH USER_MODE
                LIMIT 1
            ];
            if (visible.isEmpty()) {
                return loginError('Login failed. Contact your administrator.');
            }
            String stored = readOwnPassword(visible[0].Id);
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
        return ![
            SELECT Id
            FROM Convox_User__c
            WHERE salesforce_user__c = :UserInfo.getUserId()
            AND Convox_User_Id__c = :userId
            WITH USER_MODE
            LIMIT 1
        ].isEmpty();
    }

    private static String readOwnPassword(Id agentId) {
        if (agentId == null) {
            return null;
        }
        List<Convox_User__c> owned = [
            SELECT Id
            FROM Convox_User__c
            WHERE Id = :agentId
            WITH USER_MODE
            LIMIT 1
        ];
        if (owned.isEmpty()) {
            return null;
        }
        Convox_User__c secretRow = [
            SELECT Convox_Password__c
            FROM Convox_User__c
            WHERE Id = :owned[0].Id
            LIMIT 1
        ];
        if (String.isBlank(secretRow.Convox_Password__c)) {
            return null;
        }
        return PasswordEncryptionUtil.decryptPassword(secretRow.Convox_Password__c);
    }

    private static Map<String, Object> loginError(String message) {
        return new Map<String, Object>{
            'success' => false,
            'message' => message
        };
    }
}
