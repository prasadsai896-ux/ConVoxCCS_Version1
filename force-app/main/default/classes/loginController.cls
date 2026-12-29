public with sharing class loginController {
    @AuraEnabled(cacheable=true)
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
    public static String loginUser(String username, String password, String webrtcEnabled, String station) {
        try {
            if (!canReadAgent()) {
                return errorBody('You do not have permission to log in.');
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
                return errorBody('Login failed. Contact your administrator.');
            }
            String stored = readOwnPassword(visible[0].Id);
            String entered = password == null ? '' : password;
            if (String.isBlank(stored) || stored != entered) {
                return errorBody('Login failed. Contact your administrator.');
            }
            String usedStation = String.isNotBlank(station) ? station : visible[0].Agent_Station__c;
            return JSON.serialize(new Map<String, Object>{
                'STATUS' => 'LI000',
                'userId' => visible[0].Convox_User_Id__c,
                'station' => usedStation,
                'process' => ''
            });
        } catch (Exception e) {
            return errorBody('Login failed. Contact your administrator.');
        }
    }

    @AuraEnabled
    public static String logoutUser(String userId) {
        try {
            if (!isOwnAgent(userId)) {
                return 'Error: Logout failed. Contact your administrator.';
            }
            CallControlHandler.closeOpenCalls(userId);
            return JSON.serialize(new Map<String, String>{ 'STATUS' => 'LO000' });
        } catch (Exception e) {
            return 'Error: Logout failed. Contact your administrator.';
        }
    }

    @AuraEnabled
    public static Map<String, Object> checkActiveSession(String userId) {
        Map<String, Object> response = new Map<String, Object>{
            'hasActiveSession' => false,
            'sessionDetails' => null
        };
        try {
            if (!canReadAgent() || String.isBlank(userId)) {
                return response;
            }
            List<Convox_User__c> rows = [
                SELECT Id, Convox_User_Id__c, Name
                FROM Convox_User__c
                WHERE salesforce_user__c = :UserInfo.getUserId()
                AND Convox_User_Id__c = :userId
                AND Active__c = true
                WITH USER_MODE
                LIMIT 1
            ];
            if (!rows.isEmpty()) {
                response.put('hasActiveSession', true);
                response.put('sessionDetails', rows[0]);
            }
        } catch (Exception e) {
            response.put('error', 'Unable to check active session. Contact your administrator.');
        }
        return response;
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

    private static String errorBody(String message) {
        return JSON.serialize(new Map<String, String>{
            'STATUS' => 'LI001',
            'MESSAGE' => message
        });
    }
}
