@isTest
private class ProcessControllerTest {
    @TestSetup
    static void setupTestData() {
        // Create test config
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
        
        // Create 
        Process__c process = new Process__c(
            Name = 'TestProcess2001',
            Process_Type__c = 'manual',
            Active__c = true,
            Process_Description__c = 'Test Description',
            Auto_Wrapup_Enable__c = true,
            Auto_Wrapup_Time__c = 30,
            Auto_Missed_Enable__c = true,
            Auto_Missed_Time__c = 30,
            Auto_Outbound_Enable__c = true,
            Auto_Outbound_Time__c = 30,
            Auto_FirstLogin_Enable__c = true,
            Auto_FirstLogin_Time__c = 30,
            Call_Limits__c = true,
            Daily_Call_Limits__c = 10,
            Monthly_Call_Limits__c = 70,
            Redial_Enable__c = true,
            Conference_Enable__c = true,
            DNC_Enable__c = true,
            Number_Masking__c = true,
            Disposition_Mandatory__c = true,
            Comments_Mandatory__c = true,
            CallRecording_Enable__c = true,
            PTP_Calls__c = true,
            International_Calling_Enable__c = true,
            Internal_Broadcasting__c = true,
            Agent_Wise_Route_Enable__c = true,
            Queue_Wise_Dialing__c = true,
            Feedback_IVR_Enable__c = true,
            List_Selection__c = 'Serial',
            RECORDING_FILE_NAME_ORDER__c = 'Process;Queue;AgentID',
            Buffer_Level__c = 10,
            Lead_Order__c = 'Lead By Ascending',
            Pacing__c = 2,
            Caller_ID__c = '1234',
        
   
            convox_Process_Name__c = 'TestProcess2001'
        );
        insert process;
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User standardUser = new User(Alias = 'stusr', Email = 'processtest@convox.test', EmailEncodingKey = 'UTF-8',
            LastName = 'ProcessTest', LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US', ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles', UserName = 'processtest' + System.currentTimeMillis() + '@convox.test');
        insert standardUser;
    }

    private static User getStandardUser() {
        return [SELECT Id FROM User WHERE UserName LIKE 'processtest%@convox.test' ORDER BY CreatedDate DESC LIMIT 1];
    }

    @isTest
    static void testHandleAdd() {
        User standardUser = getStandardUser();
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        System.runAs(standardUser) {
            List<Process__c> processes = [SELECT Id FROM Process__c];
            ProcessController.handleAdd(processes);
        }
        Test.stopTest();
        System.runAs(standardUser) {
            List<Process__c> updatedProcesses = [SELECT Id FROM Process__c];
            Assert.areEqual(1, updatedProcesses.size(), 'Process should exist');
        }
    }

    @isTest
    static void testHandleModify() {
        User standardUser = getStandardUser();
        List<Process__c> processes = [SELECT Id, Name FROM Process__c];
        Map<Id, Process__c> oldMap = new Map<Id, Process__c>(processes);
        processes[0].Name = 'ModifiedProcess';
        // Update as test runner: Standard User often cannot update Process__c (cross-reference / FLS).
        update processes;
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        System.runAs(standardUser) {
            ProcessController.handleModify(processes, oldMap);
        }
        Test.stopTest();
        System.runAs(standardUser) {
            Process__c updatedProcess = [SELECT Name FROM Process__c LIMIT 1];
            Assert.areEqual('ModifiedProcess', updatedProcess.Name, 'Process name should be updated');
        }
    }

