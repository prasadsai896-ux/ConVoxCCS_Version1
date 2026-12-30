@isTest
private class ConvoxUserSetupControllerTest {
    @TestSetup
    static void setupAccess() {
        PermissionSet setupAccess = [SELECT Id FROM PermissionSet WHERE Name = 'Convox_setup_page' LIMIT 1];
        List<PermissionSetAssignment> existing = [
            SELECT Id
            FROM PermissionSetAssignment
            WHERE AssigneeId = :UserInfo.getUserId()
            AND PermissionSetId = :setupAccess.Id
        ];
        if (existing.isEmpty()) {
            insert new PermissionSetAssignment(
                AssigneeId = UserInfo.getUserId(),
                PermissionSetId = setupAccess.Id
            );
        }
    }

    @isTest
    static void testSaveUserAndMappedList() {
        Test.startTest();
        Id createdId = ConvoxUserSetupController.saveUser(
            null,
            'SetupUser1',
            'SetupUser1',
            'Test@123',
            UserInfo.getUserId(),
            '1000000001',
            true
        );
        Convox_User__c loaded = ConvoxUserSetupController.getUserById(createdId);
        List<User> availableOnCreate = ConvoxUserSetupController.getAvailableSalesforceUsers(null);
        List<User> availableOnEdit = ConvoxUserSetupController.getAvailableSalesforceUsers(createdId);
        List<Convox_User__c> listed = ConvoxUserSetupController.getUsers();
        ConvoxUserSetupController.saveUser(
            createdId,
            'SetupUser1',
            'SetupUser1',
            '',
            UserInfo.getUserId(),
            '1000000001',
            true
        );
        Test.stopTest();

        Assert.areEqual('SetupUser1', loaded.Name);
        Assert.isFalse(containsUser(availableOnCreate, UserInfo.getUserId()));
        Assert.isTrue(containsUser(availableOnEdit, UserInfo.getUserId()));
        Assert.isTrue(containsConvoxUser(listed, createdId));
        Convox_User__c stored = [SELECT Convox_Password__c FROM Convox_User__c WHERE Id = :createdId];
        Assert.isTrue(String.isNotBlank(stored.Convox_Password__c));
        Assert.areNotEqual('Test@123', stored.Convox_Password__c);
        try {
            ConvoxUserSetupController.saveUser(
                null,
                'SetupUser1',
                'SetupUser2',
                'Test@123',
                UserInfo.getUserId(),
                '1000000001',
                true
            );
            Assert.fail('Duplicate user name should be rejected');
        } catch (AuraHandledException e) {
            Assert.isTrue(String.isNotBlank(e.getMessage()));
        }
        try {
            ConvoxUserSetupController.saveUser(
                null,
                'ab',
                'SetupUser3',
                'Test@123',
                UserInfo.getUserId(),
                '1000000001',
                true
            );
            Assert.fail('Short username should be rejected');
        } catch (AuraHandledException e) {
            Assert.isTrue(String.isNotBlank(e.getMessage()));
        }
        try {
            ConvoxUserSetupController.saveUser(
                null,
                'SetupUser3',
                'SetupUser3',
                'weak',
                UserInfo.getUserId(),
                '1000000001',
                true
            );
            Assert.fail('Weak password should be rejected');
        } catch (AuraHandledException e) {
            Assert.isTrue(String.isNotBlank(e.getMessage()));
        }
        insert new Convox_Call_Log__c(
            Name = 'SAMPLE-SETUP',
            Convox_User__c = createdId,
            Salesforce_User__c = UserInfo.getUserId(),
            Customer_Number__c = '9999999999',
            Direction__c = 'Outbound',
            Call_Status__c = 'DIALING',
            Start_Time__c = System.now(),
            Call_Reference__c = 'SAMPLE-SETUP'
        );
        try {
            ConvoxUserSetupController.deleteUser(createdId);
            Assert.fail('Delete should be blocked while call logs exist');
        } catch (AuraHandledException e) {
            Assert.isTrue(String.isNotBlank(e.getMessage()));
        }
        delete [SELECT Id FROM Convox_Call_Log__c WHERE Convox_User__c = :createdId];
        ConvoxUserSetupController.deleteUser(createdId);
        Assert.areEqual(0, [SELECT COUNT() FROM Convox_User__c WHERE Id = :createdId]);
        try {
            ConvoxUserSetupController.saveUser(
                null,
                'SetupUser3',
                'SetupUser3',
                'Test@123',
                UserInfo.getUserId(),
                '',
                true
            );
            Assert.fail('Blank station should be rejected');
        } catch (AuraHandledException e) {
            Assert.isTrue(String.isNotBlank(e.getMessage()));
        }
    }

    @isTest
    static void testSetupRequiresCustomPermission() {
        Profile agentProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User agentUser = new User(
            Alias = 'cvxagt',
            Email = 'cvxagt@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Agent',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = agentProfile.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            Username = 'cvxagt' + String.valueOf(System.currentTimeMillis()) + '@example.com'
        );
        insert agentUser;
        System.runAs(agentUser) {
            try {
                ConvoxUserSetupController.getUsers();
                Assert.fail('Setup should require Convox_Application');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            }
        }
    }

    private static Boolean containsConvoxUser(List<Convox_User__c> users, Id userId) {
        for (Convox_User__c row : users) {
            if (row.Id == userId) {
                return true;
            }
        }
        return false;
    }

    private static Boolean containsUser(List<User> users, Id userId) {
        for (User row : users) {
            if (row.Id == userId) {
                return true;
            }
        }
        return false;
    }
}
