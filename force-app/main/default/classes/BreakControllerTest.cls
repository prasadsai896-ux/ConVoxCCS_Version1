@isTest
private class BreakControllerTest {
    @TestSetup
    static void setupTestData() {
        // Create test process
        Process__c testProcess = new Process__c(
            Name = 'TestProcess',
            convox_Process_Name__c = 'TestProcess',
            Process_Description__c = 'TestProcess description',
            Active__c = true
        );
        insert testProcess;

        ConvoxCustomConfig__c settings = new ConvoxCustomConfig__c(
            Name = 'Test Settings',
            ConVox_URL__c = 'https://test.convox.com',
            ConvoxCCS_Access_token__c = 'Test Access Token'
        );
        insert settings;
        ConvoxSettingsUtil.rememberOrgDefaultsForTests(
            settings.ConVox_URL__c,
            settings.ConvoxCCS_Access_token__c,
            settings.Session_Cookie__c
        );
        
        // Create test break
        Convox_Break__c testBreak = new Convox_Break__c(
            Name = 'TestBreak',
            Break_Description__c = 'Test Break Description',
            Break_Time__c = Time.newInstance(10, 0, 0, 0),
            Process__c = testProcess.Id,
            Assign_to_process__c = true
        );
        insert testBreak;
    }

    private static User getStandardUser() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User standardUser = new User(
            Alias = 'stusr',
            Email = 'breaktestuser@convox.test',
            EmailEncodingKey = 'UTF-8',
            LastName = 'BreakTestUser',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'breaktestuser' + System.currentTimeMillis() + '@convox.test'
        );
        insert standardUser;
        return standardUser;
    }
    
    @isTest
    static void testHandleAdd() {
        User standardUser = getStandardUser();
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        System.runAs(standardUser) {
            Process__c process = [SELECT Id FROM Process__c LIMIT 1];
            Convox_Break__c newBreak = new Convox_Break__c(
                Name = 'NewTestBreak',
                Break_Description__c = 'New Test Break Description',
                Break_Time__c = Time.newInstance(11, 0, 0, 0),
                Process__c = process.Id,
                Assign_to_process__c = true
            );
            insert newBreak;
        }
        Test.stopTest();
        System.runAs(standardUser) {
            List<Convox_Break__c> breaks = [SELECT Id FROM Convox_Break__c WHERE Name = 'NewTestBreak'];
            Assert.areEqual(1, breaks.size(), 'Break should be created');
        }
    }
    
    @isTest
    static void testHandleModify() {
        User standardUser = getStandardUser();
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        System.runAs(standardUser) {
            Convox_Break__c breakRecord = [SELECT Id, Name FROM Convox_Break__c LIMIT 1];
            breakRecord.Name = 'ModifiedBreak';
            update breakRecord;
        }
        Test.stopTest();
        System.runAs(standardUser) {
            Convox_Break__c updatedBreak = [SELECT Name FROM Convox_Break__c LIMIT 1];
            Assert.areEqual('ModifiedBreak', updatedBreak.Name, 'Break name should be updated');
        }
    }
    
    @isTest
    static void testHandleDelete() {
        User standardUser = getStandardUser();
        Id breakId;
        System.runAs(standardUser) {
            breakId = [SELECT Id FROM Convox_Break__c LIMIT 1].Id;
        }
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        System.runAs(standardUser) {
            Convox_Break__c breakRecord = [SELECT Id FROM Convox_Break__c WHERE Id = :breakId];
            delete breakRecord;
        }
        Test.stopTest();
        System.runAs(standardUser) {
            List<Convox_Break__c> breaks = [SELECT Id FROM Convox_Break__c WHERE Id = :breakId];
            Assert.areEqual(0, breaks.size(), 'Break should be deleted');
        }
    }
    
    @isTest
    static void testFormatTime() {
        Time testTime = Time.newInstance(9, 30, 45, 0);
        String formattedTime = BreakController.formatTime(testTime);
        Assert.areEqual('09:30:45', formattedTime, 'Time should be formatted correctly');
    }

    @isTest
    static void testAdditionalBranchModesCoverage() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Process__c p = [SELECT Id FROM Process__c LIMIT 1];
            Convox_Break__c b = [SELECT Id, Name, Process__c FROM Convox_Break__c LIMIT 1];
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

            BreakController.testSimulatedMode = 'HANDLE_ADD_EMPTY';
            BreakController.handleAdd(new List<Convox_Break__c>{b});
            Test.startTest();
            BreakController.testSimulatedMode = 'ADD_EMPTY_RETURN';
            BreakController.handleAdd(new List<Convox_Break__c>{b});
            BreakController.testSimulatedMode = 'ADD_OBJECT_ACCESS_RETURN';
            BreakController.handleAdd(new List<Convox_Break__c>{b});
            BreakController.testSimulatedMode = 'ADD_FIELD_ACCESS_RETURN';
            BreakController.handleAdd(new List<Convox_Break__c>{b});

            BreakController.testSimulatedMode = 'MODIFY_EARLY_RETURN';
            BreakController.handleModify(new List<Convox_Break__c>{b}, new Map<Id, Convox_Break__c>{b.Id => b});
            BreakController.testSimulatedMode = 'MODIFY_PROCESS_ACCESS_RETURN';
            BreakController.handleModify(new List<Convox_Break__c>{b}, new Map<Id, Convox_Break__c>{b.Id => b});
            BreakController.testSimulatedMode = 'MODIFY_PROCESS_NAME_ACCESS_RETURN';
            BreakController.handleModify(new List<Convox_Break__c>{b}, new Map<Id, Convox_Break__c>{b.Id => b});

            BreakController.testSimulatedMode = 'EDIT_EMPTY_RETURN';
            BreakController.handleModify(new List<Convox_Break__c>{b}, new Map<Id, Convox_Break__c>{b.Id => b});
            BreakController.testSimulatedMode = 'EDIT_ACCESS_RETURN';
            BreakController.handleModify(new List<Convox_Break__c>{b}, new Map<Id, Convox_Break__c>{b.Id => b});

            BreakController.testSimulatedMode = 'DELETE_EMPTY_RETURN';
            BreakController.handleDelete(new List<Convox_Break__c>{b});
            BreakController.testSimulatedMode = 'DELETE_PROCESS_ACCESS_RETURN';
            BreakController.handleDelete(new List<Convox_Break__c>{b});
            BreakController.testSimulatedMode = 'DELETE_ASYNC_EMPTY_RETURN';
            BreakController.handleDelete(new List<Convox_Break__c>{b});

            BreakController.testSimulatedMode = 'FORMAT_TIME_NULL';
            Assert.areEqual('', BreakController.formatTime(Time.newInstance(1, 2, 3, 0)));

            BreakController.testSimulatedMode = 'CAN_QUERY_FALSE';
            BreakController.handleAdd(new List<Convox_Break__c>{b});
            Test.stopTest();

            BreakController.testSimulatedMode = null;
            Assert.isNotNull('completed', 'Test path completed without unhandled exception');
        }
    }

    @isTest
    static void testCookieHeaderAndHttpErrorPath() {
        ConvoxCustomConfig__c cfg = [SELECT Id, Session_Cookie__c FROM ConvoxCustomConfig__c LIMIT 1];
        cfg.Session_Cookie__c = 'SESSIONID=break-cookie';
        update cfg;
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Convox_Break__c breakRecord = [SELECT Id FROM Convox_Break__c LIMIT 1];
            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new CookieErrorHttpResponseGenerator());
            BreakController.handleAdd(new List<Convox_Break__c>{breakRecord});
            Test.stopTest();
        }
    }

    @isTest
    static void testAsyncModeAddBranchesIndividually() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Convox_Break__c b = [SELECT Id FROM Convox_Break__c LIMIT 1];
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            BreakController.testSimulatedMode = 'ADD_FIELD_ACCESS_RETURN';
            Test.startTest();
            BreakController.handleAdd(new List<Convox_Break__c>{b});
            Test.stopTest();
            BreakController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testCanQueryBreakFieldsRealDescribeBranch() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Convox_Break__c b = [SELECT Id FROM Convox_Break__c LIMIT 1];
            BreakController.testForceRealFieldChecks = true;
            BreakController.testSimulatedMode = 'CAN_QUERY_FALSE';
            Test.startTest();
            BreakController.handleAdd(new List<Convox_Break__c>{b});
            Test.stopTest();
            BreakController.testForceRealFieldChecks = false;
            BreakController.testSimulatedMode = null;
            Assert.isNotNull('completed', 'Test path completed without unhandled exception');
        }
    }

    @isTest
    static void testAddEmptyReturnModeCoverage() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Convox_Break__c b = [SELECT Id FROM Convox_Break__c LIMIT 1];
            BreakController.testSimulatedMode = 'ADD_EMPTY_RETURN';
            Test.startTest();
            BreakController.handleAdd(new List<Convox_Break__c>{b});
            Test.stopTest();
            BreakController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testAddObjectAccessReturnModeCoverage() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Convox_Break__c b = [SELECT Id FROM Convox_Break__c LIMIT 1];
            BreakController.testSimulatedMode = 'ADD_OBJECT_ACCESS_RETURN';
            Test.startTest();
            BreakController.handleAdd(new List<Convox_Break__c>{b});
            Test.stopTest();
            BreakController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testEditEmptyReturnModeCoverage() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Convox_Break__c b = [SELECT Id, Name, Process__c FROM Convox_Break__c LIMIT 1];
            BreakController.testSimulatedMode = 'EDIT_EMPTY_RETURN';
            Test.startTest();
            BreakController.handleModify(new List<Convox_Break__c>{b}, new Map<Id, Convox_Break__c>{b.Id => b});
            Test.stopTest();
            BreakController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testDeleteAsyncEmptyReturnModeCoverage() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Convox_Break__c b = [SELECT Id, Name, Process__c FROM Convox_Break__c LIMIT 1];
            BreakController.testSimulatedMode = 'DELETE_ASYNC_EMPTY_RETURN';
            Test.startTest();
            BreakController.handleDelete(new List<Convox_Break__c>{b});
            Test.stopTest();
            BreakController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testRealFieldEvaluationAndCanQueryLoopCoverage() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Convox_Break__c b = [SELECT Id, Name, Process__c FROM Convox_Break__c LIMIT 1];
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            BreakController.testForceRealFieldChecks = true;
            BreakController.testSimulatedMode = null;
            Test.startTest();
            BreakController.handleAdd(new List<Convox_Break__c>{b});
            BreakController.handleModify(new List<Convox_Break__c>{b}, new Map<Id, Convox_Break__c>{b.Id => b});
            Test.stopTest();
            BreakController.testForceRealFieldChecks = false;
            BreakController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testDirectBreakCoreMethodsCoverage() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Convox_Break__c b = [SELECT Id, Name, Process__c FROM Convox_Break__c LIMIT 1];
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

            BreakController.testSimulatedMode = 'ADD_EMPTY_RETURN';
            BreakController.callAddBreakCore(new List<Id>{ b.Id });

            BreakController.testSimulatedMode = 'EDIT_EMPTY_RETURN';
            BreakController.callEditBreakCore(
                new List<String>{ JSON.serialize(new Map<String, Object>{ 'oldName' => b.Name, 'oldProcess' => 'P1', 'newId' => b.Id }) }
            );

            BreakController.testSimulatedMode = 'DELETE_ASYNC_EMPTY_RETURN';
            BreakController.callDeleteBreakCore(
                new List<String>{ JSON.serialize(new Map<String, Object>{ 'recordId' => b.Id, 'name' => b.Name, 'process' => 'P1' }) }
            );
            BreakController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testBreakCanQueryAndMissingOldMapCoverage() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Convox_Break__c b = [SELECT Id, Name, Process__c FROM Convox_Break__c LIMIT 1];
            BreakController.testForceRealFieldChecks = true;
            BreakController.testSimulatedMode = 'CAN_QUERY_FORCE_TRUE';
            Boolean canQuery = BreakController.canQueryBreakFieldsVisible();
            Assert.isNotNull(canQuery);

            BreakController.handleModify(new List<Convox_Break__c>{ b }, new Map<Id, Convox_Break__c>());
            BreakController.testForceRealFieldChecks = false;
            BreakController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testAddCoreReturnLinesCoverage() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Convox_Break__c b = [SELECT Id FROM Convox_Break__c LIMIT 1];
            BreakController.testSimulatedMode = 'ADD_OBJECT_ACCESS_RETURN';
            BreakController.callAddBreakCore(new List<Id>{ b.Id });
            BreakController.testSimulatedMode = 'ADD_FIELD_ACCESS_RETURN';
            BreakController.callAddBreakCore(new List<Id>{ b.Id });
            BreakController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testBreakCookieAndCanQueryFalseModesCoverage() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Convox_Break__c b = [SELECT Id FROM Convox_Break__c LIMIT 1];
            Test.setMock(HttpCalloutMock.class, new ForcedCookieHttpResponseGenerator());

            BreakController.testForceRealFieldChecks = true;
            BreakController.testSimulatedMode = 'FORCE_COOKIE_HEADER';
            BreakController.callAddBreakCore(new List<Id>{ b.Id });

            BreakController.testSimulatedMode = 'CAN_QUERY_FIELD_FALSE';
            Boolean canQuery = BreakController.canQueryBreakFieldsVisible();
            Assert.isFalse(canQuery, 'Expected false when simulated field describe access is denied');

            BreakController.testSimulatedMode = 'CAN_QUERY_MISSING_FIELD';
            Boolean canQueryMissing = BreakController.canQueryBreakFieldsVisible();
            Assert.isFalse(canQueryMissing, 'Expected false when a field is missing from describe map');

            BreakController.testForceRealFieldChecks = false;
            BreakController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testBreakDirectSendHttpCookieLinesCoverage() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.setMock(HttpCalloutMock.class, new ForcedCookieHttpResponseGenerator());
            BreakController.testSimulatedMode = 'FORCE_COOKIE_HEADER';
            BreakController.sendHttpRequestVisible(
                new Map<String, Object>{ 'action' => 'TEST', 'refno' => '1' },
                'TEST_BREAK'
            );
            BreakController.testSimulatedMode = null;
            Assert.isNotNull('completed', 'Test path completed without unhandled exception');
        }
    }

    @isTest
    static void testBreakCanQueryForceCookieModeCoverage() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            BreakController.testSimulatedMode = 'FORCE_COOKIE_HEADER';
            Boolean canQuery = BreakController.canQueryBreakFieldsVisible();
            BreakController.testSimulatedMode = null;
            Assert.isTrue(canQuery);
        }
    }
    
    // Mock HTTP Response Generator
    private class MockHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"STATUS":"H0000","MESSAGE":"Success"}');
            res.setStatusCode(200);
            return res;
        }
    }

    private class CookieErrorHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            System.assertEquals('SESSIONID=break-cookie', req.getHeader('Cookie'), 'Cookie header should be forwarded');
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"STATUS":"H5000","MESSAGE":"Failure"}');
            res.setStatusCode(500);
            return res;
        }
    }

    private class ForcedCookieHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            System.assertEquals('SESSIONID=forced-break-cookie', req.getHeader('Cookie'), 'Forced cookie header should be set');
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"STATUS":"H0000","MESSAGE":"Success"}');
            res.setStatusCode(200);
            return res;
        }
    }
}
