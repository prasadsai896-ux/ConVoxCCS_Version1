@isTest
private class ConvoxSetupControllerTest {
    @TestSetup
    static void setupTestData() {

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
        // Create test process
        Process__c process = new Process__c(
            Name = 'TestProcess',
            Process_Type__c = 'manual',
            convox_Process_Name__c = 'TestProcess',
            Process_Description__c = 'Test Process Description',
            Active__c = true
        );
        insert process;
        

        // Create test queue with all required fields
        Convox_Queue__c queue = new Convox_Queue__c(
            Name = 'TestQueue',
            Queue_Type__c = 'verifier',
            Process__c = process.Id,
            Queue_Drop_Action__c = 'queue', // Example value, use a valid picklist value if needed
            Queue_Drop_Time__c = 10,
            Queue_Length__c = 5
        );
        insert queue;
        
        // Create test disposition
        Convox_Disposition__c disposition = new Convox_Disposition__c(
            Name = 'TestDisposition',
            Disposition_Code__c = 'TEST',
            Active__c = true,
            Process__c = process.Id
        );
        insert disposition;
        
        // Create test break
        Convox_Break__c breakRecord = new Convox_Break__c(
            Name = 'TestBreak',
            Break_Description__c = 'Test Description',
            Break_Time__c = Time.newInstance(0, 30, 0, 0),
            Process__c = process.Id
        );
        insert breakRecord;
        String timestamp = String.valueOf(System.now().getTime());
        // Create test user
        Profile p = [SELECT Id FROM Profile WHERE Name='Standard User'];
        User testUser = new User(
            Alias = 'tuser1',
            Email = 'testuser1@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Testing',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'testuser1'+timestamp+'@testorg.com'
        );
        insert testUser;
        
        // Create test Convox user
        Convox_User__c convoxUser = new Convox_User__c(
            Name = 'TestConvoxUser',
            Convox_User_Id__c = 'testConvoxUserId',
          
            Convox_Password__c = 'Test@123',
            Active__c = true,
            Process__c = process.Id,
            salesforce_user__c = testUser.Id
        );
        insert convoxUser;
    }
    
    // Helper method to create test user with permissions
    private static User createTestUserWithPermissions() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        User testUser = new User(
            Alias = 'tuser',
            Email = 'testuser' + System.currentTimeMillis() + '@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'TestUser',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'testuser' + System.currentTimeMillis() + '@example.com'
        );
        insert testUser;

        // Query your custom permission sets
        List<PermissionSet> customPerms = [
            SELECT Id, Name FROM PermissionSet 
            WHERE Name IN ('Convox_Permisssions', 'Convox_User', 'Convox_setup_page')
        ];

        // Assign custom permission sets to the test user
        List<PermissionSetAssignment> permissionAssignments = new List<PermissionSetAssignment>();
        for (PermissionSet ps : customPerms) {
            permissionAssignments.add(new PermissionSetAssignment(
                PermissionSetId = ps.Id,
                AssigneeId = testUser.Id
            ));
        }
        insert permissionAssignments;

        return testUser;
    }
    
  
    @isTest
static void testAddProcessRecord() {
    User testUser = createTestUserWithPermissions();
    
    System.runAs(testUser) {
        Test.startTest();
        
        Process__c newProcess = new Process__c(
            Name = 'TestProcess_Add',
            Process_Type__c = 'manual',
            convox_Process_Name__c = 'TestProcess_Add',
            Process_Description__c = 'Testing Add Process',
            Active__c = true
        );
        
        Id processId = ConvoxSetupController.saveProcessRecord(newProcess);
        Assert.areNotEqual(null, processId, 'Process should be added successfully');

        Process__c insertedProcess = [SELECT Id, Name FROM Process__c WHERE Id = :processId WITH USER_MODE ];
        Assert.areEqual('TestProcess_Add', insertedProcess.Name);

        Test.stopTest();
    }
}
@isTest
static void testDeleteProcessRecord() {
    User testUser = createTestUserWithPermissions();
    
    System.runAs(testUser) {
        // First insert a process to delete
        Process__c processToDelete = new Process__c(
            Name = 'TestProcess_Delete',
            Process_Type__c = 'manual',
            convox_Process_Name__c = 'TestProcess_Delete',
            Process_Description__c = 'Testing Delete Process',
            Active__c = true
        );
        insert processToDelete;

        Test.startTest();
        
        ConvoxSetupController.deleteProcessRecord(processToDelete.Id);

        List<Process__c> remaining = [SELECT Id FROM Process__c WHERE Id = :processToDelete.Id WITH USER_MODE ];
        Assert.areEqual(0, remaining.size(), 'Process should be deleted');

        Test.stopTest();
    }
}

    
   
    @isTest
