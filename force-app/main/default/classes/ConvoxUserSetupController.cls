public with sharing class ConvoxUserSetupController {
    @AuraEnabled(cacheable=true)
    public static Convox_User__c getUserById(Id userId) {
        if (userId == null
            || !Schema.sObjectType.Convox_User__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Name.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Active__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Agent_Station__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.salesforce_user__c.isAccessible()) {
            throw new AuraHandledException('Unable to read the Convox user.');
        }
        List<Convox_User__c> rows = [
            SELECT Id, Name, Convox_User_Id__c, Active__c, Agent_Station__c, salesforce_user__c
            FROM Convox_User__c
            WHERE Id = :userId
            WITH USER_MODE
            LIMIT 1
        ];
        if (rows.isEmpty()) {
            throw new AuraHandledException('Unable to read the Convox user.');
        }
        rows[0].Convox_Password__c = null;
        return rows[0];
    }

    @AuraEnabled
    public static List<Convox_User__c> getUsers() {
        if (!Schema.sObjectType.Convox_User__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Name.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Active__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Agent_Station__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.salesforce_user__c.isAccessible()) {
            throw new AuraHandledException('Unable to read Convox users.');
        }
        List<Convox_User__c> rows = [
            SELECT Id, Name, Convox_User_Id__c, Active__c, Agent_Station__c, salesforce_user__c, salesforce_user__r.Name
            FROM Convox_User__c
            WITH USER_MODE
            ORDER BY Name
            LIMIT 200
        ];
        for (Convox_User__c row : rows) {
            row.Convox_Password__c = null;
        }
        return rows;
    }

    @AuraEnabled
    public static void deleteUser(Id userId) {
        if (userId == null || !Schema.sObjectType.Convox_User__c.isDeletable()) {
            throw new AuraHandledException('Unable to delete the Convox user.');
        }
        List<Convox_User__c> rows = [
            SELECT Id
            FROM Convox_User__c
            WHERE Id = :userId
            WITH USER_MODE
            LIMIT 1
        ];
        if (rows.isEmpty()) {
            throw new AuraHandledException('Unable to delete the Convox user.');
        }
        try {
            Database.delete(rows, AccessLevel.USER_MODE);
        } catch (Exception e) {
            throw new AuraHandledException('Unable to delete the Convox user.');
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<User> getAvailableSalesforceUsers(Id currentUserId) {
        if (!Schema.sObjectType.User.isAccessible()
            || !Schema.sObjectType.User.fields.Name.isAccessible()
            || !Schema.sObjectType.User.fields.IsActive.isAccessible()
            || !Schema.sObjectType.User.fields.UserType.isAccessible()
            || !Schema.sObjectType.Convox_User__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.salesforce_user__c.isAccessible()) {
            throw new AuraHandledException('Unable to load Salesforce users.');
        }
        return [
            SELECT Id, Name
            FROM User
            WHERE IsActive = true
            AND UserType = 'Standard'
            WITH USER_MODE
            ORDER BY Name
            LIMIT 200
        ];
    }

    @AuraEnabled
    public static String checkUserUniqueness(String name, String userId, Id currentId, Id salesforceUserId) {
        if (!Schema.sObjectType.Convox_User__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Name.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.salesforce_user__c.isAccessible()) {
            throw new AuraHandledException('Unable to check user uniqueness.');
        }
        Integer nameCount = [
            SELECT COUNT()
            FROM Convox_User__c
            WHERE Name = :name
            AND Id != :currentId
            WITH USER_MODE
        ];
        if (nameCount > 0) {
            return 'User Name already exists';
        }
        Integer userIdCount = [
            SELECT COUNT()
            FROM Convox_User__c
            WHERE Convox_User_Id__c = :userId
            AND Id != :currentId
            WITH USER_MODE
        ];
        if (userIdCount > 0) {
            return 'User Id already exists';
        }
        if (salesforceUserId != null) {
            List<Convox_User__c> mappedRows = [
                SELECT Name
                FROM Convox_User__c
                WHERE salesforce_user__c = :salesforceUserId
                AND Id != :currentId
                WITH USER_MODE
                LIMIT 1
            ];
            if (!mappedRows.isEmpty()) {
                return 'Salesforce user is already mapped to ' + mappedRows[0].Name;
            }
        }
        return '';
    }

    @AuraEnabled
    public static void storeUserSecret(Id userId, String plainValue) {
        if (userId == null || String.isBlank(plainValue)) {
            return;
        }
        if (!Schema.sObjectType.Convox_User__c.isUpdateable()
            || !Schema.sObjectType.Convox_User__c.fields.Convox_Password__c.isUpdateable()) {
            throw new AuraHandledException('You do not have permission to save the agent password.');
        }
        List<Convox_User__c> rows = [
            SELECT Id
            FROM Convox_User__c
            WHERE Id = :userId
            WITH USER_MODE
            LIMIT 1
        ];
        if (rows.isEmpty()) {
            throw new AuraHandledException('You do not have permission to save the agent password.');
        }
        try {
            Database.update(
                new Convox_User__c(
                    Id = rows[0].Id,
                    Convox_Password__c = PasswordEncryptionUtil.encryptPassword(plainValue)
                ),
                AccessLevel.USER_MODE
            );
        } catch (Exception e) {
            throw new AuraHandledException('Unable to save the user. Contact your administrator.');
        }
    }
}
