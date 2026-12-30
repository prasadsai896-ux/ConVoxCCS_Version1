@isTest
private class loginControllerTest {
    @TestSetup
    static void setupTestData() {
        PermissionSet agentAccess = [SELECT Id FROM PermissionSet WHERE Name = 'Convox_User' LIMIT 1];
        List<PermissionSetAssignment> existing = [
            SELECT Id
            FROM PermissionSetAssignment
            WHERE AssigneeId = :UserInfo.getUserId()
            AND PermissionSetId = :agentAccess.Id
        ];
        if (existing.isEmpty()) {
            System.runAs(new User(Id = UserInfo.getUserId())) {
                insert new PermissionSetAssignment(
                    AssigneeId = UserInfo.getUserId(),
                    PermissionSetId = agentAccess.Id
                );
            }
        }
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
        Map<String, Object> response = loginController.loginUser('TestConvoxUser', 'Test@123', '1000000001');
        Test.stopTest();
        Assert.areEqual(true, response.get('success'));
        Assert.areEqual('TestConvoxUser', response.get('userId'));
        Assert.isFalse(JSON.serialize(response).contains('Test@123'));
    }

    @isTest
    static void testLoginRejectsWrongPassword() {
        Test.startTest();
        Map<String, Object> response = loginController.loginUser('TestConvoxUser', 'Wrong@123', '1000000001');
        Test.stopTest();
        Assert.areEqual(false, response.get('success'));
    }

    @isTest
    static void testLoginRejectsWrongStation() {
        Test.startTest();
        Map<String, Object> response = loginController.loginUser('TestConvoxUser', 'Test@123', '1000000002');
        Test.stopTest();
        Assert.areEqual(false, response.get('success'));
    }

    @isTest
    static void testGetUserDetails() {
        Convox_User__c details = loginController.getUserDetails();
        Assert.areEqual('TestConvoxUser', details.Name);
    }

    @isTest
    static void testAgentPermissionSetCanLogin() {
        Profile agentProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User agentUser = new User(
            Alias = 'cvxlog',
            Email = 'cvxlog@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Agent',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = agentProfile.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            Username = 'cvxlog' + String.valueOf(System.currentTimeMillis()) + '@example.com'
        );
        insert agentUser;
        PermissionSet agentAccess = [SELECT Id FROM PermissionSet WHERE Name = 'Convox_User' LIMIT 1];
        insert new PermissionSetAssignment(AssigneeId = agentUser.Id, PermissionSetId = agentAccess.Id);
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert new Convox_User__c(
                Name = 'PermUser1',
                Convox_User_Id__c = 'PermUser1',
                Convox_Password__c = PasswordEncryptionUtil.encryptPassword('Test@123'),
                Agent_Station__c = '1000000001',
                Active__c = true,
                salesforce_user__c = agentUser.Id,
                OwnerId = agentUser.Id
            );
        }
        System.runAs(agentUser) {
            Map<String, Object> response = loginController.loginUser('PermUser1', 'Test@123', '1000000001');
            Assert.areEqual(true, response.get('success'));
            Assert.areEqual('PermUser1', response.get('userId'));
        }
    }

    @isTest
    static void testLogoutClosesOpenCall() {
        Map<String, Object> callResponse = CallControlHandler.makeOutboundCall('TestConvoxUser', '9999999999');
        Assert.areEqual(true, callResponse.get('success'));
        Test.startTest();
        loginController.logoutUser('TestConvoxUser');
        Test.stopTest();
        Convox_Call_Log__c logRecord = [
            SELECT Call_Status__c, End_Time__c
            FROM Convox_Call_Log__c
            WHERE Customer_Number__c = '9999999999'
            LIMIT 1
        ];
        Assert.areEqual('COMPLETED', logRecord.Call_Status__c);
        Assert.isNotNull(logRecord.End_Time__c);
    }
}
