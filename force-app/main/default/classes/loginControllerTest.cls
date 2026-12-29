@isTest
private class loginControllerTest {
    @TestSetup
    static void setupTestData() {
        Convox_User__c agent = new Convox_User__c(
            Name = 'TestConvoxUser',
            Convox_User_Id__c = 'TestConvoxUser',
            Convox_Password__c = PasswordEncryptionUtil.encryptPassword('Test@123'),
            Agent_Station__c = '1000000001',
            Active__c = true,
            salesforce_user__c = UserInfo.getUserId()
        );
        insert agent;
    }

    @isTest
    static void testLoginSuccessWritesNoCallout() {
        Test.startTest();
        String response = loginController.loginUser('TestConvoxUser', 'Test@123', 'false', '1000000001');
        Test.stopTest();
        Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(response);
        Assert.areEqual('LI000', parsed.get('STATUS'));
        Assert.areEqual('TestConvoxUser', parsed.get('userId'));
        Assert.isFalse(response.contains('Test@123'));
    }

    @isTest
    static void testLoginRejectsWrongPassword() {
        Test.startTest();
        String response = loginController.loginUser('TestConvoxUser', 'Wrong@123', 'false', '1000000001');
        Test.stopTest();
        Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(response);
        Assert.areEqual('LI001', parsed.get('STATUS'));
    }

    @isTest
    static void testGetUserDetailsAndActiveSession() {
        Convox_User__c details = loginController.getUserDetails();
        Assert.areEqual('TestConvoxUser', details.Name);
        Map<String, Object> sessionCheck = loginController.checkActiveSession('TestConvoxUser');
        Assert.areEqual(true, sessionCheck.get('hasActiveSession'));
    }

    @isTest
    static void testLogoutClosesOpenCall() {
        String callResponse = CallControlHandler.makeOutboundCall('TestConvoxUser', '9999999999');
        Map<String, Object> callParsed = (Map<String, Object>) JSON.deserializeUntyped(callResponse);
        Assert.areEqual('CL000', callParsed.get('STATUS'));
        Test.startTest();
        String logoutResponse = loginController.logoutUser('TestConvoxUser');
        Test.stopTest();
        Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(logoutResponse);
        Assert.areEqual('LO000', parsed.get('STATUS'));
        Convox_Call_Log__c logRecord = [
            SELECT Call_Status__c, End_Time__c
            FROM Convox_Call_Log__c
            WHERE Call_Reference__c = :(String) callParsed.get('convoxid')
            LIMIT 1
        ];
        Assert.areEqual('COMPLETED', logRecord.Call_Status__c);
        Assert.isNotNull(logRecord.End_Time__c);
        Assert.isNotNull(logRecord.End_Time__c);
    }
}
