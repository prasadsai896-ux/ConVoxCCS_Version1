@isTest
private class ConvoxUserSetupControllerTest {
    @isTest
    static void testCreateHelpersAndSecret() {
        Convox_User__c agent = new Convox_User__c(
            Name = 'SetupUser1',
            Convox_User_Id__c = 'SetupUser1',
            Active__c = true,
            Agent_Station__c = '1000000001',
            salesforce_user__c = UserInfo.getUserId()
        );
        insert agent;

        Test.startTest();
        Convox_User__c loaded = ConvoxUserSetupController.getUserById(agent.Id);
        String unique = ConvoxUserSetupController.checkUserUniqueness('SetupUser1', 'SetupUser1', null, null);
        String free = ConvoxUserSetupController.checkUserUniqueness('SetupUser2', 'SetupUser2', null, null);
        String mapped = ConvoxUserSetupController.checkUserUniqueness('SetupUser2', 'SetupUser2', null, UserInfo.getUserId());
        ConvoxUserSetupController.storeUserSecret(agent.Id, 'Test@123');
        List<User> available = ConvoxUserSetupController.getAvailableSalesforceUsers(agent.Id);
        List<User> availableOnCreate = ConvoxUserSetupController.getAvailableSalesforceUsers(null);
        List<Convox_User__c> listed = ConvoxUserSetupController.getUsers();
        Test.stopTest();

        Assert.areEqual('SetupUser1', loaded.Name);
        Assert.isNull(loaded.Convox_Password__c);
        Assert.areEqual('User Name already exists', unique);
        Assert.areEqual('', free);
        Assert.areEqual('Salesforce user is already mapped to SetupUser1', mapped);
        Assert.isTrue(containsUser(available, UserInfo.getUserId()));
        Assert.isTrue(containsUser(availableOnCreate, UserInfo.getUserId()));
        Assert.isTrue(containsConvoxUser(listed, agent.Id));
        Convox_User__c stored = [SELECT Convox_Password__c FROM Convox_User__c WHERE Id = :agent.Id];
        Assert.isTrue(String.isNotBlank(stored.Convox_Password__c));
        Assert.areNotEqual('Test@123', stored.Convox_Password__c);
        ConvoxUserSetupController.deleteUser(agent.Id);
        Assert.areEqual(0, [SELECT COUNT() FROM Convox_User__c WHERE Id = :agent.Id]);
    }

    private static Boolean containsConvoxUser(List<Convox_User__c> users, Id userId) {
        for (Convox_User__c row : users) {
            if (row.Id == userId) {
                Assert.isNull(row.Convox_Password__c);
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
