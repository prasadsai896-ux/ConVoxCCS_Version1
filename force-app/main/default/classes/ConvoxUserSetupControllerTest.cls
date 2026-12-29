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
        String unique = ConvoxUserSetupController.checkUserUniqueness('SetupUser1', 'SetupUser1', null);
        String free = ConvoxUserSetupController.checkUserUniqueness('SetupUser2', 'SetupUser2', null);
        ConvoxUserSetupController.storeUserSecret(agent.Id, 'Test@123');
        List<User> available = ConvoxUserSetupController.getAvailableSalesforceUsers(agent.Id);
        Test.stopTest();

        Assert.areEqual('SetupUser1', loaded.Name);
        Assert.isNull(loaded.Convox_Password__c);
        Assert.areEqual('User Name already exists', unique);
        Assert.areEqual('', free);
        Assert.isNotNull(available);
        Convox_User__c stored = [SELECT Convox_Password__c FROM Convox_User__c WHERE Id = :agent.Id];
        Assert.isTrue(String.isNotBlank(stored.Convox_Password__c));
        Assert.areNotEqual('Test@123', stored.Convox_Password__c);
    }
}