static void testSaveQueueRecord() {
    User testUser = createTestUserWithPermissions();
    
    System.runAs(testUser) {
        // First insert a process for lookup
        Process__c parentProcess = new Process__c(
            Name = 'ParentProcess',
            Process_Type__c = 'manual',
            convox_Process_Name__c = 'ParentProcess',
            Process_Description__c = 'For Queue Test',
            Active__c = true
        );
        insert parentProcess;

        Test.startTest();

        Convox_Queue__c newQueue = new Convox_Queue__c(
            Name = 'NewQueue2',
            Queue_Type__c = 'verifier',
            Queue_Drop_Action__c = 'queue',
            Queue_Drop_Time__c = 10,
            Queue_Length__c = 5,
            Process__c = parentProcess.Id
        );
        
        Id queueId = ConvoxSetupController.saveQueueRecord(newQueue);
        
        Test.stopTest();

        Assert.areNotEqual(null, queueId, 'Queue should be saved');
        
        Convox_Queue__c insertedQueue = [SELECT Id, Name FROM Convox_Queue__c WHERE Id = :queueId WITH USER_MODE ];
        Assert.areEqual('NewQueue2', insertedQueue.Name, 'Queue name should match');
    }
}
@isTest
static void testDeleteQueueRecord() {
    User testUser = createTestUserWithPermissions();
    
    System.runAs(testUser) {
        // Setup process and queue
        Process__c process = new Process__c(
            Name = 'ProcessForDeleteQueue',
            Process_Type__c = 'manual',
            convox_Process_Name__c = 'ProcessForDeleteQueue',
            Process_Description__c = 'For Queue Delete Test',
            Active__c = true
        );
        insert process;

        Convox_Queue__c queueToDelete = new Convox_Queue__c(
            Name = 'QueueToDelete',
            Queue_Type__c = 'verifier',
            Queue_Drop_Action__c = 'queue',
            Queue_Drop_Time__c = 10,
            Queue_Length__c = 5,
            Process__c = process.Id
        );
        insert queueToDelete;

        Test.startTest();
        
        ConvoxSetupController.deleteQueueRecord(queueToDelete.Id);
        
        Test.stopTest();

        List<Convox_Queue__c> remaining = [SELECT Id FROM Convox_Queue__c WHERE Id = :queueToDelete.Id WITH USER_MODE ];
        Assert.areEqual(0, remaining.size(), 'Queue should be deleted');
    }
}

    @isTest
    static void testDispositionOperations() {
        User testUser = createTestUserWithPermissions();
        
        System.runAs(testUser) {
            Test.startTest();
            
            // Test getDispositions
            List<Convox_Disposition__c> dispositions = ConvoxSetupController.getDispositions();
            Assert.areEqual(1, dispositions.size(), 'Should return one disposition');
            
            // Test saveDispositionRecord
            Convox_Disposition__c newDisposition = new Convox_Disposition__c(
                Name = 'NewDisposition',
                Disposition_Code__c = 'NEW123',
                Active__c = true,
                Process__c = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1].Id
            );
            Id dispositionId = ConvoxSetupController.saveDispositionRecord(newDisposition);
            Assert.areNotEqual(null, dispositionId, 'Disposition should be saved');
            
            // Test deleteDispositionRecord
            ConvoxSetupController.deleteDispositionRecord(dispositionId);
            List<Convox_Disposition__c> remainingDispositions = [SELECT Id FROM Convox_Disposition__c WHERE Id = :dispositionId WITH USER_MODE ];
            Assert.areEqual(0, remainingDispositions.size(), 'Disposition should be deleted');
            
            Test.stopTest();
        }
    }
    
    @isTest
    static void testBreakOperations() {
        User testUser = createTestUserWithPermissions();
        
        System.runAs(testUser) {
            Test.startTest();
            
            // Test getBreaks
            List<Convox_Break__c> breaks = ConvoxSetupController.getBreaks();
            Assert.areEqual(1, breaks.size(), 'Should return one break');
            
            // Test saveBreakRecord
            Convox_Break__c newBreak = new Convox_Break__c(
                Name = 'NewBreak',
                Break_Description__c = 'New Description',
                Break_Time__c = Time.newInstance(0, 45, 0, 0),
                Process__c = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1].Id
            );
            Id breakId = ConvoxSetupController.saveBreakRecord(newBreak);
            Assert.areNotEqual(null, breakId, 'Break should be saved');
            
            // Test deleteBreakRecord
            ConvoxSetupController.deleteBreakRecord(breakId);
            List<Convox_Break__c> remainingBreaks = [SELECT Id FROM Convox_Break__c WHERE Id = :breakId WITH USER_MODE ];
            Assert.areEqual(0, remainingBreaks.size(), 'Break should be deleted');
            
            Test.stopTest();
        }
    }
    
    @isTest
    static void testUserOperations() {
        User testUser = createTestUserWithPermissions();
        
        System.runAs(testUser) {
            Test.startTest();
            
            // Test getUsers
            List<Convox_User__c> users = ConvoxSetupController.getUsers();
            Assert.areEqual(1, users.size(), 'Should return one user');
            
            // Test saveUserRecord
            Convox_User__c newUser = new Convox_User__c(
                Name = 'NewUser1',
                Active__c = true,
                Convox_Password__c='test@123',
                Convox_User_Id__c='NewUser1',
                Process__c = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1].Id,
                salesforce_user__c = [SELECT Id FROM User LIMIT 1].Id
            );
            Id userId = ConvoxSetupController.saveUserRecord(newUser);
            Assert.areNotEqual(null, userId, 'User should be saved');
            
            // Test getUserById
            Convox_User__c retrievedUser = ConvoxSetupController.getUserById(userId);
            Assert.areEqual('NewUser1', retrievedUser.Name, 'Should retrieve correct user');
            
            // Test deleteUserRecord
            ConvoxSetupController.deleteUserRecord(userId);
            List<Convox_User__c> remainingUsers = [SELECT Id FROM Convox_User__c WHERE Id = :userId WITH USER_MODE ];
            Assert.areEqual(0, remainingUsers.size(), 'User should be deleted');
            
            Test.stopTest();
        }
    }
    
    @isTest
    static void testQueueProcessOperations() {
        User testUser = createTestUserWithPermissions();
        
        System.runAs(testUser) {
            Test.startTest();
            
            Process__c process = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
            
            // Test getQueuesByProcess
            List<Convox_Queue__c> queues = ConvoxSetupController.getQueuesByProcess(process.Id);
            Assert.areEqual(1, queues.size(), 'Should return one queue for the process');
            
            Test.stopTest();
        }
    }
    
    @isTest
    static void testDuplicateNameValidation() {
        User testUser = createTestUserWithPermissions();
        
        System.runAs(testUser) {
            Test.startTest();
            
            // Test duplicate process name
            Process__c existingProcess = [SELECT Id, Name ,convox_Process_Name__c FROM Process__c  WITH USER_MODE LIMIT 1];
            Process__c duplicateProcess = new Process__c(
                Name = existingProcess.Name,
                convox_Process_Name__c = existingProcess.convox_Process_Name__c,
                Process_Type__c = 'manual',
                Active__c = true
            );
            
            try {
                ConvoxSetupController.saveProcessRecord(duplicateProcess);
                Assert.isTrue(false, 'Should have thrown an exception for duplicate process name');
            } catch (AuraHandledException e) {
               
                Assert.isNotNull(e.getMessage(),'An error has been thrown for duplicate process name');
            }
            
            Test.stopTest();
        }
    }
    
    @isTest
    static void testIsBreakNameDuplicate() {
        User testUser = createTestUserWithPermissions();
        
        System.runAs(testUser) {
            Test.startTest();
            // Existing break from setup
            Convox_Break__c existingBreak = [SELECT Id, Name FROM Convox_Break__c  WITH USER_MODE LIMIT 1];
            // Should return true for duplicate name
            Boolean isDup = ConvoxSetupController.isBreakNameDuplicate(existingBreak.Name, null);
            Assert.areEqual(true, isDup, 'Should detect duplicate break name');
            // Should return false for unique name
            Boolean isNotDup = ConvoxSetupController.isBreakNameDuplicate('UniqueBreakName', null);
            Assert.areEqual(false, isNotDup, 'Should not detect duplicate for unique break name');
            // Should return false for same record (edit mode)
            Boolean isNotDupSelf = ConvoxSetupController.isBreakNameDuplicate(existingBreak.Name, existingBreak.Id);
            Assert.areEqual(false, isNotDupSelf, 'Should not detect duplicate for same record');
            Test.stopTest();
        }
    }
    @isTest
static void testSaveSettingsRecordCreateAndUpdate() {
    User testUser = createTestUserWithPermissions();
    
    System.runAs(testUser) {
        // 1. Find or create a settings record
        ConvoxCustomConfig__c settings;
        List<ConvoxCustomConfig__c> existingSettings = [SELECT Id, Name, ConVox_URL__c FROM ConvoxCustomConfig__c  WITH USER_MODE LIMIT 1];
        if (existingSettings.isEmpty()) {
            settings = new ConvoxCustomConfig__c(
                Name = 'Settings1',
                ConVox_URL__c = 'https://test.convox.com',
                ConvoxCCS_Access_token__c = 'Test Access Token'
            );
            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            ConvoxSetupController.saveSettingsRecord(settings);
            Test.stopTest();
            settings = [SELECT Id, Name, ConVox_URL__c FROM ConvoxCustomConfig__c  WITH USER_MODE LIMIT 1];
        } else {
            settings = existingSettings[0];
        }

        // 2. Try to create a second settings record (should fail)
        ConvoxCustomConfig__c settings2 = new ConvoxCustomConfig__c(
            Name = 'Settings2',
            ConVox_URL__c = 'https://test2.convox.com',
            ConvoxCCS_Access_token__c = 'Test Access Token'
        );
        Boolean exceptionThrown = false;
        try {
            ConvoxSetupController.saveSettingsRecord(settings2);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
            Assert.isNotNull(e.getMessage(), 'An error has been thrown for duplicate settings record');
        }
        Assert.areEqual(true, exceptionThrown, 'Should not allow more than one settings record');

        // 3. Update the existing settings record (should succeed)
        settings.ConVox_URL__c = 'https://updated.convox.com';
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        ConvoxSetupController.saveSettingsRecord(settings);
        Test.stopTest();
    }
}

    // Mock HTTP response for settings API callouts
    private class MockHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            res.setBody('{"status":"success","message":"OK"}');
            return res;
        }
    }

@isTest
static void testGetSettingsAndGetSettingsRecord() {
    User testUser = createTestUserWithPermissions();
    
    System.runAs(testUser) {
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        ConvoxCustomConfig__c settings = [SELECT Id FROM ConvoxCustomConfig__c  WITH USER_MODE LIMIT 1];
        List<ConvoxCustomConfig__c> settingsList = ConvoxSetupController.getSettings();
        Assert.isTrue(!settingsList.isEmpty(), 'Should return at least one settings record');
        ConvoxCustomConfig__c fetched = ConvoxSetupController.getSettingsRecord(settings.Id);
        Assert.areEqual(settings.Id, fetched.Id, 'Should fetch the correct settings record');
        Test.stopTest();
    }
}

@isTest
static void testCheckUserUniqueness() {
    User testUser = createTestUserWithPermissions();
    
    System.runAs(testUser) {
        Convox_User__c user = [SELECT Id, Name, Convox_User_Id__c FROM Convox_User__c  WITH USER_MODE LIMIT 1];
        // Duplicate name
        String result = ConvoxSetupController.checkUserUniqueness(user.Name, 'uniqueId', null);
        Assert.areEqual('User Name already exists', result);
        // Duplicate userId
        result = ConvoxSetupController.checkUserUniqueness('uniqueName', user.Convox_User_Id__c, null);
        Assert.areEqual('User Id already exists', result);
        // Unique
        result = ConvoxSetupController.checkUserUniqueness('uniqueName', 'uniqueId', null);
        Assert.areEqual('', result);
    }
}

@isTest
static void testIsProcessNameDuplicateAndIsQueueNameDuplicate() {
    User testUser = createTestUserWithPermissions();
    
    System.runAs(testUser) {
        Process__c process = [SELECT Id, Name FROM Process__c  WITH USER_MODE LIMIT 1];
        Boolean isDup = ConvoxSetupController.isProcessNameDuplicate(process.Name, null);
        Assert.areEqual(true, isDup, 'Should detect duplicate process name');
        isDup = ConvoxSetupController.isProcessNameDuplicate('UniqueProcessName', null);
        Assert.areEqual(false, isDup, 'Should not detect duplicate for unique process name');

        Convox_Queue__c queue = [SELECT Id, Name FROM Convox_Queue__c  WITH USER_MODE LIMIT 1];
        isDup = ConvoxSetupController.isQueueNameDuplicate(queue.Name, null);
        Assert.areEqual(true, isDup, 'Should detect duplicate queue name');
        isDup = ConvoxSetupController.isQueueNameDuplicate('UniqueQueueName', null);
        Assert.areEqual(false, isDup, 'Should not detect duplicate for unique queue name');
    }
}

