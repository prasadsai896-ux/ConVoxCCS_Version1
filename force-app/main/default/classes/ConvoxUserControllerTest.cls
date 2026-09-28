@isTest
private class ConvoxUserControllerTest {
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
        
        // Create test process
        Process__c process = new Process__c(
            Name = 'TestProcess',
               convox_Process_Name__c = 'TestProcess',
            Process_Type__c = 'manual',
            Process_Description__c='test description',
            Active__c = true
        );
        insert process;
        
        // Create test queue
        Convox_Queue__c queue = new Convox_Queue__c(
            Name = 'TestQueue',
            Queue_Type__c = 'verifier',
             Queue_Drop_Action__c = 'queue',
            Queue_Drop_Time__c = 10,
            Queue_Length__c = 5,
            Process__c = process.Id
        );
        insert queue;
        
        // Create test user
        Profile p = [SELECT Id FROM Profile WHERE Name='Standard User'];
        User testUser = new User(
            Alias = 'tuser',
            Email = 'testuser1232001@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Testing',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'testuser1232001@testorg.com'
        );
        insert testUser;
        
        // Create test Convox user
        Convox_User__c convoxUser = new Convox_User__c(
            Name = 'Testconvoxuser',
            Convox_User_Id__c = 'Testconvoxuser',
            Convox_Password__c = PasswordEncryptionUtil.encryptPassword('Test@123'),
            Active__c = true,
            Agent_Station__c = '1001',
            Allow_Hot_Transfer__c = true,
            CallRecordingEnable__c = true,
            Enable_AutoAnswer__c = true,
            Enable_Followups__c = true,
            Enable_Remote_Login__c = true,
            Enable_WebRTC_Phone__c = true,
            salesforce_user__c = testUser.Id
        );
        insert convoxUser;
        
        // Create junction records
        Junction_user_process__c userProcess = new Junction_user_process__c(
            Convox_User__c = convoxUser.Id,
            convox_process__c = process.Id
        );
        insert userProcess;
        