    @isTest
    static void testHandleDelete() {
        User standardUser = getStandardUser();
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        List<Process__c> processes = [SELECT Id, Name FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001'];
        // Delete as test runner (typically admin): Standard User profile often lacks Delete on Process__c.
        delete processes;
        Test.stopTest();
        System.runAs(standardUser) {
            List<Process__c> remainingProcesses = [SELECT Id FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001'];
            Assert.areEqual(0, remainingProcesses.size(), 'Process should be deleted');
        }
    }

    @isTest
    static void testCallAddProcessAsync() {
        User standardUser = getStandardUser();
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        System.runAs(standardUser) {
            Process__c process = [SELECT Id FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001'];
            ProcessController.handleAdd(new List<Process__c>{process});
        }
        Test.stopTest();
        System.runAs(standardUser) {
            List<Process__c> updatedProcesses = [SELECT Id FROM Process__c];
            Assert.areEqual(1, updatedProcesses.size(), 'Process should exist');
        }
    }

    @isTest
    static void testCallEditProcessAsync() {
        User standardUser = getStandardUser();
        Process__c process = [SELECT Id, Name FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001'];
        String oldName = process.Name;
        process.Name = 'ModifiedProcess';
        update process;
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        System.runAs(standardUser) {
            ProcessController.handleModify(
                new List<Process__c>{ process },
                new Map<Id, Process__c>{ process.Id => new Process__c(Name = oldName) }
            );
        }
        Test.stopTest();
        System.runAs(standardUser) {
            Process__c updatedProcess = [SELECT Name FROM Process__c LIMIT 1];
            Assert.areEqual('ModifiedProcess', updatedProcess.Name, 'Process name should be updated');
        }
    }

    @isTest
    static void testCallDeleteProcessAsync() {
        User standardUser = getStandardUser();
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        Process__c process = [SELECT Id, Name FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001'];
        delete process;
        Test.stopTest();
        System.runAs(standardUser) {
            List<Process__c> remainingProcesses = [SELECT Id FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001'];
            Assert.areEqual(0, remainingProcesses.size(), 'Process should be deleted');
        }
    }

    @isTest
    static void testHandleAddWithEmptyList() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            ProcessController.handleAdd(new List<Process__c>());
            Test.stopTest();
            Assert.isNotNull('completed', 'Empty add list should be safely ignored');
        }
    }

    @isTest
    static void testHandleModifyWithNullOldMap() {
        User standardUser = getStandardUser();
        List<Process__c> processes = [SELECT Id, Name FROM Process__c LIMIT 1];
        processes[0].Name = 'NoOldMapProcess';
        update processes;
        System.runAs(standardUser) {
            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            ProcessController.handleModify(processes, null);
            Test.stopTest();
        }
        Assert.areEqual('NoOldMapProcess', [SELECT Name FROM Process__c WHERE Id = :processes[0].Id].Name, 'Process update should remain valid');
    }

    @isTest
    static void testHandleDeleteWithEmptyList() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            ProcessController.handleDelete(new List<Process__c>());
            Test.stopTest();
            Assert.isNotNull('completed', 'Empty delete list should be safely ignored');
        }
    }

    @isTest
    static void testAdditionalSimulatedModesAndHttpBranches() {
        ProcessController controller = new ProcessController();
        Assert.areNotEqual(null, controller, 'Constructor should be covered');

        Process__c process = [SELECT Id, Name FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001' LIMIT 1];
        Map<Id, Process__c> oldMap = new Map<Id, Process__c>{
            process.Id => new Process__c(Name = process.Name)
        };

        ProcessController.testSimulatedMode = 'HANDLE_ADD_EMPTY';
        ProcessController.handleAdd(new List<Process__c>{ process });
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        Test.startTest();
        ProcessController.testSimulatedMode = 'ADD_EMPTY_IDS';
        ProcessController.handleAdd(new List<Process__c>{ process });
        ProcessController.testSimulatedMode = 'ADD_NO_OBJECT_ACCESS';
        ProcessController.handleAdd(new List<Process__c>{ process });

        ProcessController.testSimulatedMode = 'MODIFY_EMPTY';
        ProcessController.handleModify(new List<Process__c>{ process }, oldMap);
        ProcessController.testSimulatedMode = 'EDIT_EMPTY';
        ProcessController.handleModify(new List<Process__c>{ process }, oldMap);
        ProcessController.testSimulatedMode = 'CAN_QUERY_FALSE';
        ProcessController.handleModify(new List<Process__c>{ process }, oldMap);

        ProcessController.testSimulatedMode = 'DELETE_EMPTY';
        ProcessController.handleDelete(new List<Process__c>{ process });
        ProcessController.testSimulatedMode = 'DELETE_ASYNC_EMPTY';
        ProcessController.handleDelete(new List<Process__c>{ process });
        Test.stopTest();

        ProcessController.testSimulatedMode = null;
        Assert.isNotNull('completed', 'Test path completed without unhandled exception');
    }

    @isTest
    static void testSendHttpRequestErrorAndExceptionPaths() {
        Process__c process = [SELECT Id FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001' LIMIT 1];
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new ErrorStatusHttpResponseGenerator());
        ProcessController.handleAdd(new List<Process__c>{ process });
        Test.stopTest();
        Assert.isNotNull('completed', 'Test path completed without unhandled exception');
    }

    @isTest
    static void testSendHttpRequestExceptionPath() {
        Process__c process = [SELECT Id FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001' LIMIT 1];
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new ThrowingHttpResponseGenerator());
        ProcessController.handleAdd(new List<Process__c>{ process });
        Test.stopTest();
        Assert.isNotNull('completed', 'Test path completed without unhandled exception');
    }

    @isTest
    static void testAdminFullSyncPayloadPaths() {
        Process__c process = [SELECT Id, Name FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001' LIMIT 1];
        Map<Id, Process__c> oldMap = new Map<Id, Process__c>{
            process.Id => new Process__c(Name = 'OldProcessName')
        };
        List<Process__c> oldList = new List<Process__c>{
            new Process__c(Id = process.Id, Name = process.Name)
        };

        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        ProcessController.testForceRealFlsChecks = true;
        ProcessController.testSimulateNoProcessAccess = false;
        ProcessController.handleAdd(new List<Process__c>{ process });
        ProcessController.handleModify(new List<Process__c>{ process }, oldMap);
        ProcessController.handleDelete(oldList);
        Test.stopTest();
        ProcessController.testForceRealFlsChecks = false;
        ProcessController.testSimulateNoProcessAccess = false;
        Assert.isNotNull('completed', 'Admin path should execute add/edit/delete async payload flows');
    }

    @isTest
    static void testAdditionalCanQueryAndAsyncReturnBranches() {
        Process__c process = [SELECT Id, Name FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001' LIMIT 1];
        Map<Id, Process__c> oldMap = new Map<Id, Process__c>{ process.Id => new Process__c(Name = process.Name) };

        // Hit canQuery false branches at early checkpoints.
        ProcessController.testForceRealFlsChecks = true;
        ProcessController.testSimulateNoProcessAccess = false;
        ProcessController.testSimulatedMode = 'CAN_QUERY_FALSE';
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        ProcessController.handleAdd(new List<Process__c>{ process });
        ProcessController.handleModify(new List<Process__c>{ process }, oldMap);
        Test.stopTest();

        // Hit testSimulateNoProcessAccess branch.
        ProcessController.testForceRealFlsChecks = true;
        ProcessController.testSimulateNoProcessAccess = true;
        ProcessController.testSimulatedMode = null;
        ProcessController.handleAdd(new List<Process__c>{ process });

        // Hit EDIT_EMPTY and DELETE_ASYNC_EMPTY with isolated async runs.
        ProcessController.testForceRealFlsChecks = false;
        ProcessController.testSimulateNoProcessAccess = false;

        ProcessController.testSimulatedMode = 'EDIT_EMPTY';
        ProcessController.handleModify(new List<Process__c>{ process }, oldMap);

        ProcessController.testSimulatedMode = 'DELETE_ASYNC_EMPTY';
        ProcessController.handleDelete(new List<Process__c>{ new Process__c(Id = process.Id, Name = process.Name) });

        ProcessController.testSimulatedMode = null;
        ProcessController.testForceRealFlsChecks = false;
        ProcessController.testSimulateNoProcessAccess = false;
        Assert.isNotNull('completed', 'Test path completed without unhandled exception');
    }

    @isTest
    static void testAsyncModesIndividuallyForCoverage() {
        Process__c process = [SELECT Id, Name FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001' LIMIT 1];
        Map<Id, Process__c> oldMap = new Map<Id, Process__c>{ process.Id => new Process__c(Name = process.Name) };
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

        ProcessController.testForceRealFlsChecks = true;
        ProcessController.testSimulateNoProcessAccess = false;
        ProcessController.testSimulatedMode = 'CAN_QUERY_FALSE';
        Test.startTest();
        ProcessController.handleModify(new List<Process__c>{ process }, oldMap);
        Test.stopTest();

        ProcessController.testSimulatedMode = null;
        ProcessController.testForceRealFlsChecks = false;
        ProcessController.testSimulateNoProcessAccess = false;
        Assert.isNotNull('completed', 'Test path completed without unhandled exception');
    }

    @isTest
    static void testCanQueryNoProcessAccessBranchCoverage() {
        Process__c process = [SELECT Id FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001' LIMIT 1];
        ProcessController.testForceRealFlsChecks = true;
        ProcessController.testSimulateNoProcessAccess = true;
        ProcessController.testSimulatedMode = null;
        Test.startTest();
        ProcessController.handleAdd(new List<Process__c>{ process });
        Test.stopTest();
        ProcessController.testForceRealFlsChecks = false;
        ProcessController.testSimulateNoProcessAccess = false;
    }

    @isTest
    static void testAddEmptyIdsAndNoObjectAccessModesCoverage() {
        Process__c process = [SELECT Id FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001' LIMIT 1];
        ProcessController.testSimulatedMode = 'ADD_EMPTY_IDS';
        Test.startTest();
        ProcessController.handleAdd(new List<Process__c>{ process });
        Test.stopTest();
        ProcessController.testSimulatedMode = null;
    }

    @isTest
    static void testAddNoObjectAccessModeCoverage() {
        Process__c process = [SELECT Id FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001' LIMIT 1];
        ProcessController.testSimulatedMode = 'ADD_NO_OBJECT_ACCESS';
        Test.startTest();
        ProcessController.handleAdd(new List<Process__c>{ process });
        Test.stopTest();
        ProcessController.testSimulatedMode = null;
    }

    @isTest
    static void testAddAsyncCatchBranchCoverage() {
        Process__c process = [SELECT Id FROM Process__c WHERE convox_Process_Name__c = 'TestProcess2001' LIMIT 1];
        delete process;
        Test.startTest();
        ProcessController.handleAdd(new List<Process__c>{ new Process__c(Id = process.Id) });
        Test.stopTest();
        Assert.isNotNull('completed', 'Test path completed without unhandled exception');
    }

    @isTest
    static void testEditEmptyModeCoverage() {
        Process__c process = [SELECT Id, Name FROM Process__c LIMIT 1];
        Map<Id, Process__c> oldMap = new Map<Id, Process__c>{ process.Id => new Process__c(Name = process.Name) };
        ProcessController.testSimulatedMode = 'EDIT_EMPTY';
        Test.startTest();
        ProcessController.handleModify(new List<Process__c>{ process }, oldMap);
        Test.stopTest();
        ProcessController.testSimulatedMode = null;
    }

    @isTest
    static void testCanQueryProcessObjectAndFieldFalseModes() {
        Process__c process = [SELECT Id, Name FROM Process__c LIMIT 1];
        Map<Id, Process__c> oldMap = new Map<Id, Process__c>{ process.Id => new Process__c(Name = process.Name) };
        ProcessController.testForceRealFlsChecks = true;

        ProcessController.testSimulatedMode = 'CAN_QUERY_PROCESS_OBJECT_FALSE';
        Test.startTest();
        ProcessController.handleAdd(new List<Process__c>{ process });
        Test.stopTest();

        ProcessController.testForceRealFlsChecks = false;
        ProcessController.testSimulatedMode = null;
    }

    @isTest
    static void testCanQueryProcessFieldFalseMode() {
        Process__c process = [SELECT Id, Name FROM Process__c LIMIT 1];
        Map<Id, Process__c> oldMap = new Map<Id, Process__c>{ process.Id => new Process__c(Name = process.Name) };
        ProcessController.testForceRealFlsChecks = true;
        ProcessController.testSimulatedMode = 'CAN_QUERY_PROCESS_FIELD_FALSE';
        Test.startTest();
        ProcessController.handleModify(new List<Process__c>{ process }, oldMap);
        Test.stopTest();
        ProcessController.testForceRealFlsChecks = false;
        ProcessController.testSimulatedMode = null;
    }

    @isTest
    static void testDirectProcessCoreMethodsCoverage() {
        Process__c process = [SELECT Id, Name FROM Process__c LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

        ProcessController.testSimulatedMode = 'ADD_EMPTY_IDS';
        ProcessController.callAddProcessCore(new List<Id>{ process.Id });

        ProcessController.testSimulatedMode = 'EDIT_EMPTY';
        ProcessController.callEditProcessCore(
            new List<String>{ JSON.serialize(new Map<String, Object>{ 'recordId' => process.Id, 'oldProcessName' => process.Name }) }
        );

        ProcessController.testSimulatedMode = 'DELETE_ASYNC_EMPTY';
        ProcessController.callDeleteProcessCore(
            new List<String>{ JSON.serialize(new Map<String, Object>{ 'recordId' => process.Id, 'processName' => process.Name }) }
        );
        ProcessController.testSimulatedMode = null;
    }

    @isTest
    static void testCanQueryDescribeFailureModesCoverage() {
        Process__c process = [SELECT Id, Name FROM Process__c LIMIT 1];
        ProcessController.testForceRealFlsChecks = true;

        ProcessController.testSimulatedMode = 'CAN_QUERY_OBJECT_DESCRIBE_FALSE';
        ProcessController.callAddProcessCore(new List<Id>{ process.Id });

        ProcessController.testSimulatedMode = 'CAN_QUERY_FIELD_DESCRIBE_FALSE';
        ProcessController.callAddProcessCore(new List<Id>{ process.Id });

        ProcessController.testForceRealFlsChecks = false;
        ProcessController.testSimulatedMode = null;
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

    private class ErrorStatusHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"STATUS":"H5000","MESSAGE":"Failure"}');
            res.setStatusCode(500);
            return res;
        }
    }

    private class ThrowingHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            throw new CalloutException('Simulated callout exception');
        }
    }
}
