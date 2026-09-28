@isTest
private class FetchProcessDetailsTest {
    private static User agentUser() {
        return [SELECT Id FROM User WHERE Alias = 'fpdusr' LIMIT 1];
    }

    @testSetup
    static void setup() {
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        User agent = new User(
            Alias = 'fpdusr',
            Email = 'fpdusr@convox.test',
            EmailEncodingKey = 'UTF-8',
            LastName = 'FetchProcess',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = adminProfile.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'fpdusr' + System.currentTimeMillis() + '@convox.test'
        );
        insert agent;
        List<PermissionSetAssignment> grants = new List<PermissionSetAssignment>();
        for (PermissionSet ps : [
            SELECT Id FROM PermissionSet
            WHERE Name IN ('Convox_Permisssions', 'Convox_User', 'Convox_setup_page')
        ]) {
            grants.add(new PermissionSetAssignment(AssigneeId = agent.Id, PermissionSetId = ps.Id));
        }
        insert grants;
        System.runAs(agent) {
            insertTestData();
        }
    }

    private static void insertTestData() {
        // Create test config
        ConvoxCustomConfig__c settings = new ConvoxCustomConfig__c(
            Name = 'Test Settings',
            ConVox_URL__c = 'https://test.convox.com',
            ConvoxCCS_Access_token__c = 'Test Access Token'
        );
        insert settings;

        // Create a process
        Process__c process = new Process__c(
            Name = 'TestProcess',
            Process_Type__c = 'inbound',
            Active__c = true,
            Process_Description__c = 'Test Description',
             convox_Process_Name__c = 'TestProcess'
        );
        insert process;

        // Create related Convox_Disposition__c
        Convox_Disposition__c disp = new Convox_Disposition__c(
            Name = 'TestDisposition',
            Disposition_Code__c = 'D1',
            Active__c = true,
            Add_to_Process__c = true,
            Process__c = process.Id
        );
        insert disp;

        // Create related Convox_Break__c
        Convox_Break__c brk = new Convox_Break__c(
            Name = 'TestBreak',
            Break_Time__c = Time.newInstance(0, 10, 0, 0),  // Time field
            Break_Description__c = 'Test Break',
            Assign_to_process__c = true,
            Process__c = process.Id
        );
        insert brk;

        // Create user
        Convox_User__c user = new Convox_User__c(
            Name = 'TestUser',
            Convox_User_Id__c = 'U123',
            Allow_Hot_Transfer__c = true,
            Enable_AutoAnswer__c = true,
            Enable_Followups__c = true,
            Convox_Access_Token__c = 'token',
            Active__c = true  ,
            Convox_Password__c = 'password@123',
            salesforce_user__c = UserInfo.getUserId()
        );
        insert user;

        // Create session
        convox_user_session__c session = new convox_user_session__c(
            Convox_User_name__c = user.Id,
            Is_logged_in__c = true,
            Agent_Status__c = 'Available',  // Required field
            Agent_Status_Reason__c = 'Ready'  // Required field
        );
        insert session;
    }

    @isTest
    static void testGetDispositionsByProcess() {
        System.runAs(agentUser()) {
            Test.startTest();
            List<Convox_Disposition__c> result = FetchProcessDetails.getDispositionsByProcess('TestProcess');
            Test.stopTest();
            Assert.areEqual(1, result.size(), 'Should find one disposition');
            Assert.areEqual('D1', result[0].Disposition_Code__c, 'Should match the test disposition code');
        }
    }

    @isTest
    static void testGetBreaksByProcess() {
        System.runAs(agentUser()) {
            Test.startTest();
            List<Convox_Break__c> result = FetchProcessDetails.getBreaksByProcess('TestProcess');
            Test.stopTest();
            Assert.areEqual(1, result.size(), 'Should find one break record');
            Assert.areEqual('TestBreak', result[0].Name, 'Should match the test break name');
        }
    }

    @isTest
    static void testGetProcessSettings() {
        System.runAs(agentUser()) {
            Test.startTest();
            Process__c proc = FetchProcessDetails.getProcessSettings('TestProcess');
            Test.stopTest();
            Assert.areNotEqual(null, proc, 'Should find the process');
            Assert.areEqual('inbound', proc.Process_Type__c, 'Should match the test process type');
        }
    }

    @isTest
    static void testGetUserSettings() {
        System.runAs(agentUser()) {
            Test.startTest();
            Convox_User__c user = FetchProcessDetails.getUserSettings('U123');
            Test.stopTest();
            Assert.areNotEqual(null, user, 'Should find the user');
            Assert.areEqual(true, user.Allow_Hot_Transfer__c, 'Hot transfer setting should be returned without the access token');
        }
    }