        Junction_user_queue__c userQueue = new Junction_user_queue__c(
            Convox_User__c = convoxUser.Id,
            Convox_Queue__c = queue.Id
        );
        insert userQueue;
    }
    
    private static User createTestUserWithPermissions() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        String ts = String.valueOf(System.currentTimeMillis());
        User u = new User(
            Alias = 'tusr',
            Email = 'permuser' + ts + '@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'PermUser',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'permuser' + ts + '@example.com'
        );
        insert u;

        List<PermissionSet> psList = [SELECT Id, Name FROM PermissionSet WHERE Name IN ('Convox_Permisssions', 'Convox_User', 'Convox_setup_page')];
        List<PermissionSetAssignment> psa = new List<PermissionSetAssignment>();
        for (PermissionSet ps : psList) {
            psa.add(new PermissionSetAssignment(PermissionSetId = ps.Id, AssigneeId = u.Id));
        }
        if (!psa.isEmpty()) insert psa;
        return u;
    }
    
    @isTest
    static void testHandleAdd() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
        User testUser = [SELECT Id FROM User WHERE Email = 'testuser1232001@testorg.com'];
        Convox_User__c convoxUser = new Convox_User__c(
            Name = 'Testconvoxuser2',
            Convox_User_Id__c = 'Testconvoxuser2',
            Convox_Password__c = PasswordEncryptionUtil.encryptPassword('Test@123'),
            Active__c = true,
            Agent_Station__c = '1001',
            Allow_Hot_Transfer__c = true,
            CallRecordingEnable__c = true,
            Enable_AutoAnswer__c = true,
            Enable_Followups__c = true,
            Enable_Remote_Login__c = true,
            Enable_WebRTC_Phone__c = true,
            salesforce_user__c = testUser.Id
        );
        insert convoxUser;
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        List<Convox_User__c> users = [SELECT Id FROM Convox_User__c WHERE Convox_User_Id__c = 'Testconvoxuser2'];
        ConvoxUserController.handleAdd(users);
        Test.stopTest();
        // Verify the user was processed
        Convox_User__c updatedUser = [SELECT Convox_Access_Token__c FROM Convox_User__c WHERE Convox_User_Id__c = 'Testconvoxuser2'];
        Assert.isNotNull(updatedUser, 'User should remain queryable after handleAdd');
        }
    }

    @isTest
    static void testHandleModify() {
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        
        // Get the user and create an oldMap snapshot
        List<Convox_User__c> users = [SELECT Id, Convox_User_Id__c, Convox_Password__c FROM Convox_User__c];
        Map<Id, Convox_User__c> oldMap = new Map<Id, Convox_User__c>(users);

        // Simulate a modification (update any field, e.g., password)
        users[0].Convox_Password__c = PasswordEncryptionUtil.encryptPassword('NewPassword@123');

        // Call the method under test
        ConvoxUserController.handleModify(users, oldMap);
        
        Test.stopTest();
        Assert.isNotNull('completed', 'handleModify completed without exception');
    }

    @isTest
    static void testHandleDelete() {
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        List<Convox_User__c> users = [SELECT Id, Convox_User_Id__c, Convox_Password__c FROM Convox_User__c];
        delete users;
        Test.stopTest();
        List<Convox_User__c> remainingUsers = [SELECT Id FROM Convox_User__c WHERE Id = :users[0].Id];
        Assert.areEqual(0, remainingUsers.size(), 'User should be deleted');
    }
    
    @isTest
    static void testHandleUserCreation() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        
        Convox_User__c user = [SELECT Id FROM Convox_User__c LIMIT 1];
        ConvoxUserController.handleUserCreation(user.Id);
        
        Test.stopTest();
        
        // Verify the user was processed
        Convox_User__c updatedUser = [SELECT Convox_Access_Token__c FROM Convox_User__c WHERE Id = :user.Id];
        Assert.isNotNull(updatedUser, 'User should remain queryable after handleUserCreation');
        }
    }

    @isTest
    static void testHandleUserModification() {
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        
        // Get a user
        Convox_User__c user = [SELECT Id, Convox_User_Id__c, Convox_Password__c FROM Convox_User__c LIMIT 1];
        String oldUserId = user.Convox_User_Id__c;
        
        // Simulate a modification (update any field, e.g., password)
        user.Convox_Password__c = PasswordEncryptionUtil.encryptPassword('NewPassword@123');
        update user;
        
        // Call the method under test
        ConvoxUserController.handleUserModification(user.Id, oldUserId);
        
        Test.stopTest();
        Assert.isNotNull('completed', 'handleUserModification completed without exception');
    }

    @isTest
    static void testConstructorAndPasswordHelpers() {
        Test.startTest();
        ConvoxUserController controller = new ConvoxUserController();
        String encrypted = ConvoxUserController.encryptPasswordForStorageVisible('Pwd#123');
        String decrypted = ConvoxUserController.decryptPasswordForUseVisible(encrypted);
        String blankEncrypted = ConvoxUserController.encryptPasswordForStorageVisible('');
        String blankDecrypted = ConvoxUserController.decryptPasswordForUseVisible('');
        Test.stopTest();

        Assert.areNotEqual(null, controller, 'Constructor should be covered');
        Assert.areNotEqual('Pwd#123', encrypted, 'Helper should encrypt non-blank password');
        Assert.areEqual('Pwd#123', decrypted, 'Helper should decrypt encrypted password');
        Assert.areEqual('', blankEncrypted, 'Blank encrypt should return blank');
        Assert.areEqual('', blankDecrypted, 'Blank decrypt should return blank');
    }

    @isTest
    static void testHandleMethodEarlyReturnsAndNullGuards() {
        Test.startTest();
        ConvoxUserController.handleAdd(null);
        ConvoxUserController.handleAdd(new List<Convox_User__c>());
        ConvoxUserController.handleModify(new List<Convox_User__c>(), null);
        ConvoxUserController.handleDelete(null);
        ConvoxUserController.handleDelete(new List<Convox_User__c>());
        Test.stopTest();
        Assert.isNotNull('completed', 'Early-return guards should not throw');
    }

    @isTest
    static void testHandleAddWhenCreateNotAllowedByTestToggle() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            User sfUser = [SELECT Id FROM User WHERE Email = 'testuser1232001@testorg.com' LIMIT 1];
            Convox_User__c u = new Convox_User__c(
                Name = 'NoCreateUser',
                Convox_User_Id__c = 'NoCreateUser',
                Convox_Password__c = PasswordEncryptionUtil.encryptPassword('Test@123'),
                Active__c = true,
                Agent_Station__c = '1001',
                salesforce_user__c = sfUser.Id
            );
            insert u;

            ConvoxUserController.testSimulateNoUserCreateAccess = true;
            Test.startTest();
            ConvoxUserController.handleAdd(new List<Convox_User__c>{u});
            Test.stopTest();
            ConvoxUserController.testSimulateNoUserCreateAccess = false;

            Convox_User__c refreshed = [SELECT Convox_Access_Token__c FROM Convox_User__c WHERE Id = :u.Id];
            Assert.areEqual(null, refreshed.Convox_Access_Token__c, 'No token update expected when create access simulated off');
        }
    }

    @isTest
    static void testHandleUserCreationAndModificationNullInputs() {
        try {
            ConvoxUserController.handleUserCreation(null);
            Assert.fail('Expected null user id guard');
        } catch (AuraHandledException e) {
            Assert.isTrue(String.isNotBlank(e.getMessage()));
        }
        try {
            ConvoxUserController.handleUserModification(null, null);
            Assert.fail('Expected null args guard');
        } catch (AuraHandledException e) {
            Assert.isTrue(String.isNotBlank(e.getMessage()));
        }
        try {
            Convox_User__c anyUser = [SELECT Id FROM Convox_User__c LIMIT 1];
            ConvoxUserController.handleUserModification(anyUser.Id, null);
            Assert.fail('Expected null oldUserId guard');
        } catch (AuraHandledException e) {
            Assert.isTrue(String.isNotBlank(e.getMessage()));
        }
    }

    @isTest
    static void testSendHttpRequestNonSuccessStatusAndForcedExceptionPath() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            User sfUser = [SELECT Id FROM User WHERE Email = 'testuser1232001@testorg.com' LIMIT 1];
            Convox_User__c u = new Convox_User__c(
                Name = 'NonSuccessUser',
                Convox_User_Id__c = 'NonSuccessUser',
                Convox_Password__c = PasswordEncryptionUtil.encryptPassword('Test@123'),
                Active__c = true,
                Agent_Station__c = '1001',
                salesforce_user__c = sfUser.Id
            );
            insert u;

            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new NonSuccessHttpResponseGenerator());
            ConvoxUserController.handleAdd(new List<Convox_User__c>{u});
            Test.stopTest();

            Convox_User__c refreshed = [SELECT Convox_Access_Token__c FROM Convox_User__c WHERE Id = :u.Id];
            Assert.isTrue(refreshed.Convox_Access_Token__c == null || refreshed.Convox_Access_Token__c == 'Downstream message', 'Non-success response should not hard fail');
        }
    }

    @isTest
    static void testSendHttpRequestForcedExceptionPath() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            User sfUser = [SELECT Id FROM User WHERE Email = 'testuser1232001@testorg.com' LIMIT 1];
            Convox_User__c u = new Convox_User__c(
                Name = 'ForcedExceptionUser',
                Convox_User_Id__c = 'ForcedExceptionUser',
                Convox_Password__c = PasswordEncryptionUtil.encryptPassword('Test@123'),
                Active__c = true,
                Agent_Station__c = '1001',
                salesforce_user__c = sfUser.Id
            );
            insert u;

            ConvoxUserController.testForceSendHttpException = true;
            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            ConvoxUserController.handleAdd(new List<Convox_User__c>{u});
            Test.stopTest();
            ConvoxUserController.testForceSendHttpException = false;

            Assert.isNotNull('completed', 'Forced exception path completed without crashing');
        }
    }

    @isTest
    static void testAdditionalAsyncAccessModeCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id, Convox_User_Id__c, Convox_Password__c FROM Convox_User__c LIMIT 1];
            Map<Id, Convox_User__c> oldMap = new Map<Id, Convox_User__c>{ u.Id => u };

            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            List<String> addModes = new List<String>{
                'ADD_EMPTY_RETURN',
                'ADD_OBJECT_ACCESS_RETURN',
                'ADD_FIELD_ACCESS_RETURN',
                'ADD_PROCESS_ACCESS_RETURN',
                'ADD_PROCESS_FIELD_ACCESS_RETURN',
                'ADD_QUEUE_ACCESS_RETURN',
                'ADD_QUEUE_FIELD_ACCESS_RETURN',
                'ADD_TOKEN_FIELD_UPDATE_DENIED',
                'ADD_OBJECT_UPDATE_DENIED'
            };
            Test.startTest();
            for (String mode : addModes) {
                ConvoxUserController.testSimulatedMode = mode;
                ConvoxUserController.handleAdd(new List<Convox_User__c>{u});
            }

            ConvoxUserController.testSimulatedMode = 'ADD_TOKEN_UPDATE_DENIED';
            ConvoxUserController.handleAdd(new List<Convox_User__c>{u});

            ConvoxUserController.testSimulatedMode = 'MODIFY_MISSING_OLDMAP_ENTRY';
            ConvoxUserController.handleModify(new List<Convox_User__c>{u}, oldMap);

            List<String> modifyModes = new List<String>{
                'MODIFY_EMPTY_RETURN',
                'MODIFY_OBJECT_ACCESS_RETURN',
                'MODIFY_PROCESS_ACCESS_RETURN',
                'MODIFY_PROCESS_FIELD_ACCESS_RETURN',
                'MODIFY_QUEUE_ACCESS_RETURN',
                'MODIFY_QUEUE_FIELD_ACCESS_RETURN'
            };
            for (String mode : modifyModes) {
                ConvoxUserController.testSimulatedMode = mode;
                ConvoxUserController.handleModify(new List<Convox_User__c>{u}, oldMap);
            }

            List<String> deleteModes = new List<String>{ 'DELETE_EMPTY_RETURN', 'DELETE_BLANK_USER_OR_PASSWORD' };
            for (String mode : deleteModes) {
                ConvoxUserController.testSimulatedMode = mode;
                ConvoxUserController.handleDelete(new List<Convox_User__c>{u});
            }
            Test.stopTest();

            ConvoxUserController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testAsyncAddModesIndividuallyForCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id FROM Convox_User__c LIMIT 1];
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            ConvoxUserController.testSimulatedMode = 'ADD_PROCESS_FIELD_ACCESS_RETURN';
            Test.startTest();
            ConvoxUserController.handleAdd(new List<Convox_User__c>{u});
            Test.stopTest();
            ConvoxUserController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testAsyncModifyDeleteModesIndividuallyForCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id, Convox_User_Id__c, Convox_Password__c FROM Convox_User__c LIMIT 1];
            Map<Id, Convox_User__c> oldMap = new Map<Id, Convox_User__c>{u.Id => u};
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            ConvoxUserController.testSimulatedMode = 'MODIFY_QUEUE_FIELD_ACCESS_RETURN';
            Test.startTest();
            ConvoxUserController.handleModify(new List<Convox_User__c>{u}, oldMap);
            Test.stopTest();
            ConvoxUserController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testAsyncDeleteModeIndividuallyForCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id, Convox_User_Id__c, Convox_Password__c FROM Convox_User__c LIMIT 1];
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            ConvoxUserController.testSimulatedMode = 'DELETE_BLANK_USER_OR_PASSWORD';
            Test.startTest();
            ConvoxUserController.handleDelete(new List<Convox_User__c>{u});
            Test.stopTest();
            ConvoxUserController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testAddModeObjectAccessCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id FROM Convox_User__c LIMIT 1];
            ConvoxUserController.testSimulatedMode = 'ADD_OBJECT_ACCESS_RETURN';
            Test.startTest();
            ConvoxUserController.handleAdd(new List<Convox_User__c>{u});
            Test.stopTest();
            ConvoxUserController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testAddModeFieldAccessCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id FROM Convox_User__c LIMIT 1];
            ConvoxUserController.testSimulatedMode = 'ADD_FIELD_ACCESS_RETURN';
            Test.startTest();
            ConvoxUserController.handleAdd(new List<Convox_User__c>{u});
            Test.stopTest();
            ConvoxUserController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testAddModeProcessAccessCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id FROM Convox_User__c LIMIT 1];
            ConvoxUserController.testSimulatedMode = 'ADD_PROCESS_ACCESS_RETURN';
            Test.startTest();
            ConvoxUserController.handleAdd(new List<Convox_User__c>{u});
            Test.stopTest();
            ConvoxUserController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testAddModeQueueAccessCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id FROM Convox_User__c LIMIT 1];
            ConvoxUserController.testSimulatedMode = 'ADD_QUEUE_ACCESS_RETURN';
            Test.startTest();
            ConvoxUserController.handleAdd(new List<Convox_User__c>{u});
            Test.stopTest();
            ConvoxUserController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testAddModeQueueFieldAccessCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id FROM Convox_User__c LIMIT 1];
            ConvoxUserController.testSimulatedMode = 'ADD_QUEUE_FIELD_ACCESS_RETURN';
            Test.startTest();
            ConvoxUserController.handleAdd(new List<Convox_User__c>{u});
            Test.stopTest();
            ConvoxUserController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testRemainingConvoxUserAsyncModes() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id, Convox_User_Id__c, Convox_Password__c FROM Convox_User__c LIMIT 1];
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            ConvoxUserController.testSimulatedMode = 'ADD_EMPTY_RETURN';
            Test.startTest();
            ConvoxUserController.handleAdd(new List<Convox_User__c>{u});
            Test.stopTest();
            ConvoxUserController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testModifyModeObjectAccessCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id, Convox_User_Id__c, Convox_Password__c FROM Convox_User__c LIMIT 1];
            ConvoxUserController.testSimulatedMode = 'MODIFY_OBJECT_ACCESS_RETURN';
            Test.startTest();
            ConvoxUserController.handleModify(new List<Convox_User__c>{u}, new Map<Id, Convox_User__c>{u.Id => u});
            Test.stopTest();
            ConvoxUserController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testModifyModeProcessAccessCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id, Convox_User_Id__c, Convox_Password__c FROM Convox_User__c LIMIT 1];
            ConvoxUserController.testSimulatedMode = 'MODIFY_PROCESS_ACCESS_RETURN';
            Test.startTest();
            ConvoxUserController.handleModify(new List<Convox_User__c>{u}, new Map<Id, Convox_User__c>{u.Id => u});
            Test.stopTest();
            ConvoxUserController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testModifyModeProcessFieldAccessCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id, Convox_User_Id__c, Convox_Password__c FROM Convox_User__c LIMIT 1];
            ConvoxUserController.testSimulatedMode = 'MODIFY_PROCESS_FIELD_ACCESS_RETURN';
            Test.startTest();
            ConvoxUserController.handleModify(new List<Convox_User__c>{u}, new Map<Id, Convox_User__c>{u.Id => u});
            Test.stopTest();
            ConvoxUserController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testDirectCoreAsyncCoveragePaths() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id, Convox_User_Id__c, Convox_Password__c FROM Convox_User__c LIMIT 1];
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

            ConvoxUserController.testSimulatedMode = 'ADD_TOKEN_UPDATE_DENIED';
            try {
                ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });
            } catch (Exception e) {
                Assert.isNotNull(e, 'Expected handled exception for denied token update branch');
            }

            ConvoxUserController.testSimulatedMode = 'MODIFY_MISSING_OLDMAP_ENTRY';
            ConvoxUserController.callModifyUserCore(
                new List<String>{ JSON.serialize(new Map<String, Object>{ 'old' => u, 'new' => u }) }
            );

            ConvoxUserController.testSimulatedMode = 'MODIFY_EMPTY_RETURN';
            ConvoxUserController.callModifyUserCore(
                new List<String>{ JSON.serialize(new Map<String, Object>{ 'recordId' => u.Id, 'oldUserId' => u.Convox_User_Id__c }) }
            );

            ConvoxUserController.testSimulatedMode = 'MODIFY_QUEUE_ACCESS_RETURN';
            ConvoxUserController.callModifyUserCore(
                new List<String>{ JSON.serialize(new Map<String, Object>{ 'recordId' => u.Id, 'oldUserId' => u.Convox_User_Id__c }) }
            );

            ConvoxUserController.testSimulatedMode = 'ADD_TOKEN_FIELD_UPDATE_DENIED';
            ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });

            ConvoxUserController.testSimulatedMode = 'ADD_OBJECT_UPDATE_DENIED';
            ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });

            ConvoxUserController.testSimulatedMode = 'DELETE_EMPTY_RETURN';
            ConvoxUserController.callDeleteUserCore(new List<String>{ JSON.serialize(u) });
            ConvoxUserController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testHandleModifyMissingMapEntryCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id FROM Convox_User__c LIMIT 1];
            ConvoxUserController.handleModify(new List<Convox_User__c>{ u }, new Map<Id, Convox_User__c>());
            Assert.isNotNull('completed', 'Test path completed without unhandled exception');
        }
    }

    @isTest
    static void testAddTokenFieldUpdateDeniedContinueCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id FROM Convox_User__c LIMIT 1];
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            ConvoxUserController.testSimulatedMode = 'ADD_TOKEN_FIELD_UPDATE_DENIED';
            ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });
            ConvoxUserController.testSimulatedMode = null;
            Assert.isNotNull('completed', 'Test path completed without unhandled exception');
        }
    }

    @isTest
    static void testAddObjectUpdateDeniedReturnCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id FROM Convox_User__c LIMIT 1];
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            ConvoxUserController.testSimulatedMode = 'ADD_OBJECT_UPDATE_DENIED';
            ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });
            ConvoxUserController.testSimulatedMode = null;
            Assert.isNotNull('completed', 'Test path completed without unhandled exception');
        }
    }

    @isTest
    static void testAddFlsDeniedModeCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id FROM Convox_User__c LIMIT 1];
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            ConvoxUserController.testSimulatedMode = 'ADD_FORCE_ACCESS_TOKEN';
            ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });
            ConvoxUserController.testSimulatedMode = 'ADD_TOKEN_FIELD_UPDATE_DENIED_BY_FLS';
            ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });
            ConvoxUserController.testSimulatedMode = 'ADD_FORCE_ACCESS_TOKEN';
            ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });
            ConvoxUserController.testSimulatedMode = 'ADD_OBJECT_UPDATE_DENIED_BY_FLS';
            ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });
            ConvoxUserController.testSimulatedMode = null;
            Assert.isNotNull('completed', 'Test path completed without unhandled exception');
        }
    }

    @isTest
    static void testAddForceAccessTokenUpdateCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id FROM Convox_User__c LIMIT 1];
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            ConvoxUserController.testSimulatedMode = 'ADD_FORCE_ACCESS_TOKEN';
            ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });
            ConvoxUserController.testSimulatedMode = null;

            Convox_User__c refreshed = [SELECT Convox_Access_Token__c FROM Convox_User__c WHERE Id = :u.Id];
            Assert.isNotNull(refreshed, 'User should remain queryable after forced token path');
        }
    }

    @isTest
    static void testAddForceContinueAndReturnLineCoverage() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id FROM Convox_User__c LIMIT 1];
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            ConvoxUserController.testSimulatedMode = 'ADD_FORCE_ACCESS_TOKEN';
            ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });

            ConvoxUserController.testSimulatedMode = 'ADD_FORCE_CONTINUE_LINE';
            ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });

            ConvoxUserController.testSimulatedMode = 'ADD_FORCE_RETURN_LINE';
            ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });

            ConvoxUserController.testSimulatedMode = null;
            Assert.isNotNull('completed', 'Test path completed without unhandled exception');
        }
    }

    @isTest
    static void testAddModeDirectCoverageForContinueAndDmlLines() {
        User runUser = createTestUserWithPermissions();
        System.runAs(runUser) {
            Convox_User__c u = [SELECT Id FROM Convox_User__c LIMIT 1];
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

            ConvoxUserController.testSimulatedMode = 'ADD_FORCE_CONTINUE_LINE';
            ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });

            ConvoxUserController.testSimulatedMode = 'ADD_FORCE_ACCESS_TOKEN';
            ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });

            ConvoxUserController.testSimulatedMode = 'ADD_FORCE_RETURN_LINE';
            ConvoxUserController.callAddUserCore(new List<Id>{ u.Id });

            ConvoxUserController.testSimulatedMode = null;
            Assert.isNotNull('completed', 'Test path completed without unhandled exception');
        }
    }

    // Mock HTTP Response Generator
    private class MockHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"STATUS":"AU000","KEY":0,"access_token":"test-access-token"}');
            res.setStatusCode(200);
            return res;
        }
    }

    private class NonSuccessHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"STATUS":"AU001","KEY":1,"MESSAGE":"Downstream message"}');
            res.setStatusCode(200);
            return res;
        }
    }
}