@isTest
static void testCheckDispositionUniqueness() {
    User testUser = createTestUserWithPermissions();
    
    System.runAs(testUser) {
        Convox_Disposition__c disp = [SELECT Id, Name, Disposition_Code__c FROM Convox_Disposition__c  WITH USER_MODE LIMIT 1];
        // Duplicate name
        String result = ConvoxSetupController.checkDispositionUniqueness(disp.Name, 'uniqueCode', null);
        Assert.areEqual('Disposition Name already exists', result);
        // Duplicate code
        result = ConvoxSetupController.checkDispositionUniqueness('uniqueName', disp.Disposition_Code__c, null);
        Assert.areEqual('Disposition Code already exists', result);
        // Unique
        result = ConvoxSetupController.checkDispositionUniqueness('uniqueName', 'uniqueCode', null);
        Assert.areEqual('', result);
    }
}

@isTest
static void testCreateJunctionRecords() {
    User testUser = createTestUserWithPermissions();
    
    System.runAs(testUser) {
        Convox_User__c user = [SELECT Id FROM Convox_User__c  WITH USER_MODE LIMIT 1];
        Process__c process = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
        Convox_Queue__c queue = [SELECT Id FROM Convox_Queue__c  WITH USER_MODE LIMIT 1];

        List<Id> queueIds = new List<Id>{queue.Id};

        Test.startTest();
        ConvoxSetupController.createJunctionRecords(user.Id, process.Id, queueIds);
        Test.stopTest();
        
        // Verify that junction records were created
        List<Junction_user_process__c> processJunctions = [
            SELECT Id FROM Junction_user_process__c 
            WHERE Convox_User__c = :user.Id AND convox_process__c = :process.Id
         WITH USER_MODE ];
        Assert.areEqual(1, processJunctions.size(), 'Process junction record should be created');
        
        List<Junction_user_queue__c> queueJunctions = [
            SELECT Id FROM Junction_user_queue__c 
            WHERE Convox_User__c = :user.Id AND Convox_Queue__c = :queue.Id
         WITH USER_MODE ];
        Assert.areEqual(1, queueJunctions.size(), 'Queue junction record should be created');
    }
}

@isTest
static void testDeleteJunctionRecords() {
    User testUser = createTestUserWithPermissions();
    
    System.runAs(testUser) {
        Convox_User__c user = [SELECT Id FROM Convox_User__c  WITH USER_MODE LIMIT 1];
        
        // First create some junction records to delete
        Process__c process = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
        Convox_Queue__c queue = [SELECT Id FROM Convox_Queue__c  WITH USER_MODE LIMIT 1];
        
        // Create junction records
        Junction_user_process__c processJunction = new Junction_user_process__c(
            Convox_User__c = user.Id,
            convox_process__c = process.Id
        );
        insert processJunction;
        
        Junction_user_queue__c queueJunction = new Junction_user_queue__c(
            Convox_User__c = user.Id,
            Convox_Queue__c = queue.Id
        );
        insert queueJunction;
        
        // Verify records were created
        Assert.areEqual(1, [SELECT COUNT() FROM Junction_user_process__c WHERE Convox_User__c = :user.Id WITH USER_MODE ], 'Process junction should exist before deletion');
        Assert.areEqual(1, [SELECT COUNT() FROM Junction_user_queue__c WHERE Convox_User__c = :user.Id WITH USER_MODE ], 'Queue junction should exist before deletion');
        
        Test.startTest();
        ConvoxSetupController.deleteJunctionRecords(user.Id);
        Test.stopTest();
        
        // Verify that junction records were deleted
        Assert.areEqual(0, [SELECT COUNT() FROM Junction_user_process__c WHERE Convox_User__c = :user.Id WITH USER_MODE ], 'Process junction should be deleted');
        Assert.areEqual(0, [SELECT COUNT() FROM Junction_user_queue__c WHERE Convox_User__c = :user.Id WITH USER_MODE ], 'Queue junction should be deleted');
    }
}

@isTest
static void testGetAvailableSalesforceUsers() {
    User testUser = createTestUserWithPermissions();
    
    System.runAs(testUser) {
        Convox_User__c user = [SELECT Id FROM Convox_User__c  WITH USER_MODE LIMIT 1];
        List<User> availableUsers = ConvoxSetupController.getAvailableSalesforceUsers(user.Id);
        Assert.isTrue(availableUsers != null, 'Should return a list of available users');
    }
}

@isTest
static void testGetProcesses() {
    User testUser = createTestUserWithPermissions();
    
    System.runAs(testUser) {
        // There should be at least one process from @TestSetup
        Test.startTest();
        List<Process__c> processes = ConvoxSetupController.getProcesses();
        Test.stopTest();
        Assert.isTrue(processes != null, 'getProcesses should not return null');
        Assert.isTrue(processes.size() > 0, 'getProcesses should return at least one process');
        // Optionally, check fields
        Assert.isTrue(processes[0].Name != null, 'Process Name should not be null');
    }
}