    @isTest
    static void testGetSessionData() {
        System.runAs(agentUser()) {
            Test.startTest();
            convox_user_session__c session = FetchProcessDetails.getSessionData('U123');
            Test.stopTest();
            Assert.areNotEqual(null, session, 'Should find the session');
            Assert.areEqual(true, session.Is_logged_in__c, 'Session should be logged in');
            Assert.areEqual('Available', session.Agent_Status__c, 'Should have correct status');
        }
    }

    @isTest
    static void testGetDispositionsByProcessNoResults() {
        List<Convox_Disposition__c> result = FetchProcessDetails.getDispositionsByProcess('NoSuchProcess');
        Assert.areEqual(0, result.size(), 'Should find no dispositions');
    }

    @isTest
    static void testGetBreaksByProcessNoResults() {
        List<Convox_Break__c> result = FetchProcessDetails.getBreaksByProcess('NoSuchProcess');
        Assert.areEqual(0, result.size(), 'Should find no breaks');
    }

    @isTest
    static void testGetProcessSettingsNoResults() {
        Process__c proc = FetchProcessDetails.getProcessSettings('NoSuchProcess');
        Assert.areEqual(null, proc, 'Should find no process');
    }

    @isTest
    static void testGetUserSettingsNoResults() {
        Convox_User__c user = FetchProcessDetails.getUserSettings('NoSuchUser');
        Assert.areEqual(null, user, 'Should find no user');
    }

    @isTest
    static void testGetSessionDataNoResults() {
     try {
    FetchProcessDetails.getSessionData('NoSuchUser');
    Assert.fail( 'Should have thrown AuraHandledException');
} catch (AuraHandledException e) {

    Assert.isNotNull(e.getMessage(), 'Expected AuraHandledException message');
}
    }

    @isTest
    static void testGetSessionDataNullUserId() {
        try {
            FetchProcessDetails.getSessionData(null);
            Assert.fail('Expected exception for null user id');
        } catch (AuraHandledException e) {
            Assert.isNotNull(e.getMessage(), 'Expected AuraHandledException message');
        }
    }

    @isTest
    static void testGetMethodsWithNullProcessName() {
        List<Convox_Disposition__c> dispositions = FetchProcessDetails.getDispositionsByProcess(null);
        List<Convox_Break__c> breaks = FetchProcessDetails.getBreaksByProcess(null);
        Process__c processRec = FetchProcessDetails.getProcessSettings(null);

        Assert.areNotEqual(null, dispositions, 'Dispositions should return an empty list, not null');
        Assert.areNotEqual(null, breaks, 'Breaks should return an empty list, not null');
        Assert.areEqual(null, processRec, 'Process settings should be null for null process');
    }

    @isTest
    static void testForcedExceptionPathsReturnSafeDefaults() {
        FetchProcessDetails.testForceException = true;
        Test.startTest();
        List<Convox_Disposition__c> dispositions = FetchProcessDetails.getDispositionsByProcess('TestProcess');
        List<Convox_Break__c> breaks = FetchProcessDetails.getBreaksByProcess('TestProcess');
        Process__c processRec = FetchProcessDetails.getProcessSettings('TestProcess');
        Convox_User__c userRec = FetchProcessDetails.getUserSettings('U123');
        Test.stopTest();
        FetchProcessDetails.testForceException = false;

        Assert.areEqual(0, dispositions.size(), 'Exception path should return empty dispositions');
        Assert.areEqual(0, breaks.size(), 'Exception path should return empty breaks');
        Assert.areEqual(null, processRec, 'Exception path should return null process');
        Assert.areEqual(null, userRec, 'Exception path should return null user');
    }

    @isTest
    static void testForcedExceptionPathForSessionData() {
        FetchProcessDetails.testForceException = true;
        try {
            FetchProcessDetails.getSessionData('U123');
            Assert.fail('Expected exception from forced session path');
        } catch (AuraHandledException e) {
            Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled exception in session path');
        } finally {
            FetchProcessDetails.testForceException = false;
        }
    }

    @isTest
    static void testRealFlsCheckFailurePaths() {
        FetchProcessDetails.testForceRealFlsChecks = true;
        FetchProcessDetails.testSimulateReadAccessDenied = true;
        try {
            Assert.areEqual(0, FetchProcessDetails.getDispositionsByProcess('TestProcess').size(), 'No access path should return empty list for dispositions');
            Assert.areEqual(0, FetchProcessDetails.getBreaksByProcess('TestProcess').size(), 'No access path should return empty list for breaks');
            Assert.areEqual(null, FetchProcessDetails.getProcessSettings('TestProcess'), 'No access path should return null for process');
            Assert.areEqual(null, FetchProcessDetails.getUserSettings('U123'), 'No access path should return null for user');
            try {
                FetchProcessDetails.getSessionData('U123');
                Assert.fail('Expected session access error when real FLS checks are forced');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled session error');
            }
        } finally {
            FetchProcessDetails.testForceRealFlsChecks = false;
            FetchProcessDetails.testSimulateReadAccessDenied = false;
        }
    }
}
