public with sharing class ConvoxUserSetupController {
    @AuraEnabled
    public static Convox_User__c getUserById(Id userId) {
        requireSetupAccess();
        if (userId == null
            || !Schema.sObjectType.Convox_User__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Name.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Active__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Agent_Station__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.salesforce_user__c.isAccessible()) {
            throw new AuraHandledException('Unable to read the Convox user.');
        }
        List<Convox_User__c> rows = (List<Convox_User__c>) Database.queryWithBinds(
            'SELECT Id, Name, Convox_User_Id__c, Active__c, Agent_Station__c, salesforce_user__c ' +
            'FROM Convox_User__c WHERE Id = :userId LIMIT 1',
            new Map<String, Object>{ 'userId' => userId },
            AccessLevel.USER_MODE
        );
        if (rows.isEmpty()) {
            throw new AuraHandledException('Unable to read the Convox user.');
        }
        return rows[0];
    }

    @AuraEnabled
    public static List<Convox_User__c> getUsers() {
        requireSetupAccess();
        if (!Schema.sObjectType.Convox_User__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Name.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Active__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Agent_Station__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.salesforce_user__c.isAccessible()) {
            throw new AuraHandledException('Unable to read Convox users.');
        }
        return (List<Convox_User__c>) Database.queryWithBinds(
            'SELECT Id, Name, Convox_User_Id__c, Active__c, Agent_Station__c, salesforce_user__c, salesforce_user__r.Name ' +
            'FROM Convox_User__c ORDER BY Name LIMIT 200',
            new Map<String, Object>(),
            AccessLevel.USER_MODE
        );
    }

    @AuraEnabled
    public static void deleteUser(Id userId) {
        requireSetupAccess();
        if (userId == null || !Schema.sObjectType.Convox_User__c.isDeletable()) {
            throw new AuraHandledException('Unable to delete the Convox user.');
        }
        if (!Schema.sObjectType.Convox_Call_Log__c.isAccessible()) {
            throw new AuraHandledException('Unable to delete the Convox user.');
        }
        List<Convox_Call_Log__c> existingLogs = (List<Convox_Call_Log__c>) Database.queryWithBinds(
            'SELECT Id FROM Convox_Call_Log__c WHERE Convox_User__c = :userId LIMIT 1',
            new Map<String, Object>{ 'userId' => userId },
            AccessLevel.USER_MODE
        );
        if (!existingLogs.isEmpty()) {
            throw new AuraHandledException('Unable to delete the Convox user while call logs exist.');
        }
        try {
            Database.delete(new Convox_User__c(Id = userId), AccessLevel.USER_MODE);
        } catch (Exception e) {
            throw new AuraHandledException('Unable to delete the Convox user.');
        }
    }

    @AuraEnabled
    public static List<User> getAvailableSalesforceUsers(Id currentUserId) {
        requireSetupAccess();
        if (!Schema.sObjectType.User.isAccessible()
            || !Schema.sObjectType.User.fields.Name.isAccessible()
            || !Schema.sObjectType.User.fields.IsActive.isAccessible()
            || !Schema.sObjectType.User.fields.UserType.isAccessible()
            || !Schema.sObjectType.Convox_User__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.salesforce_user__c.isAccessible()) {
            throw new AuraHandledException('Unable to load Salesforce users.');
        }
        Set<Id> mappedUserIds = new Set<Id>();
        for (Convox_User__c row : (List<Convox_User__c>) Database.queryWithBinds(
            'SELECT salesforce_user__c FROM Convox_User__c ' +
            'WHERE salesforce_user__c != null AND Id != :currentUserId',
            new Map<String, Object>{ 'currentUserId' => currentUserId },
            AccessLevel.USER_MODE
        )) {
            mappedUserIds.add(row.salesforce_user__c);
        }
        if (mappedUserIds.isEmpty()) {
            return (List<User>) Database.queryWithBinds(
                'SELECT Id, Name FROM User WHERE IsActive = true AND UserType = \'Standard\' ' +
                'ORDER BY Name LIMIT 200',
                new Map<String, Object>(),
                AccessLevel.USER_MODE
            );
        }
        return (List<User>) Database.queryWithBinds(
            'SELECT Id, Name FROM User WHERE IsActive = true AND UserType = \'Standard\' ' +
            'AND Id NOT IN :mappedUserIds ORDER BY Name LIMIT 200',
            new Map<String, Object>{ 'mappedUserIds' => mappedUserIds },
            AccessLevel.USER_MODE
        );
    }

    @AuraEnabled
    public static Id saveUser(
        Id currentId,
        String name,
        String userId,
        String password,
        Id salesforceUserId,
        String station,
        Boolean active
    ) {
        requireSetupAccess();
        if (String.isBlank(name) || !Pattern.matches('[a-zA-Z0-9_]{4,30}', name.trim())) {
            throw new AuraHandledException('Username must be 4 to 30 letters, numbers, or underscores.');
        }
        if (String.isBlank(userId) || !Pattern.matches('[a-zA-Z0-9_]{4,30}', userId.trim())) {
            throw new AuraHandledException('User id must be 4 to 30 letters, numbers, or underscores.');
        }
        if (salesforceUserId == null) {
            throw new AuraHandledException('Salesforce user is required.');
        }
        if (String.isBlank(station) || !Pattern.matches('[0-9]{10}', station.trim())) {
            throw new AuraHandledException('Agent Station must be 10 digits.');
        }
        String uniquenessError = uniquenessMessage(name.trim(), userId.trim(), currentId, salesforceUserId);
        if (String.isNotBlank(uniquenessError)) {
            throw new AuraHandledException(uniquenessError);
        }
        if (currentId == null && String.isBlank(password)) {
            throw new AuraHandledException('Password is required.');
        }
        if (String.isNotBlank(password)
            && !Pattern.matches('(?=.*[a-zA-Z])(?=.*\\d)(?=.*[!@#$*\\-_.])[a-zA-Z0-9!@#$*\\-_.]{8,}', password)) {
            throw new AuraHandledException('Password must be at least 8 characters with a letter, number, and special character.');
        }
        if (!Schema.sObjectType.Convox_User__c.isCreateable() && currentId == null) {
            throw new AuraHandledException('Unable to save the user. Contact your administrator.');
        }
        if (currentId != null && !Schema.sObjectType.Convox_User__c.isUpdateable()) {
            throw new AuraHandledException('Unable to save the user. Contact your administrator.');
        }
        Convox_User__c row = new Convox_User__c(
            Name = name.trim(),
            Convox_User_Id__c = userId.trim(),
            salesforce_user__c = salesforceUserId,
            Agent_Station__c = station.trim(),
            Active__c = active == true,
            OwnerId = salesforceUserId
        );
        if (currentId != null) {
            row.Id = currentId;
        }
        if (String.isNotBlank(password)) {
            if (!Schema.sObjectType.Convox_User__c.fields.Convox_Password__c.isUpdateable()
                && !Schema.sObjectType.Convox_User__c.fields.Convox_Password__c.isCreateable()) {
                throw new AuraHandledException('You do not have permission to save the agent password.');
            }
            row.Convox_Password__c = PasswordEncryptionUtil.encryptPassword(password);
        }
        try {
            if (currentId == null) {
                Database.insert(row, AccessLevel.USER_MODE);
            } else {
                Database.update(row, AccessLevel.USER_MODE);
            }
            return row.Id;
        } catch (Exception e) {
            throw new AuraHandledException('Unable to save the user. Contact your administrator.');
        }
    }

    private static void requireSetupAccess() {
        if (!FeatureManagement.checkPermission('Convox_Application')) {
            throw new AuraHandledException('You do not have permission to manage Convox users.');
        }
    }

    private static String uniquenessMessage(String name, String userId, Id currentId, Id salesforceUserId) {
        if (!Schema.sObjectType.Convox_User__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Name.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.salesforce_user__c.isAccessible()) {
            throw new AuraHandledException('Unable to check user uniqueness.');
        }
        List<Convox_User__c> nameRows = (List<Convox_User__c>) Database.queryWithBinds(
            'SELECT Id FROM Convox_User__c WHERE Name = :name AND Id != :currentId LIMIT 1',
            new Map<String, Object>{ 'name' => name, 'currentId' => currentId },
            AccessLevel.USER_MODE
        );
        if (!nameRows.isEmpty()) {
            return 'User Name already exists';
        }
        List<Convox_User__c> userIdRows = (List<Convox_User__c>) Database.queryWithBinds(
            'SELECT Id FROM Convox_User__c WHERE Convox_User_Id__c = :userId AND Id != :currentId LIMIT 1',
            new Map<String, Object>{ 'userId' => userId, 'currentId' => currentId },
            AccessLevel.USER_MODE
        );
        if (!userIdRows.isEmpty()) {
            return 'User Id already exists';
        }
        if (salesforceUserId != null) {
            List<Convox_User__c> mappedRows = (List<Convox_User__c>) Database.queryWithBinds(
                'SELECT Name FROM Convox_User__c WHERE salesforce_user__c = :salesforceUserId ' +
                'AND Id != :currentId LIMIT 1',
                new Map<String, Object>{ 'salesforceUserId' => salesforceUserId, 'currentId' => currentId },
                AccessLevel.USER_MODE
            );
            if (!mappedRows.isEmpty()) {
                return 'Salesforce user is already mapped to ' + mappedRows[0].Name;
            }
        }
        return '';
    }
}
