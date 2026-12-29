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
        Set<Id> assignedUserIds = new Set<Id>();
        for (Convox_User__c convoxUser : [
            SELECT salesforce_user__c
            FROM Convox_User__c
            WHERE salesforce_user__c != null
            WITH USER_MODE
        ]) {
            assignedUserIds.add(convoxUser.salesforce_user__c);
        }
        if (currentUserId != null) {
            List<Convox_User__c> currentRows = [
                SELECT salesforce_user__c
                FROM Convox_User__c
                WHERE Id = :currentUserId
                WITH USER_MODE
                LIMIT 1
            ];
            if (!currentRows.isEmpty() && currentRows[0].salesforce_user__c != null) {
                assignedUserIds.remove(currentRows[0].salesforce_user__c);
            }
        }
        return [
            SELECT Id, Name
            FROM User
            WHERE Id NOT IN :assignedUserIds
            AND IsActive = true
            AND UserType = 'Standard'
            WITH USER_MODE
            ORDER BY Name
            LIMIT 200
        ];
    }

    @AuraEnabled
    public static String checkUserUniqueness(String name, String userId, Id currentId) {
        if (!Schema.sObjectType.Convox_User__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Name.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()) {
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