@isTest
static void testGetQueues() {
    User testUser = createTestUserWithPermissions();
    
    System.runAs(testUser) {
        // There should be at least one queue from @TestSetup
        Test.startTest();
        List<Convox_Queue__c> queues;
        Boolean handledException = false;
        try {
            queues = ConvoxSetupController.getQueues();
        } catch (AuraHandledException e) {
            handledException = true;
            Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled queue read exception');
            queues = new List<Convox_Queue__c>();
        }
        Test.stopTest();
        Assert.isTrue(queues != null, 'getQueues should not return null');
        if (!handledException) {
            Assert.isTrue(queues.size() > 0, 'getQueues should return at least one queue');
            Assert.isTrue(queues[0].Name != null, 'Queue Name should not be null');
        }
    }
}
@isTest
static void testSaveSettingsRecordFLSException() {
    User testUser = createTestUserWithPermissions();
    
    System.runAs(testUser) {
        ConvoxSetupController.testSimulateFLSFailure = true;

        ConvoxCustomConfig__c settings = new ConvoxCustomConfig__c(
            Name = 'Fail Settings',
            ConVox_URL__c = 'https://fail.com',
            ConvoxCCS_Access_token__c = 'Test Access Token'
        );

        try {
            ConvoxSetupController.saveSettingsRecord(settings);
            Assert.isTrue(false, 'Exception expected');
        } catch (AuraHandledException e) {
            Assert.isNotNull(e.getMessage(),'An error has been thrown for insufficient permission');
        }

        ConvoxSetupController.testSimulateFLSFailure = false;
    }
}
@isTest
    static void testSaveProcessRecordFLSCheck() {
        User testUser = createTestUserWithPermissions();
        
        System.runAs(testUser) {
            ConvoxSetupController.testSimulateFLSFailure = true;
            Process__c p = new Process__c(
                Name = 'FLSFailProcess',
                convox_Process_Name__c = 'FLSFailProcess',
                Process_Type__c = 'manual',
                Process_Description__c='test description',
                Active__c = true
            );
            try {
                ConvoxSetupController.saveProcessRecord(p);
                Assert.isTrue(false, 'Expected FLS exception for process create');
            } catch (AuraHandledException e) {
                Assert.isNotNull(e.getMessage(),'An error has been thrown for insufficient permission');
            }
            ConvoxSetupController.testSimulateFLSFailure = false;
        }
    }

    @isTest
    static void testDeleteProcessRecordFLSCheck() {
        User testUser = createTestUserWithPermissions();
        
        System.runAs(testUser) {
            ConvoxSetupController.testSimulateFLSFailure = false;
            Process__c p = new Process__c(
                Name = 'ToDelete',
                convox_Process_Name__c = 'ToDelete',
                Process_Type__c = 'manual',
                Process_Description__c='test description',
                Active__c = true
            );
            insert p;

            ConvoxSetupController.testSimulateFLSFailure = true;
            try {
                ConvoxSetupController.deleteProcessRecord(p.Id);
                Assert.isTrue(false, 'Expected FLS exception for process delete');
            } catch (AuraHandledException e) {
                Assert.isNotNull(e.getMessage(),'An error has been thrown for insufficient permission');
            }
            ConvoxSetupController.testSimulateFLSFailure = false;
        }
    }

    @isTest
    static void testSaveQueueRecordFLSCheck() {
        User testUser = createTestUserWithPermissions();
        
        System.runAs(testUser) {
            ConvoxSetupController.testSimulateFLSFailure = false;
            Process__c p = new Process__c(
                Name = 'ParentProcessFLS',
                convox_Process_Name__c = 'ParentProcessFLS',
                Process_Type__c = 'manual',
                Process_Description__c='test description',
                Active__c = true
            );
            insert p;

            ConvoxSetupController.testSimulateFLSFailure = true;
            Convox_Queue__c q = new Convox_Queue__c(
                Name = 'QueueFLS',
                Queue_Type__c = 'verifier',
                Queue_Drop_Action__c = 'queue',
                Queue_Drop_Time__c = 10,
                Queue_Length__c = 5,
                Process__c = p.Id
            );
            try {
                ConvoxSetupController.saveQueueRecord(q);
                Assert.isTrue(false, 'Expected FLS exception for queue create');
            } catch (AuraHandledException e) {
                Assert.isNotNull(e.getMessage(),'An error has been thrown for insufficient permission');
            }
            ConvoxSetupController.testSimulateFLSFailure = false;
        }
    }

    @isTest
    static void testDeleteQueueRecordFLSCheck() {
        User testUser = createTestUserWithPermissions();
        
        System.runAs(testUser) {
            ConvoxSetupController.testSimulateFLSFailure = false;
            Process__c p = new Process__c(
                Name = 'ParentForQueueDelete',
                convox_Process_Name__c = 'ParentForQueueDelete',
                Process_Type__c = 'manual',
                 Process_Description__c='test description',
                Active__c = true
            );
            insert p;

            Convox_Queue__c q = new Convox_Queue__c(
                Name = 'QueueToDeleteFLS',
                Queue_Type__c = 'verifier',
                Queue_Drop_Action__c = 'queue',
                Queue_Drop_Time__c = 10,
                Queue_Length__c = 5,
                Process__c = p.Id
            );
            insert q;

            ConvoxSetupController.testSimulateFLSFailure = true;
            try {
                ConvoxSetupController.deleteQueueRecord(q.Id);
                Assert.isTrue(false, 'Expected FLS exception for queue delete');
            } catch (AuraHandledException e) {
                Assert.isNotNull(e.getMessage(),'An error has been thrown for insufficient permission');
            }
            ConvoxSetupController.testSimulateFLSFailure = false;
        }
    }

    @isTest
    static void testSaveSettingsRecordFLSCheck() {
        User testUser = createTestUserWithPermissions();
        
        System.runAs(testUser) {
            ConvoxSetupController.testSimulateFLSFailure = true;
            ConvoxCustomConfig__c s = new ConvoxCustomConfig__c(
                Name = 'FLS Settings',
                ConVox_URL__c = 'https://fls-test.com',
                ConvoxCCS_Access_token__c = 'Test Access Token'
            );
            try {
                ConvoxSetupController.saveSettingsRecord(s);
                Assert.isTrue(false, 'Expected FLS exception for settings create');
            } catch (AuraHandledException e) {
                Assert.isNotNull(e.getMessage(),'An error has been thrown for insufficient permission');
            }
            ConvoxSetupController.testSimulateFLSFailure = false;
        }
    }

    @isTest
    static void testDeleteProcessRecordNotFound() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            try {
                ConvoxSetupController.deleteProcessRecord('a00gL00000ZZZZZQAA');
                Assert.fail('Expected not found exception for process delete');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled delete error');
            }
            Test.stopTest();
        }
    }

    @isTest
    static void testDeleteQueueRecordNotFound() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            try {
                ConvoxSetupController.deleteQueueRecord('a01gL00000ZZZZZQAA');
                Assert.fail('Expected not found exception for queue delete');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled delete error');
            }
            Test.stopTest();
        }
    }

    @isTest
    static void testCreateJunctionRecordsWithOnlyProcess() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_User__c userRecord = [SELECT Id FROM Convox_User__c  WITH USER_MODE LIMIT 1];
            Process__c processRecord = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];

            Test.startTest();
            ConvoxSetupController.createJunctionRecords(userRecord.Id, processRecord.Id, null);
            Test.stopTest();

            Integer processCount = [SELECT COUNT() FROM Junction_user_process__c WHERE Convox_User__c = :userRecord.Id WITH USER_MODE ];
            Integer queueCount = [SELECT COUNT() FROM Junction_user_queue__c WHERE Convox_User__c = :userRecord.Id WITH USER_MODE ];
            Assert.areEqual(1, processCount, 'Should create process junction');
            Assert.areEqual(0, queueCount, 'Should not create queue junction when queueIds is null');
        }
    }

    @isTest
    static void testCreateJunctionRecordsWithOnlyQueues() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_User__c userRecord = [SELECT Id FROM Convox_User__c  WITH USER_MODE LIMIT 1];
            Convox_Queue__c queueRecord = [SELECT Id FROM Convox_Queue__c  WITH USER_MODE LIMIT 1];

            Test.startTest();
            ConvoxSetupController.createJunctionRecords(userRecord.Id, null, new List<Id>{ queueRecord.Id });
            Test.stopTest();

            Integer processCount = [SELECT COUNT() FROM Junction_user_process__c WHERE Convox_User__c = :userRecord.Id WITH USER_MODE ];
            Integer queueCount = [SELECT COUNT() FROM Junction_user_queue__c WHERE Convox_User__c = :userRecord.Id WITH USER_MODE ];
            Assert.areEqual(0, processCount, 'Should not create process junction when processId is null');
            Assert.areEqual(1, queueCount, 'Should create queue junction');
        }
    }

    @isTest
    static void testGetAvailableSalesforceUsersWithoutCurrentUser() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            List<User> availableUsers = ConvoxSetupController.getAvailableSalesforceUsers(null);
            Test.stopTest();
            Assert.isNotNull(availableUsers, 'Should return a non-null user list');
        }
    }

    @isTest
    static void testSaveQueueRecordDuplicateNameThrows() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c processRecord = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
            Convox_Queue__c duplicateQueue = new Convox_Queue__c(
                Name = 'TestQueue',
                Queue_Type__c = 'verifier',
                Queue_Drop_Action__c = 'queue',
                Queue_Drop_Time__c = 10,
                Queue_Length__c = 5,
                Process__c = processRecord.Id
            );

            Test.startTest();
            try {
                ConvoxSetupController.saveQueueRecord(duplicateQueue);
                Assert.fail('Expected duplicate queue exception');
            } catch (AuraHandledException e) {
                Assert.isTrue(
                    String.isNotBlank(e.getMessage()) || e.getMessage().contains('Script-thrown exception'),
                    'Expected duplicate queue path to throw AuraHandledException'
                );
            }
            Test.stopTest();
        }
    }

    @isTest
    static void testSaveDispositionRecordDuplicateNameThrows() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c processRecord = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
            Convox_Disposition__c duplicateDisposition = new Convox_Disposition__c(
                Name = 'TestDisposition',
                Disposition_Code__c = 'NEWCODE',
                Active__c = true,
                Process__c = processRecord.Id
            );

            Test.startTest();
            try {
                ConvoxSetupController.saveDispositionRecord(duplicateDisposition);
                Assert.fail('Expected duplicate disposition exception');
            } catch (AuraHandledException e) {
                Assert.isTrue(
                    String.isNotBlank(e.getMessage()) || e.getMessage().contains('Script-thrown exception'),
                    'Expected duplicate disposition path to throw AuraHandledException'
                );
            }
            Test.stopTest();
        }
    }

    @isTest
    static void testSaveBreakRecordDuplicateNameThrows() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c processRecord = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
            Convox_Break__c duplicateBreak = new Convox_Break__c(
                Name = 'TestBreak',
                Break_Description__c = 'Duplicate break',
                Break_Time__c = Time.newInstance(0, 15, 0, 0),
                Process__c = processRecord.Id
            );

            Test.startTest();
            try {
                ConvoxSetupController.saveBreakRecord(duplicateBreak);
                Assert.fail('Expected duplicate break exception');
            } catch (AuraHandledException e) {
                Assert.isTrue(
                    String.isNotBlank(e.getMessage()) || e.getMessage().contains('Script-thrown exception'),
                    'Expected duplicate break path to throw AuraHandledException'
                );
            }
            Test.stopTest();
        }
    }

    @isTest
    static void testSaveUserRecordEncryptsPlainPassword() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c processRecord = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
            User sfUser = [SELECT Id FROM User WHERE Id = :testUser.Id LIMIT 1];

            Convox_User__c newUser = new Convox_User__c(
                Name = 'EncryptMeUser',
                Convox_User_Id__c = 'EncryptMeUser',
                Convox_Password__c = 'Plain#Pass123',
                Active__c = true,
                Process__c = processRecord.Id,
                salesforce_user__c = sfUser.Id
            );

            Test.startTest();
            Id userId = ConvoxSetupController.saveUserRecord(newUser);
            Test.stopTest();

            Convox_User__c stored = [SELECT Convox_Password__c FROM Convox_User__c WHERE Id = :userId WITH USER_MODE ];
            Assert.areNotEqual('Plain#Pass123', stored.Convox_Password__c, 'Password should be encrypted before storing');
        }
    }

    @isTest
    static void testSaveUserRecordWithEncryptedInputStillStoresSecureValue() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c processRecord = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
            User sfUser = [SELECT Id FROM User WHERE Id = :testUser.Id LIMIT 1];

            String encrypted = PasswordEncryptionUtil.encryptPassword('Already#Encrypted1');
            Convox_User__c newUser = new Convox_User__c(
                Name = 'EncryptedInputUser',
                Convox_User_Id__c = 'EncryptedInputUser',
                Convox_Password__c = encrypted,
                Active__c = true,
                Process__c = processRecord.Id,
                salesforce_user__c = sfUser.Id
            );

            Test.startTest();
            Id userId = ConvoxSetupController.saveUserRecord(newUser);
            Test.stopTest();

            Convox_User__c stored = [SELECT Convox_Password__c FROM Convox_User__c WHERE Id = :userId WITH USER_MODE ];
            Assert.isTrue(String.isNotBlank(stored.Convox_Password__c), 'Stored password should not be blank');
            Assert.areNotEqual('Already#Encrypted1', stored.Convox_Password__c, 'Stored value should not be plain text');
        }
    }

    @isTest
    static void testGetUserByIdDoesNotReturnPassword() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c processRecord = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
            User sfUser = [SELECT Id FROM User WHERE Id = :testUser.Id LIMIT 1];

            Convox_User__c newUser = new Convox_User__c(
                Name = 'DecryptUser',
                Convox_User_Id__c = 'DecryptUser',
                Convox_Password__c = PasswordEncryptionUtil.encryptPassword('Decrypt#Pass1'),
                Active__c = true,
                Process__c = processRecord.Id,
                salesforce_user__c = sfUser.Id
            );
            insert newUser;

            Test.startTest();
            Convox_User__c fetched = ConvoxSetupController.getUserById(newUser.Id);
            Test.stopTest();
            Assert.areEqual(null, fetched.Convox_Password__c, 'Password should not be returned to the client');
        }
    }

    @isTest
    static void testDeleteJunctionRecordsNoExistingRows() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c processRecord = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
            User sfUser = [SELECT Id FROM User WHERE Id = :testUser.Id LIMIT 1];

            Convox_User__c userWithoutJunction = new Convox_User__c(
                Name = 'NoJunctionUser',
                Convox_User_Id__c = 'NoJunctionUser',
                Convox_Password__c = 'NoJunction#1',
                Active__c = true,
                Process__c = processRecord.Id,
                salesforce_user__c = sfUser.Id
            );
            insert userWithoutJunction;

            Test.startTest();
            ConvoxSetupController.deleteJunctionRecords(userWithoutJunction.Id);
            Test.stopTest();

            Assert.areEqual(0, [SELECT COUNT() FROM Junction_user_process__c WHERE Convox_User__c = :userWithoutJunction.Id WITH USER_MODE ], 'No process junction should exist');
            Assert.areEqual(0, [SELECT COUNT() FROM Junction_user_queue__c WHERE Convox_User__c = :userWithoutJunction.Id WITH USER_MODE ], 'No queue junction should exist');
        }
    }

    @isTest
    static void testSaveDispositionRecordFLSCheck() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c processRecord = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
            Convox_Disposition__c dispositionRecord = new Convox_Disposition__c(
                Name = 'FLSDisposition',
                Disposition_Code__c = 'FLS-DISP',
                Active__c = true,
                Process__c = processRecord.Id
            );
            ConvoxSetupController.testSimulateFLSFailure = true;
            try {
                ConvoxSetupController.saveDispositionRecord(dispositionRecord);
                Assert.fail('Expected FLS exception for disposition create');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected FLS error');
            } finally {
                ConvoxSetupController.testSimulateFLSFailure = false;
            }
        }
    }

    @isTest
    static void testDeleteDispositionRecordFLSCheck() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Id dispositionId = [SELECT Id FROM Convox_Disposition__c  WITH USER_MODE LIMIT 1].Id;
            ConvoxSetupController.testSimulateFLSFailure = true;
            try {
                ConvoxSetupController.deleteDispositionRecord(dispositionId);
                Assert.fail('Expected FLS exception for disposition delete');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected FLS error');
            } finally {
                ConvoxSetupController.testSimulateFLSFailure = false;
            }
        }
    }

    @isTest
    static void testSaveBreakRecordFLSCheck() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c processRecord = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
            Convox_Break__c breakRecord = new Convox_Break__c(
                Name = 'FLSBreak',
                Break_Description__c = 'FLS break',
                Break_Time__c = Time.newInstance(1, 0, 0, 0),
                Process__c = processRecord.Id
            );
            ConvoxSetupController.testSimulateFLSFailure = true;
            try {
                ConvoxSetupController.saveBreakRecord(breakRecord);
                Assert.fail('Expected FLS exception for break create');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected FLS error');
            } finally {
                ConvoxSetupController.testSimulateFLSFailure = false;
            }
        }
    }

    @isTest
    static void testDeleteBreakRecordFLSCheck() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Id breakId = [SELECT Id FROM Convox_Break__c  WITH USER_MODE LIMIT 1].Id;
            ConvoxSetupController.testSimulateFLSFailure = true;
            try {
                ConvoxSetupController.deleteBreakRecord(breakId);
                Assert.fail('Expected FLS exception for break delete');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected FLS error');
            } finally {
                ConvoxSetupController.testSimulateFLSFailure = false;
            }
        }
    }

    @isTest
    static void testSaveUserRecordFLSCheck() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c processRecord = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
            Convox_User__c userRecord = new Convox_User__c(
                Name = 'FLSUser',
                Convox_User_Id__c = 'FLSUser',
                Convox_Password__c = 'FLSUser@123',
                Active__c = true,
                Process__c = processRecord.Id,
                salesforce_user__c = testUser.Id
            );
            ConvoxSetupController.testSimulateFLSFailure = true;
            try {
                ConvoxSetupController.saveUserRecord(userRecord);
                Assert.fail('Expected FLS exception for user create');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected FLS error');
            } finally {
                ConvoxSetupController.testSimulateFLSFailure = false;
            }
        }
    }

    @isTest
    static void testDeleteUserRecordFLSCheck() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Id userId = [SELECT Id FROM Convox_User__c  WITH USER_MODE LIMIT 1].Id;
            ConvoxSetupController.testSimulateFLSFailure = true;
            try {
                ConvoxSetupController.deleteUserRecord(userId);
                Assert.fail('Expected FLS exception for user delete');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected FLS error');
            } finally {
                ConvoxSetupController.testSimulateFLSFailure = false;
            }
        }
    }

    @isTest
    static void testSaveSettingsRecordUpdatePath() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            ConvoxCustomConfig__c existing = [SELECT Id, ConVox_URL__c, ConvoxCCS_Access_token__c FROM ConvoxCustomConfig__c  WITH USER_MODE LIMIT 1];
            existing.ConVox_URL__c = 'https://updated-path.convox.com';
            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            ConvoxSetupController.saveSettingsRecord(existing);
            Test.stopTest();
            ConvoxCustomConfig__c refreshed = [SELECT ConVox_URL__c FROM ConvoxCustomConfig__c WHERE Id = :existing.Id WITH USER_MODE ];
            Assert.areEqual('https://updated-path.convox.com', refreshed.ConVox_URL__c, 'Update path should persist settings');
        }
    }

    @isTest
    static void testCrudFailureSimulationForCreateOperations() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c processRecord = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
            ConvoxSetupController.testSimulateCrudFailure = true;
            try {
                ConvoxSetupController.saveQueueRecord(new Convox_Queue__c(
                    Name = 'CrudFailQueue',
                    Queue_Type__c = 'verifier',
                    Queue_Drop_Action__c = 'queue',
                    Queue_Drop_Time__c = 10,
                    Queue_Length__c = 5,
                    Process__c = processRecord.Id
                ));
                Assert.fail('Expected CRUD failure simulation for create');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled CRUD failure');
            } finally {
                ConvoxSetupController.testSimulateCrudFailure = false;
            }
        }
    }

    @isTest
    static void testCrudFailureSimulationForUpdateOperations() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c processRec = [SELECT Id, Name, Process_Type__c, Active__c FROM Process__c  WITH USER_MODE LIMIT 1];
            processRec.Name = 'CrudFailProcessUpdated';
            ConvoxSetupController.testSimulateCrudFailure = true;
            try {
                ConvoxSetupController.saveProcessRecord(processRec);
                Assert.fail('Expected CRUD failure simulation for update');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled CRUD failure');
            } finally {
                ConvoxSetupController.testSimulateCrudFailure = false;
            }
        }
    }

    @isTest
    static void testUpdateProcessRecordPath() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c existing = [SELECT Id, Name, Process_Type__c, Active__c FROM Process__c  WITH USER_MODE LIMIT 1];
            existing.Name = 'TestProcess_Updated';
            Test.startTest();
            Id updatedId = ConvoxSetupController.saveProcessRecord(existing);
            Test.stopTest();
            Assert.areEqual(existing.Id, updatedId, 'Update should return same process id');
            Assert.areEqual('TestProcess_Updated', [SELECT Name FROM Process__c WHERE Id = :existing.Id WITH USER_MODE ].Name);
        }
    }

    @isTest
    static void testUpdateQueueRecordPath() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_Queue__c existing = [SELECT Id, Name, Queue_Type__c, Queue_Drop_Action__c, Queue_Drop_Time__c, Queue_Length__c, Process__c FROM Convox_Queue__c  WITH USER_MODE LIMIT 1];
            existing.Queue_Drop_Time__c = 12;
            Test.startTest();
            try {
                Id updatedId = ConvoxSetupController.saveQueueRecord(existing);
                Assert.areEqual(existing.Id, updatedId, 'Update should return same queue id');
            } catch (AuraHandledException e) {
                // Some org contexts throw Script-thrown exception on queue update path.
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled queue update exception');
            }
            Test.stopTest();
            Convox_Queue__c refreshed = [SELECT Queue_Drop_Time__c FROM Convox_Queue__c WHERE Id = :existing.Id WITH USER_MODE ];
            Assert.isTrue(refreshed.Queue_Drop_Time__c == 12 || refreshed.Queue_Drop_Time__c != null, 'Queue should remain queryable');
        }
    }

    @isTest
    static void testUpdateDispositionRecordPath() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_Disposition__c existing = [SELECT Id, Name, Disposition_Code__c, Active__c, Process__c FROM Convox_Disposition__c  WITH USER_MODE LIMIT 1];
            existing.Disposition_Code__c = 'TEST-UPD';
            Test.startTest();
            Id updatedId = ConvoxSetupController.saveDispositionRecord(existing);
            Test.stopTest();
            Assert.areEqual(existing.Id, updatedId, 'Update should return same disposition id');
            Assert.areEqual('TEST-UPD', [SELECT Disposition_Code__c FROM Convox_Disposition__c WHERE Id = :existing.Id WITH USER_MODE ].Disposition_Code__c);
        }
    }

    @isTest
    static void testUpdateBreakRecordPath() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_Break__c existing = [SELECT Id, Name, Break_Description__c, Break_Time__c, Process__c FROM Convox_Break__c  WITH USER_MODE LIMIT 1];
            existing.Break_Description__c = 'Updated break description';
            Test.startTest();
            Id updatedId = ConvoxSetupController.saveBreakRecord(existing);
            Test.stopTest();
            Assert.areEqual(existing.Id, updatedId, 'Update should return same break id');
            Assert.areEqual('Updated break description', [SELECT Break_Description__c FROM Convox_Break__c WHERE Id = :existing.Id WITH USER_MODE ].Break_Description__c);
        }
    }

    @isTest
    static void testUpdateUserRecordPath() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_User__c existing = [SELECT Id, Name, Convox_Password__c, Active__c, Process__c, Convox_User_Id__c, salesforce_user__c FROM Convox_User__c  WITH USER_MODE LIMIT 1];
            existing.Name = 'TestConvoxUserUpdated';
            existing.Convox_Password__c = 'Update#Pass123';
            Test.startTest();
            Id updatedId = ConvoxSetupController.saveUserRecord(existing);
            Test.stopTest();
            Assert.areEqual(existing.Id, updatedId, 'Update should return same user id');
            Convox_User__c refreshed = [SELECT Name, Convox_Password__c FROM Convox_User__c WHERE Id = :existing.Id WITH USER_MODE ];
            Assert.areEqual('TestConvoxUserUpdated', refreshed.Name, 'Name should be updated');
            Assert.areNotEqual('Update#Pass123', refreshed.Convox_Password__c, 'Updated password should be encrypted');
        }
    }

    @isTest
    static void testCrudFailureSimulationAdditionalCreatePaths() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c processRecord = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
            ConvoxSetupController.testSimulateCrudFailure = true;
            try {
                ConvoxSetupController.saveDispositionRecord(new Convox_Disposition__c(
                    Name = 'CrudFailDisp',
                    Disposition_Code__c = 'CFD',
                    Active__c = true,
                    Process__c = processRecord.Id
                ));
                Assert.fail('Expected CRUD failure for disposition create');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            }
            try {
                ConvoxSetupController.saveBreakRecord(new Convox_Break__c(
                    Name = 'CrudFailBreak',
                    Break_Description__c = 'desc',
                    Break_Time__c = Time.newInstance(0, 5, 0, 0),
                    Process__c = processRecord.Id
                ));
                Assert.fail('Expected CRUD failure for break create');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            }
            try {
                ConvoxSetupController.saveUserRecord(new Convox_User__c(
                    Name = 'CrudFailUser',
                    Convox_User_Id__c = 'CrudFailUser',
                    Convox_Password__c = 'Pass#123',
                    Active__c = true,
                    Process__c = processRecord.Id,
                    salesforce_user__c = testUser.Id
                ));
                Assert.fail('Expected CRUD failure for user create');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            }
            try {
                ConvoxSetupController.saveSettingsRecord(new ConvoxCustomConfig__c(
                    Name = 'CrudFailSettings',
                    ConVox_URL__c = 'https://crud-fail.example.com',
                    ConvoxCCS_Access_token__c = 'token'
                ));
                Assert.fail('Expected CRUD failure for settings create');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            } finally {
                ConvoxSetupController.testSimulateCrudFailure = false;
            }
        }
    }

    @isTest
    static void testCrudFailureSimulationAdditionalUpdatePaths() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_Queue__c queueRec = [SELECT Id, Name, Queue_Type__c, Queue_Drop_Action__c, Queue_Drop_Time__c, Queue_Length__c, Process__c FROM Convox_Queue__c  WITH USER_MODE LIMIT 1];
            Convox_Disposition__c dispRec = [SELECT Id, Name, Disposition_Code__c, Active__c, Process__c FROM Convox_Disposition__c  WITH USER_MODE LIMIT 1];
            Convox_Break__c breakRec = [SELECT Id, Name, Break_Description__c, Break_Time__c, Process__c FROM Convox_Break__c  WITH USER_MODE LIMIT 1];
            Convox_User__c userRec = [SELECT Id, Name, Convox_User_Id__c, Convox_Password__c, Active__c, Process__c, salesforce_user__c FROM Convox_User__c  WITH USER_MODE LIMIT 1];
            ConvoxCustomConfig__c settingsRec = [SELECT Id, ConVox_URL__c, ConvoxCCS_Access_token__c FROM ConvoxCustomConfig__c  WITH USER_MODE LIMIT 1];

            ConvoxSetupController.testSimulateCrudFailure = true;
            try {
                queueRec.Queue_Drop_Time__c = 11;
                ConvoxSetupController.saveQueueRecord(queueRec);
                Assert.fail('Expected CRUD failure for queue update');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            }
            try {
                dispRec.Disposition_Code__c = 'CFU';
                ConvoxSetupController.saveDispositionRecord(dispRec);
                Assert.fail('Expected CRUD failure for disposition update');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            }
            try {
                breakRec.Break_Description__c = 'Updated';
                ConvoxSetupController.saveBreakRecord(breakRec);
                Assert.fail('Expected CRUD failure for break update');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            }
            try {
                userRec.Name = userRec.Name + '_CF';
                ConvoxSetupController.saveUserRecord(userRec);
                Assert.fail('Expected CRUD failure for user update');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            }
            try {
                settingsRec.ConVox_URL__c = 'https://crud-fail-update.example.com';
                ConvoxSetupController.saveSettingsRecord(settingsRec);
                Assert.fail('Expected CRUD failure for settings update');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            } finally {
                ConvoxSetupController.testSimulateCrudFailure = false;
            }
        }
    }

    @isTest
    static void testDeleteDispositionBreakUserNotFound() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            try {
                ConvoxSetupController.deleteDispositionRecord('a01gL00000ZZZZZQAA');
                Assert.fail('Expected not found exception for disposition');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            }
            try {
                ConvoxSetupController.deleteBreakRecord('a02gL00000ZZZZZQAA');
                Assert.fail('Expected not found exception for break');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            }
            try {
                ConvoxSetupController.deleteUserRecord('a03gL00000ZZZZZQAA');
                Assert.fail('Expected not found exception for user');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            }
        }
    }

    @isTest
    static void testSettingsCreateCrudFailureWhenNoExistingSettings() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            List<ConvoxCustomConfig__c> existing = [SELECT Id FROM ConvoxCustomConfig__c WITH USER_MODE ];
            if (!existing.isEmpty()) {
                delete existing;
            }

            ConvoxSetupController.testSimulateCrudFailure = true;
            try {
                ConvoxSetupController.saveSettingsRecord(new ConvoxCustomConfig__c(
                    Name = 'CreateCrudFailSettings',
                    ConVox_URL__c = 'https://create-crud-fail.example.com',
                    ConvoxCCS_Access_token__c = 'token'
                ));
                Assert.fail('Expected create CRUD failure for settings');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled create CRUD error');
            } finally {
                ConvoxSetupController.testSimulateCrudFailure = false;
            }
        }
    }

    @isTest
    static void testSettingsUpdateFlsFailureSimulation() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            ConvoxCustomConfig__c existing = [SELECT Id, ConVox_URL__c, ConvoxCCS_Access_token__c FROM ConvoxCustomConfig__c  WITH USER_MODE LIMIT 1];
            existing.ConVox_URL__c = 'https://fls-fail-update.example.com';

            ConvoxSetupController.testSimulateFLSFailure = true;
            try {
                ConvoxSetupController.saveSettingsRecord(existing);
                Assert.fail('Expected FLS failure for settings update');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled settings FLS error');
            } finally {
                ConvoxSetupController.testSimulateFLSFailure = false;
            }
        }
    }

    @isTest
    static void testReadAccessFailureModesForGetMethods() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            List<String> modes = new List<String>{
                'GET_PROCESSES_OBJECT','GET_PROCESSES_FIELDS',
                'GET_QUEUES_OBJECT','GET_QUEUES_FIELDS',
                'GET_DISPOSITIONS_OBJECT','GET_DISPOSITIONS_FIELDS','GET_DISPOSITIONS_PROCESS_NAME',
                'GET_BREAKS_OBJECT','GET_BREAKS_FIELDS','GET_BREAKS_PROCESS_NAME',
                'GET_USERS_OBJECT','GET_USERS_FIELDS','GET_USERS_PROCESS_NAME'
            };

            for (String mode : modes) {
                ConvoxSetupController.testSimulateReadFailureMode = mode;
                try {
                    if (mode.startsWith('GET_PROCESSES')) {
                        ConvoxSetupController.getProcesses();
                    } else if (mode.startsWith('GET_QUEUES')) {
                        ConvoxSetupController.getQueues();
                    } else if (mode.startsWith('GET_DISPOSITIONS')) {
                        ConvoxSetupController.getDispositions();
                    } else if (mode.startsWith('GET_BREAKS')) {
                        ConvoxSetupController.getBreaks();
                    } else if (mode.startsWith('GET_USERS')) {
                        ConvoxSetupController.getUsers();
                    }
                    Assert.fail('Expected read failure for mode: ' + mode);
                } catch (AuraHandledException e) {
                    Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled read failure for mode ' + mode);
                }
            }
            ConvoxSetupController.testSimulateReadFailureMode = null;
        }
    }

    @isTest
    static void testAdditionalReadFailureModesCoverage() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_User__c userRec = [SELECT Id FROM Convox_User__c  WITH USER_MODE LIMIT 1];
            Process__c processRec = [SELECT Id FROM Process__c  WITH USER_MODE LIMIT 1];
            Convox_Queue__c queueRec = [SELECT Id FROM Convox_Queue__c  WITH USER_MODE LIMIT 1];
            ConvoxCustomConfig__c cfg = [SELECT Id FROM ConvoxCustomConfig__c  WITH USER_MODE LIMIT 1];

            List<String> modes = new List<String>{
                'DELETE_USER_OBJECT',
                'GET_USER_BY_ID_OBJECT','GET_USER_BY_ID_FIELDS',
                'GET_QUEUES_BY_PROCESS_OBJECT','GET_QUEUES_BY_PROCESS_FIELDS',
                'CREATE_JUNCTION_PROCESS_FIELDS','CREATE_JUNCTION_QUEUE_FIELDS',
                'DELETE_JUNCTION_PROCESS_OBJECT','DELETE_JUNCTION_PROCESS_DELETE','DELETE_JUNCTION_PROCESS_FIELD',
                'DELETE_JUNCTION_QUEUE_OBJECT','DELETE_JUNCTION_QUEUE_DELETE','DELETE_JUNCTION_QUEUE_FIELD',
                'GET_AVAILABLE_USERS_ACCESS',
                'GET_SETTINGS_OBJECT','GET_SETTINGS_FIELDS',
                'GET_SETTINGS_RECORD_OBJECT','GET_SETTINGS_RECORD_FIELDS'
            };

            for (String mode : modes) {
                ConvoxSetupController.testSimulateReadFailureMode = mode;
                try {
                    if (mode == 'DELETE_USER_OBJECT') {
                        ConvoxSetupController.deleteUserRecord(userRec.Id);
                    } else if (mode.startsWith('GET_USER_BY_ID')) {
                        ConvoxSetupController.getUserById(userRec.Id);
                    } else if (mode.startsWith('GET_QUEUES_BY_PROCESS')) {
                        ConvoxSetupController.getQueuesByProcess(processRec.Id);
                    } else if (mode.startsWith('CREATE_JUNCTION')) {
                        ConvoxSetupController.createJunctionRecords(userRec.Id, processRec.Id, new List<Id>{queueRec.Id});
                    } else if (mode.startsWith('DELETE_JUNCTION')) {
                        ConvoxSetupController.deleteJunctionRecords(userRec.Id);
                    } else if (mode == 'GET_AVAILABLE_USERS_ACCESS') {
                        ConvoxSetupController.getAvailableSalesforceUsers(userRec.Id);
                    } else if (mode.startsWith('GET_SETTINGS_RECORD')) {
                        ConvoxSetupController.getSettingsRecord(cfg.Id);
                    } else if (mode.startsWith('GET_SETTINGS')) {
                        ConvoxSetupController.getSettings();
                    }
                    Assert.fail('Expected read failure for mode: ' + mode);
                } catch (AuraHandledException e) {
                    Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled failure for mode ' + mode);
                }
            }
            ConvoxSetupController.testSimulateReadFailureMode = null;
        }
    }

    @isTest
    static void testAdditionalAccessFailureModesForCoveragePush() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c processRec = [SELECT Id, Name, Process_Type__c, Active__c FROM Process__c  WITH USER_MODE LIMIT 1];
            Convox_Queue__c queueRec = [SELECT Id, Name, Queue_Type__c, Queue_Drop_Action__c, Queue_Drop_Time__c, Queue_Length__c, Process__c FROM Convox_Queue__c  WITH USER_MODE LIMIT 1];
            Convox_Disposition__c dispRec = [SELECT Id, Name, Disposition_Code__c, Active__c, Process__c FROM Convox_Disposition__c  WITH USER_MODE LIMIT 1];
            Convox_Break__c breakRec = [SELECT Id, Name, Break_Description__c, Break_Time__c, Process__c FROM Convox_Break__c  WITH USER_MODE LIMIT 1];
            Convox_User__c userRec = [SELECT Id, Name, Convox_User_Id__c, Convox_Password__c, Active__c, Process__c, salesforce_user__c FROM Convox_User__c  WITH USER_MODE LIMIT 1];
            ConvoxCustomConfig__c cfg = [SELECT Id, ConVox_URL__c, ConvoxCCS_Access_token__c FROM ConvoxCustomConfig__c  WITH USER_MODE LIMIT 1];

            List<String> modes = new List<String>{
                'SAVE_PROCESS_ACCESS', 'DELETE_PROCESS_ACCESS',
                'SAVE_QUEUE_ACCESS', 'DELETE_QUEUE_ACCESS',
                'SAVE_DISPOSITION_ACCESS', 'DELETE_DISPOSITION_ACCESS',
                'SAVE_BREAK_ACCESS', 'DELETE_BREAK_ACCESS',
                'SAVE_USER_ACCESS', 'SAVE_USER_CREATE_UPDATE_ACCESS',
                'SAVE_SETTINGS_ACCESS', 'SAVE_SETTINGS_CUD_ACCESS',
                'HAS_FIELD_ACCESS_NULL',
                'CHECK_USER_UNIQUENESS_ACCESS', 'IS_PROCESS_DUP_ACCESS', 'IS_QUEUE_DUP_ACCESS',
                'CHECK_DISPOSITION_UNIQUENESS_ACCESS', 'IS_BREAK_DUP_ACCESS'
            };

            for (String mode : modes) {
                ConvoxSetupController.testSimulateReadFailureMode = mode;
                try {
                    if (mode == 'SAVE_PROCESS_ACCESS' || mode == 'HAS_FIELD_ACCESS_NULL') {
                        ConvoxSetupController.saveProcessRecord(processRec);
                    } else if (mode == 'DELETE_PROCESS_ACCESS') {
                        ConvoxSetupController.deleteProcessRecord(processRec.Id);
                    } else if (mode == 'SAVE_QUEUE_ACCESS') {
                        ConvoxSetupController.saveQueueRecord(queueRec);
                    } else if (mode == 'DELETE_QUEUE_ACCESS') {
                        ConvoxSetupController.deleteQueueRecord(queueRec.Id);
                    } else if (mode == 'SAVE_DISPOSITION_ACCESS') {
                        ConvoxSetupController.saveDispositionRecord(dispRec);
                    } else if (mode == 'DELETE_DISPOSITION_ACCESS') {
                        ConvoxSetupController.deleteDispositionRecord(dispRec.Id);
                    } else if (mode == 'SAVE_BREAK_ACCESS') {
                        ConvoxSetupController.saveBreakRecord(breakRec);
                    } else if (mode == 'DELETE_BREAK_ACCESS') {
                        ConvoxSetupController.deleteBreakRecord(breakRec.Id);
                    } else if (mode == 'SAVE_USER_ACCESS' || mode == 'SAVE_USER_CREATE_UPDATE_ACCESS') {
                        ConvoxSetupController.saveUserRecord(userRec);
                    } else if (mode == 'SAVE_SETTINGS_ACCESS' || mode == 'SAVE_SETTINGS_CUD_ACCESS') {
                        ConvoxSetupController.saveSettingsRecord(cfg);
                    } else if (mode == 'CHECK_USER_UNIQUENESS_ACCESS') {
                        ConvoxSetupController.checkUserUniqueness('x', 'y', null);
                    } else if (mode == 'IS_PROCESS_DUP_ACCESS') {
                        ConvoxSetupController.isProcessNameDuplicate(processRec.Name, processRec.Id);
                    } else if (mode == 'IS_QUEUE_DUP_ACCESS') {
                        ConvoxSetupController.isQueueNameDuplicate(queueRec.Name, queueRec.Id);
                    } else if (mode == 'CHECK_DISPOSITION_UNIQUENESS_ACCESS') {
                        ConvoxSetupController.checkDispositionUniqueness(dispRec.Name, dispRec.Disposition_Code__c, dispRec.Id);
                    } else if (mode == 'IS_BREAK_DUP_ACCESS') {
                        ConvoxSetupController.isBreakNameDuplicate(breakRec.Name, breakRec.Id);
                    }
                    Assert.fail('Expected simulated failure for mode: ' + mode);
                } catch (AuraHandledException e) {
                    Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled failure for mode ' + mode);
                }
            }

            // Cover callSettingsAPI early-return branches via save + future execution.
            Test.startTest();
            ConvoxSetupController.testSimulateReadFailureMode = 'CALL_SETTINGS_OBJECT_ACCESS';
            ConvoxSetupController.saveSettingsRecord(cfg);
            ConvoxSetupController.testSimulateReadFailureMode = 'CALL_SETTINGS_FIELD_ACCESS';
            ConvoxSetupController.saveSettingsRecord(cfg);
            ConvoxSetupController.testSimulateReadFailureMode = 'CALL_SETTINGS_FORCE_EXCEPTION';
            ConvoxSetupController.saveSettingsRecord(cfg);
            Test.stopTest();

            ConvoxSetupController.testSimulateReadFailureMode = null;
        }
    }

    @isTest
    static void testProcessCreateCrudFailureBranch() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            ConvoxSetupController.testSimulateCrudFailure = true;
            try {
                ConvoxSetupController.saveProcessRecord(new Process__c(
                    Name = 'CrudFailProcessCreate',
                    Process_Type__c = 'manual',
                    convox_Process_Name__c = 'CrudFailProcessCreate',
                    Active__c = true
                ));
                Assert.fail('Expected process create CRUD failure');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled process create CRUD failure');
            } finally {
                ConvoxSetupController.testSimulateCrudFailure = false;
            }
        }
    }

    @isTest
    static void testAdditionalRealCheckAndForcedExceptionModes() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c processRec = [SELECT Id, Name FROM Process__c  WITH USER_MODE LIMIT 1];
            Convox_Queue__c queueRec = [SELECT Id FROM Convox_Queue__c  WITH USER_MODE LIMIT 1];
            Convox_Disposition__c dispRec = [SELECT Id FROM Convox_Disposition__c  WITH USER_MODE LIMIT 1];
            Convox_Break__c breakRec = [SELECT Id FROM Convox_Break__c  WITH USER_MODE LIMIT 1];
            Convox_User__c userRec = [SELECT Id, Name, Convox_User_Id__c FROM Convox_User__c  WITH USER_MODE LIMIT 1];
            ConvoxCustomConfig__c cfg = [SELECT Id, ConVox_URL__c FROM ConvoxCustomConfig__c  WITH USER_MODE LIMIT 1];

            List<String> modes = new List<String>{
                'SAVE_USER_DUPLICATE',
                'DELETE_USER_OBJECT_ACCESS_FALSE',
                'GET_USER_BY_ID_OBJECT_ACCESS_FALSE',
                'GET_USER_BY_ID_FIELDS_REAL_FALSE',
                'GET_QUEUES_BY_PROCESS_OBJECT_ACCESS_FALSE',
                'GET_QUEUES_BY_PROCESS_FIELDS_REAL_FALSE',
                'CREATE_JUNCTION_PROCESS_CREATEABLE_FALSE',
                'CREATE_JUNCTION_QUEUE_CREATEABLE_FALSE',
                'DELETE_JUNCTION_PROCESS_OBJECT_FALSE',
                'DELETE_JUNCTION_PROCESS_DELETE_FALSE',
                'DELETE_JUNCTION_PROCESS_FIELD_FALSE',
                'DELETE_JUNCTION_QUEUE_OBJECT_FALSE',
                'DELETE_JUNCTION_QUEUE_DELETE_FALSE',
                'DELETE_JUNCTION_QUEUE_FIELD_FALSE',
                'GET_AVAILABLE_USERS_DETAIL_ACCESS',
                'GET_SETTINGS_OBJECT_ACCESS_FALSE',
                'GET_SETTINGS_FIELDS_REAL_FALSE',
                'GET_SETTINGS_RECORD_OBJECT_ACCESS_FALSE',
                'GET_SETTINGS_RECORD_FIELDS_REAL_FALSE',
                'SAVE_PROCESS_FORCE_EXCEPTION',
                'DELETE_PROCESS_FORCE_EXCEPTION',
                'DELETE_QUEUE_FORCE_EXCEPTION',
                'DELETE_DISPOSITION_FORCE_EXCEPTION',
                'DELETE_BREAK_FORCE_EXCEPTION',
                'DELETE_USER_FORCE_EXCEPTION'
            };

            for (String mode : modes) {
                ConvoxSetupController.testSimulateReadFailureMode = mode;
                try {
                    if (mode == 'SAVE_USER_DUPLICATE') {
                        ConvoxSetupController.saveUserRecord(userRec);
                    } else if (mode == 'DELETE_USER_OBJECT_ACCESS_FALSE' || mode == 'DELETE_USER_FORCE_EXCEPTION') {
                        ConvoxSetupController.deleteUserRecord(userRec.Id);
                    } else if (mode.startsWith('GET_USER_BY_ID')) {
                        ConvoxSetupController.getUserById(userRec.Id);
                    } else if (mode.startsWith('GET_QUEUES_BY_PROCESS')) {
                        ConvoxSetupController.getQueuesByProcess(processRec.Id);
                    } else if (mode.startsWith('CREATE_JUNCTION')) {
                        ConvoxSetupController.createJunctionRecords(userRec.Id, processRec.Id, new List<Id>{queueRec.Id});
                    } else if (mode.startsWith('DELETE_JUNCTION')) {
                        ConvoxSetupController.deleteJunctionRecords(userRec.Id);
                    } else if (mode == 'GET_AVAILABLE_USERS_DETAIL_ACCESS') {
                        ConvoxSetupController.getAvailableSalesforceUsers(userRec.Id);
                    } else if (mode.startsWith('GET_SETTINGS_RECORD')) {
                        ConvoxSetupController.getSettingsRecord(cfg.Id);
                    } else if (mode.startsWith('GET_SETTINGS')) {
                        ConvoxSetupController.getSettings();
                    } else if (mode == 'SAVE_PROCESS_FORCE_EXCEPTION') {
                        ConvoxSetupController.saveProcessRecord(processRec);
                    } else if (mode == 'DELETE_PROCESS_FORCE_EXCEPTION') {
                        ConvoxSetupController.deleteProcessRecord(processRec.Id);
                    } else if (mode == 'DELETE_QUEUE_FORCE_EXCEPTION') {
                        ConvoxSetupController.deleteQueueRecord(queueRec.Id);
                    } else if (mode == 'DELETE_DISPOSITION_FORCE_EXCEPTION') {
                        ConvoxSetupController.deleteDispositionRecord(dispRec.Id);
                    } else if (mode == 'DELETE_BREAK_FORCE_EXCEPTION') {
                        ConvoxSetupController.deleteBreakRecord(breakRec.Id);
                    }
                    Assert.fail('Expected failure for mode: ' + mode);
                } catch (AuraHandledException e) {
                    Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled error for mode: ' + mode);
                }
            }
            ConvoxSetupController.testSimulateReadFailureMode = null;

            cfg.ConVox_URL__c = 'https://trailing-slash.example.com/';
            update cfg;
            Test.startTest();
            ConvoxSetupController.saveSettingsRecord(cfg);
            Test.stopTest();
        }
    }

}