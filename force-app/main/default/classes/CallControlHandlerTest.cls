@isTest
private class CallControlHandlerTest {
    @TestSetup
    static void setupTestData() {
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
        String response = CallControlHandler.makeOutboundCall('TestConvoxUser', '9999999999');
        Test.stopTest();
        Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(response);
        Assert.areEqual('CL000', parsed.get('STATUS'));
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
    static void testHoldMuteAndEndUpdateSameLog() {
        CallControlHandler.makeOutboundCall('TestConvoxUser', '9999999999');
        Test.startTest();
        CallControlHandler.updateCallStatus('TestConvoxUser', 'HOLD');
        CallControlHandler.updateCallStatus('TestConvoxUser', 'MUTE');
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
        String started = CallControlHandler.makeOutboundCall('TestConvoxUser', '9999999999');
        Map<String, Object> startedBody = (Map<String, Object>) JSON.deserializeUntyped(started);
        Assert.areEqual('DIALING', startedBody.get('callStatus'));

        String blocked = CallControlHandler.makeOutboundCall('TestConvoxUser', '8888888888');
        Map<String, Object> blockedBody = (Map<String, Object>) JSON.deserializeUntyped(blocked);
        Assert.areEqual('ERR', blockedBody.get('STATUS'));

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

        String nextCall = CallControlHandler.makeOutboundCall('TestConvoxUser', '7777777777');
        Map<String, Object> nextBody = (Map<String, Object>) JSON.deserializeUntyped(nextCall);
        Assert.areEqual('CL000', nextBody.get('STATUS'));
        Assert.areEqual(2, [SELECT COUNT() FROM Convox_Call_Log__c]);
    }

    @isTest
    static void testCallWithoutAgentFails() {
        String response = CallControlHandler.makeOutboundCall('MissingUser', '9999999999');
        Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(response);
        Assert.areEqual('ERR', parsed.get('STATUS'));
        Assert.areEqual(0, [SELECT COUNT() FROM Convox_Call_Log__c]);
    }
}
