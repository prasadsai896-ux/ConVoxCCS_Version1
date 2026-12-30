@isTest
private class CallControlHandlerTest {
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
        insert new Convox_User__c(
            Name = 'TestConvoxUser',
            Convox_User_Id__c = 'TestConvoxUser',
            Convox_Password__c = PasswordEncryptionUtil.encryptPassword('Test@123'),
            Agent_Station__c = '1000000001',
            Active__c = true,
            salesforce_user__c = UserInfo.getUserId()
        );
    }

    @isTest
    static void testSampleOutboundCallWritesLog() {
        Test.startTest();
        Map<String, Object> response = CallControlHandler.makeOutboundCall('TestConvoxUser', '9999999999');
        Test.stopTest();
        Assert.areEqual(true, response.get('success'));
        Convox_Call_Log__c logRecord = [
            SELECT Customer_Number__c, Direction__c, Call_Status__c, Call_Reference__c, Salesforce_User__c
            FROM Convox_Call_Log__c
            LIMIT 1
        ];
        Assert.areEqual('9999999999', logRecord.Customer_Number__c);
        Assert.areEqual('Outbound', logRecord.Direction__c);
        Assert.areEqual('DIALING', logRecord.Call_Status__c);
        Assert.areEqual(UserInfo.getUserId(), logRecord.Salesforce_User__c);
        Assert.isTrue(logRecord.Call_Reference__c.startsWith('SAMPLE-'));
    }

    @isTest
    static void testCallStatusMovesToWrapup() {
        CallControlHandler.makeOutboundCall('TestConvoxUser', '9999999999');
        Test.startTest();
        CallControlHandler.updateCallStatus('TestConvoxUser', 'ONCALL');
        CallControlHandler.updateCallStatus('TestConvoxUser', 'WRAPUP');
        Test.stopTest();
        Convox_Call_Log__c logRecord = [
            SELECT Call_Status__c, End_Time__c
            FROM Convox_Call_Log__c
            LIMIT 1
        ];
        Assert.areEqual('WRAPUP', logRecord.Call_Status__c);
        Assert.isNotNull(logRecord.End_Time__c);
        Assert.areEqual(1, [SELECT COUNT() FROM Convox_Call_Log__c]);
    }

    @isTest
    static void testOneCallMovesFromDialingToIdle() {
        Map<String, Object> startedBody = CallControlHandler.makeOutboundCall('TestConvoxUser', '9999999999');
        Assert.areEqual('DIALING', startedBody.get('callStatus'));

        Map<String, Object> blockedBody = CallControlHandler.makeOutboundCall('TestConvoxUser', '8888888888');
        Assert.areEqual(false, blockedBody.get('success'));

        Test.startTest();
        CallControlHandler.updateCallStatus('TestConvoxUser', 'ONCALL');
        CallControlHandler.updateCallStatus('TestConvoxUser', 'WRAPUP');
        CallControlHandler.updateCallStatus('TestConvoxUser', 'COMPLETED');
        Test.stopTest();

        Convox_Call_Log__c logRecord = [
            SELECT Call_Status__c, End_Time__c
            FROM Convox_Call_Log__c
            LIMIT 1
        ];
        Assert.areEqual('COMPLETED', logRecord.Call_Status__c);
        Assert.isNotNull(logRecord.End_Time__c);
        Assert.areEqual(0, [SELECT COUNT() FROM Convox_Call_Log__c WHERE Call_Status__c != 'COMPLETED']);

        Map<String, Object> nextBody = CallControlHandler.makeOutboundCall('TestConvoxUser', '7777777777');
        Assert.areEqual(true, nextBody.get('success'));
        Assert.areEqual(2, [SELECT COUNT() FROM Convox_Call_Log__c]);
    }

    @isTest
    static void testCallWithoutAgentFails() {
        Map<String, Object> response = CallControlHandler.makeOutboundCall('MissingUser', '9999999999');
        Assert.areEqual(false, response.get('success'));
        Assert.areEqual(0, [SELECT COUNT() FROM Convox_Call_Log__c]);
    }

    @isTest
    static void testOpenCallCanBeRestoredAndInvalidStatusRejected() {
        CallControlHandler.makeOutboundCall('TestConvoxUser', '9999999999');
        Map<String, Object> openCall = CallControlHandler.getOpenCall('TestConvoxUser');
        Assert.areEqual(true, openCall.get('success'));
        Assert.areEqual('DIALING', openCall.get('callStatus'));
        Assert.areEqual('9999999999', openCall.get('phoneNumber'));
        Map<String, Object> invalid = CallControlHandler.updateCallStatus('TestConvoxUser', 'HOLD');
        Assert.areEqual(false, invalid.get('success'));
        Convox_Call_Log__c logRecord = [SELECT Call_Status__c FROM Convox_Call_Log__c LIMIT 1];
        Assert.areEqual('DIALING', logRecord.Call_Status__c);
        Map<String, Object> skipped = CallControlHandler.updateCallStatus('TestConvoxUser', 'WRAPUP');
        Assert.areEqual(false, skipped.get('success'));
    }

    @isTest
    static void testInvalidPhoneIsRejected() {
        Map<String, Object> response = CallControlHandler.makeOutboundCall('TestConvoxUser', '12ab');
        Assert.areEqual(false, response.get('success'));
        Assert.areEqual(0, [SELECT COUNT() FROM Convox_Call_Log__c]);
    }

    @isTest
    static void testTriggerRejectsInvalidInsertAndTransition() {
        Convox_User__c agent = [SELECT Id FROM Convox_User__c LIMIT 1];
        try {
            insert new Convox_Call_Log__c(
                Name = 'BadStart',
                Convox_User__c = agent.Id,
                Salesforce_User__c = UserInfo.getUserId(),
                Customer_Number__c = '9999999999',
                Direction__c = 'Outbound',
                Call_Status__c = 'ONCALL',
                Start_Time__c = System.now(),
                Call_Reference__c = 'SAMPLE-BAD'
            );
            Assert.fail('Insert must start as DIALING');
        } catch (DmlException e) {
            Assert.isTrue(e.getMessage().contains('DIALING'));
        }
        CallControlHandler.makeOutboundCall('TestConvoxUser', '9999999999');
        Convox_Call_Log__c logRecord = [SELECT Id, Call_Status__c FROM Convox_Call_Log__c LIMIT 1];
        logRecord.Call_Status__c = 'WRAPUP';
        try {
            update logRecord;
            Assert.fail('DIALING cannot move directly to WRAPUP');
        } catch (DmlException e) {
            Assert.isTrue(e.getMessage().contains('WRAPUP'));
        }
    }

    @isTest
    static void testAgentPermissionSetCanPlaceCall() {
        Profile agentProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User agentUser = new User(
            Alias = 'cvxcal',
            Email = 'cvxcal@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Agent',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = agentProfile.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            Username = 'cvxcal' + String.valueOf(System.currentTimeMillis()) + '@example.com'
        );
        insert agentUser;
        PermissionSet agentAccess = [SELECT Id FROM PermissionSet WHERE Name = 'Convox_User' LIMIT 1];
        insert new PermissionSetAssignment(AssigneeId = agentUser.Id, PermissionSetId = agentAccess.Id);
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert new Convox_User__c(
                Name = 'CallUser1',
                Convox_User_Id__c = 'CallUser1',
                Convox_Password__c = PasswordEncryptionUtil.encryptPassword('Test@123'),
                Agent_Station__c = '1000000001',
                Active__c = true,
                salesforce_user__c = agentUser.Id,
                OwnerId = agentUser.Id
            );
        }
        System.runAs(agentUser) {
            Map<String, Object> started = CallControlHandler.makeOutboundCall('CallUser1', '9999999999');
            Assert.areEqual(true, started.get('success'));
            Map<String, Object> oncall = CallControlHandler.updateCallStatus('CallUser1', 'ONCALL');
            Assert.areEqual(true, oncall.get('success'));
            Map<String, Object> wrapup = CallControlHandler.updateCallStatus('CallUser1', 'WRAPUP');
            Assert.areEqual(true, wrapup.get('success'));
            Map<String, Object> completed = CallControlHandler.updateCallStatus('CallUser1', 'COMPLETED');
            Assert.areEqual(true, completed.get('success'));
        }
    }
}
