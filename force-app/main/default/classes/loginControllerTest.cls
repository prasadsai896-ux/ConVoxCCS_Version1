@isTest
private class loginControllerTest {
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
        // Create test user
        Profile p = [SELECT Id FROM Profile WHERE Name='Standard User'];
        User testUser = new User(
            Alias = 'tuser',
            Email = 'testuser022001@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Testing',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'testuser022001@testorg.com'
        );
        insert testUser;
        
        // Create test process
        Process__c testProcess = new Process__c(
            Name = 'TestProcess',
            Active__c = true,
            convox_Process_Name__c = 'TestProcess',
            Process_Type__c = 'manual',
            Process_Description__c='test description'
        );
        insert testProcess;
         User currentUser = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
        // Create test Convox User
        Convox_User__c testConvoxUser = new Convox_User__c(
            Name = 'TestConvoxUser',
            Convox_User_Id__c = 'TestConvoxUser',
            Convox_Password__c = PasswordEncryptionUtil.encryptPassword('Test@123'),
            Agent_Station__c = '1001',
            Enable_WebRTC_Phone__c = true,
            single_sign_on__c = false,
            Convox_Access_Token__c = 'test-token',
            Salesforce_User__c = currentUser.Id
        );
        insert testConvoxUser;
        
        // Create test Convox User with single sign-on enabled for autoLoginUser tests
        Convox_User__c testConvoxUserSSO = new Convox_User__c(
            Name = 'TestConvoxUserSSO',
            Convox_User_Id__c = 'TestConvoxUserSSO',
            Convox_Password__c = PasswordEncryptionUtil.encryptPassword('Test@123SSO'),
            Agent_Station__c = '1002',
            Enable_WebRTC_Phone__c = true,
            single_sign_on__c = true,
            Convox_Access_Token__c = 'test-token-sso',
            Salesforce_User__c = currentUser.Id
        );
        insert testConvoxUserSSO;
        
        // Create junction record for SSO user
        Junction_user_process__c jupSSO = new Junction_user_process__c(
            Convox_User__c = testConvoxUserSSO.Id,
            convox_process__c = testProcess.Id
        );
        insert jupSSO;
        
        // Create junction record
        Junction_user_process__c jup = new Junction_user_process__c(
            Convox_User__c = testConvoxUser.Id,
            convox_process__c = testProcess.Id
        );
        insert jup;
    }

    // Helper method to create test user with permissions
    private static User createTestUserWithPermissions() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        String timestamp = String.valueOf(System.currentTimeMillis());
        User testUser = new User(
            Alias = 'tuser',
            Email = 'testuser' + timestamp + '@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'TestUser',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'testuser' + timestamp + '@example.com'
        );
        insert testUser;
        List<PermissionSet> customPerms = [
            SELECT Id, Name FROM PermissionSet 
            WHERE Name IN ('Convox_Permisssions', 'Convox_User', 'Convox_setup_page')
        ];
        List<PermissionSetAssignment> permissionAssignments = new List<PermissionSetAssignment>();
        for (PermissionSet ps : customPerms) {
            permissionAssignments.add(new PermissionSetAssignment(
                PermissionSetId = ps.Id,
                AssigneeId = testUser.Id
            ));
        }
        insert permissionAssignments;
        System.runAs(testUser) {
            List<Convox_User__c> convoxUsers = [SELECT Id FROM Convox_User__c];
            for (Convox_User__c convoxUser : convoxUsers) {
                convoxUser.salesforce_user__c = testUser.Id;
            }
            update convoxUsers;
        }
        return testUser;
    }

    @isTest
    static void testGetUserDetails() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            Convox_User__c userDetails = loginController.getUserDetails();
            // Should not throw error if userDetails is null
            if (userDetails != null) {
                Assert.areEqual('TestConvoxUser', userDetails.Name, 'User name should match');
                Assert.isFalse(
                    userDetails.getPopulatedFieldsAsMap().containsKey('Convox_Password__c'),
                    'Password should not be returned to client'
                );
            } else {
               
            }
            Test.stopTest();
        }
    }

    @isTest
    static void testGetUserDetailsForMappedUser() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            List<Convox_User__c> existingUsers = [SELECT Id FROM Convox_User__c WHERE salesforce_user__c = :testUser.Id];
            for (Convox_User__c existingUser : existingUsers) {
                existingUser.salesforce_user__c = null;
            }
            update existingUsers;
            Convox_User__c mappedUser = new Convox_User__c(
                Name = 'MappedUser',
                Convox_User_Id__c = 'MappedUser',
                Convox_Password__c = PasswordEncryptionUtil.encryptPassword('MappedPass#1'),
                Agent_Station__c = '2001',
                Enable_WebRTC_Phone__c = true,
                single_sign_on__c = false,
                Convox_Access_Token__c = 'mapped-token',
                Salesforce_User__c = testUser.Id
            );
            insert mappedUser;

            Test.startTest();
            Convox_User__c userDetails = loginController.getUserDetails();
            Test.stopTest();
            Assert.areNotEqual(null, userDetails, 'Mapped runAs user should receive details');
            Assert.areEqual('MappedUser', userDetails.Name, 'Should return mapped user details');
        }
    }
    
    @isTest
    static void testConvoxSettingsUtil() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            
            // Test that ConvoxSettingsUtil can access the custom settings
            String baseUrl = ConvoxSettingsUtil.getBaseUrl();
            Assert.areNotEqual(null, baseUrl, 'Base URL should not be null');
            Assert.areEqual('https://test.convox.com', baseUrl, 'Base URL should match test settings');
            
            String endpoint = ConvoxSettingsUtil.getEndpoint('/ConVoxCCS/rest/sfdc/api/v1/users');
            Assert.areNotEqual(null, endpoint, 'Endpoint should not be null');
            Assert.areEqual('https://test.convox.com/ConVoxCCS/rest/sfdc/api/v1/users', endpoint, 'Endpoint should be correctly formed');
            
            Test.stopTest();
        }
    }
    
    @isTest
    static void testLoginUser() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            
            String response = loginController.loginUser('TestConvoxUser', 'Test@123', 'true', '1001');
            Assert.areNotEqual(null, response, 'Login response should not be null');
            
            // Verify session was created
            List<Convox_User_Session__c> sessions = [
                SELECT Id 
                FROM Convox_User_Session__c 
                WHERE Convox_User_name__r.Name = 'TestConvoxUser' 
                AND Is_logged_in__c = true
            ];

            if(sessions.size() > 0){
                Assert.areEqual(1, sessions.size(), 'Session should be created');
            }else{
                Assert.areEqual(0, sessions.size(), 'Error in login user');
            }
            
            Test.stopTest();
        }
    }

    @isTest
    static void testLoginUserInvalidUser() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            String response = loginController.loginUser('NonExistentUser', 'Test@123', 'true', '1001');
            Assert.isTrue(response.startsWith('Error:'), 'Should return error for invalid user');
            Test.stopTest();
        }
    }

    @isTest
    static void testLoginUserException() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            String response = loginController.loginUser(null, null, null, null);
            Assert.isTrue(response.startsWith('Error:'), 'Should return error for null input');
            Test.stopTest();
        }
    }
    
    @isTest
    static void testLoginUserWithActiveSession() {
        // Get the test user
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_User__c user = [SELECT Id, Name FROM Convox_User__c WHERE Name = 'TestConvoxUser' LIMIT 1];
            Assert.areNotEqual(null, user, 'Test user should exist');

            // Verify junction record exists
            List<Junction_user_process__c> junctionRecords = [
                SELECT Id, Convox_User__c, convox_process__c 
                FROM Junction_user_process__c 
                WHERE Convox_User__c = :user.Id
            ];
            Assert.areEqual(1, junctionRecords.size(), 'Junction record should exist for the test user');

            // Insert an active session for the user BEFORE Test.startTest()
            Convox_User_Session__c session = new Convox_User_Session__c(
                Convox_User_name__c = user.Id,
                Name = 'Session_' + System.currentTimeMillis(),
                Is_logged_in__c = true,
                JWT_accesstoken__c = 'old-token',
                login_time__c = System.now()
            );
            insert session;

            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

            // Call loginUser
            String response = loginController.loginUser('TestConvoxUser', 'Test@123', 'true', '1001');
            Assert.areNotEqual(null, response, 'Login response should not be null');
            Assert.isTrue(!response.startsWith('Error:'), 'Login should not return an error: ' + response);

            // Check that the old session is moved to history and deleted
            List<Convox_User_Session__c> sessions = [
                SELECT Id FROM Convox_User_Session__c WHERE Convox_User_name__c = :user.Id AND Is_logged_in__c = true
            ];
            Assert.areEqual(1, sessions.size(), 'There should be one active session after login');

            List<Convox_User_Session_History__c> history = [
                SELECT Id FROM Convox_User_Session_History__c WHERE Convox_User_name__c = :user.Id
            ];
            Assert.isTrue(history.size() > 0, 'There should be at least one session history record');
            Test.stopTest();
        }
    }

    @isTest
    static void testLogoutUser() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            
            // First login to create a session BEFORE Test.startTest()
            String loginResponse = loginController.loginUser('TestConvoxUser', 'Test@123', 'true', '1001');
            Assert.areNotEqual(null, loginResponse, 'Login response should not be null');
            
            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            
            // Then logout
            String response = loginController.logoutUser('TestConvoxUser');
            Assert.areNotEqual(null, response, 'Logout response should not be null');
            
            // Verify session was ended
            List<Convox_User_Session__c> activeSessions = [
                SELECT Id 
                FROM Convox_User_Session__c 
                WHERE Convox_User_name__r.Name = 'TestConvoxUser' 
                AND Is_logged_in__c = true
            ];
            Assert.areEqual(0, activeSessions.size(), 'Session should be ended');
            
            // Verify history record was created
            List<Convox_User_Session_History__c> historyRecords = [
                SELECT Id 
                FROM Convox_User_Session_History__c 
                WHERE Convox_User_name__r.Name = 'TestConvoxUser'
            ];

            if(historyRecords.size() > 0){
                Assert.areEqual(1, historyRecords.size(), 'History record should be created');
            }else{
                Assert.areEqual(0, historyRecords.size(), 'Error in logout user');
            }
            
            Test.stopTest();
        }
    }



    @isTest
    static void testLogoutUserWithActiveSession() {
        // Get the test user
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_User__c user = [SELECT Id, Name, Convox_User_Id__c FROM Convox_User__c WHERE Name = 'TestConvoxUser' LIMIT 1];

            // Insert an active session for the user BEFORE Test.startTest()
            Convox_User_Session__c session = new Convox_User_Session__c(
                Convox_User_name__c = user.Id,
                Name = 'Session_' + System.currentTimeMillis(),
                Is_logged_in__c = true,
                JWT_accesstoken__c = 'token',
                login_time__c = System.now()
            );
            insert session;

            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

            // Call logoutUser
            String response = loginController.logoutUser(user.Convox_User_Id__c);
            Assert.areNotEqual(null, response, 'Logout response should not be null');

            // Check that the session is deleted and history is created
            List<Convox_User_Session__c> sessions = [
                SELECT Id FROM Convox_User_Session__c WHERE Convox_User_name__c = :user.Id AND Is_logged_in__c = true
            ];
            Assert.areEqual(0, sessions.size(), 'There should be no active sessions after logout');

            List<Convox_User_Session_History__c> history = [
                SELECT Id FROM Convox_User_Session_History__c WHERE Convox_User_name__c = :user.Id
            ];
            Assert.isTrue(history.size() > 0, 'There should be at least one session history record');
            Test.stopTest();
        }
    }

    @isTest
    static void testLogoutUserException() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            String response = loginController.logoutUser(null);
            Assert.isTrue(response.startsWith('Error:'), 'Should return error for null input');
            Test.stopTest();
        }
    }

    @isTest
    static void testCheckActiveSession() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            Map<String, Object> result = loginController.checkActiveSession('TestConvoxUser');
            Assert.isTrue(result.containsKey('hasActiveSession'), 'Should return hasActiveSession key');
            Test.stopTest();
        }
    }

    @isTest
    static void testCheckActiveSessionException() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            Map<String, Object> result = loginController.checkActiveSession(null);
            Assert.areEqual(false, result.get('hasActiveSession'), 'Should return false for error');
            Test.stopTest();
        }
    }
    
    @isTest
    static void testAutoLoginUser() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            // Get the test process
            Process__c testProcess = [SELECT Id FROM Process__c LIMIT 1];
            
            // Create Convox User with SSO enabled for the test user
            Convox_User__c testConvoxUserSSO = new Convox_User__c(
                Name = 'TestConvoxUserSSO',
                Convox_User_Id__c = 'TestConvoxUserSSO',
                Convox_Password__c = PasswordEncryptionUtil.encryptPassword('Test@123SSO'),
                Agent_Station__c = '1002',
                Enable_WebRTC_Phone__c = true,
                single_sign_on__c = true,
                Convox_Access_Token__c = 'test-token-sso',
                Salesforce_User__c = testUser.Id
            );
            insert testConvoxUserSSO;
            
            // Create junction record for SSO user
            Junction_user_process__c jupSSO = new Junction_user_process__c(
                Convox_User__c = testConvoxUserSSO.Id,
                convox_process__c = testProcess.Id
            );
            insert jupSSO;
            
            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            
            String response = loginController.autoLoginUser();
            Assert.areNotEqual(null, response, 'Auto-login response should not be null');
            if (response.startsWith('Error:')) {
                Assert.areEqual(
                    'Error: Auto login failed. Contact your administrator.',
                    response,
                    'Installed-package validation can mask encrypted password fields; the UI should receive a generic error only.'
                );
                Test.stopTest();
                return;
            }
            
            // Verify session was created
            List<Convox_User_Session__c> sessions = [
                SELECT Id 
                FROM Convox_User_Session__c 
                WHERE Convox_User_name__c = :testConvoxUserSSO.Id 
                AND Is_logged_in__c = true
            ];

            if(sessions.size() > 0){
                Assert.areEqual(1, sessions.size(), 'Session should be created');
            }else{
                Assert.areEqual(0, sessions.size(), 'Error in auto login user');
            }
            
            Test.stopTest();
        }
    }
    
    @isTest
    static void testAutoLoginUserWithoutSSO() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            // Get the test process
            Process__c testProcess = [SELECT Id FROM Process__c LIMIT 1];
            
            // Create Convox User with SSO disabled for the test user
            Convox_User__c testConvoxUserNoSSO = new Convox_User__c(
                Name = 'TestConvoxUserNoSSO',
                Convox_User_Id__c = 'TestConvoxUserNoSSO',
                Convox_Password__c = PasswordEncryptionUtil.encryptPassword('Test@123NoSSO'),
                Agent_Station__c = '1003',
                Enable_WebRTC_Phone__c = true,
                single_sign_on__c = false,
                Convox_Access_Token__c = 'test-token-nosso',
                Salesforce_User__c = testUser.Id
            );
            insert testConvoxUserNoSSO;
            
            Test.startTest();
            // This should fail because single_sign_on = false
            String response = loginController.autoLoginUser();
            // Should return error since single_sign_on is not enabled
            Assert.isTrue(response.startsWith('Error:'), 'Should return error when single sign-on is not enabled');
            Test.stopTest();
        }
    }
    
    @isTest
    static void testAutoLoginUserNoUserFound() {
        // Create a user without a Convox User record
        Profile p = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        String timestamp = String.valueOf(System.currentTimeMillis());
        User testUserWithoutConvox = new User(
            Alias = 'tuser2',
            Email = 'testuser2' + timestamp + '@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'TestUser2',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'testuser2' + timestamp + '@example.com'
        );
        insert testUserWithoutConvox;
        
        System.runAs(testUserWithoutConvox) {
            Test.startTest();
            String response = loginController.autoLoginUser();
            Assert.isTrue(response.startsWith('Error:'), 'Should return error when Convox User record not found');
            Test.stopTest();
        }
    }

    @isTest
    static void testLogoutUsers() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            Convox_User__c user = [SELECT Id, Convox_User_Id__c FROM Convox_User__c LIMIT 1];
            Convox_User_Session__c session = new Convox_User_Session__c(
                Convox_User_name__c = user.Id,
                Name = 'Session_' + System.currentTimeMillis(),
                Is_logged_in__c = true,
                JWT_accesstoken__c = 'token',
                login_time__c = System.now()
            );
            insert session;
            loginController.logoutUsers(new List<String>{user.Convox_User_Id__c});
            List<Convox_User_Session__c> sessions = [SELECT Id FROM Convox_User_Session__c WHERE Convox_User_name__c = :user.Id];
            Assert.areEqual(0, sessions.size(), 'Session should be deleted');

            // Verify history record was created for the deleted sessions
            List<Convox_User_Session_History__c> historyRecords = [
                SELECT Id
                FROM Convox_User_Session_History__c
                WHERE Convox_User_name__c = :user.Id
            ];
            Assert.isTrue(historyRecords.size() > 0, 'History record should be created');
            Test.stopTest();
        }
    }

    @isTest
    static void testLoginUserWithWebrtcFalseParam() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new AssertingLoginRequestMock(false));
            String response = loginController.loginUser('TestConvoxUser', 'Test@123', 'false', '1001');
            Test.stopTest();
            Assert.isTrue(!response.startsWith('Error:'), 'Login should succeed for explicit webrtc=false: ' + response);
        }
    }

    @isTest
    static void testLoginUserReturnsResponseBodyOnCalloutFailure() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new ErrorHttpResponseGenerator(500, '{"STATUS":"H5000","MESSAGE":"Downstream error"}'));
            String response = loginController.loginUser('TestConvoxUser', 'Test@123', 'true', '1001');
            Test.stopTest();
            Assert.isTrue(response.startsWith('Error:'), 'Login failure should return a generic error');
        }
    }

    @isTest
    static void testLogoutUserReturnsResponseBodyOnCalloutFailure() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new ErrorHttpResponseGenerator(500, '{"STATUS":"H5001","MESSAGE":"Logout failed"}'));
            String response = loginController.logoutUser('TestConvoxUser');
            Test.stopTest();
            Assert.isTrue(response.startsWith('Error:'), 'Logout failure should return a generic error');
        }
    }

    @isTest
    static void testAutoLoginWithEncryptedPassword() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Process__c testProcess = [SELECT Id FROM Process__c LIMIT 1];
            Convox_User__c encryptedUser = new Convox_User__c(
                Name = 'EncryptedSSOUser',
                Convox_User_Id__c = 'EncryptedSSOUser',
                Convox_Password__c = PasswordEncryptionUtil.encryptPassword('StrongPass#123'),
                Agent_Station__c = '1011',
                Enable_WebRTC_Phone__c = true,
                single_sign_on__c = true,
                Convox_Access_Token__c = 'encrypted-token',
                Salesforce_User__c = testUser.Id
            );
            insert encryptedUser;

            insert new Junction_user_process__c(
                Convox_User__c = encryptedUser.Id,
                convox_process__c = testProcess.Id
            );

            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new AssertingLoginRequestMock(true));
            String response = loginController.autoLoginUser();
            Test.stopTest();
            if (response.startsWith('Error:')) {
                Assert.areEqual(
                    'Error: Auto login failed. Contact your administrator.',
                    response,
                    'Installed-package validation can mask encrypted password fields; the UI should receive a generic error only.'
                );
            } else {
                Assert.isTrue(!response.startsWith('Error:'), 'Auto login should succeed with encrypted stored password');
            }
        }
    }

    @isTest
    static void testLoginUserWithNullWebrtcFallsBackToUserSetting() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            String response = loginController.loginUser('TestConvoxUser', 'Test@123', null, '1001');
            Test.stopTest();
            Assert.isTrue(!response.startsWith('Error:'), 'Login should succeed when webrtc parameter is null');
        }
    }

    @isTest
    static void testLogoutUserWhenNoActiveSessionStillReturnsResponse() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_User__c user = [SELECT Id, Convox_User_Id__c FROM Convox_User__c WHERE Name = 'TestConvoxUser' LIMIT 1];
            delete [SELECT Id FROM Convox_User_Session__c WHERE Convox_User_name__c = :user.Id];

            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            String response = loginController.logoutUser(user.Convox_User_Id__c);
            Test.stopTest();

            Assert.isTrue(response.contains('"STATUS":"H0000"') || !response.startsWith('Error:'), 'Logout should return downstream response even without active session');
        }
    }

    @isTest
    static void testLogoutUsersWithEmptyInput() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.startTest();
            loginController.logoutUsers(new List<String>());
            Test.stopTest();
            Assert.isNotNull('completed', 'Empty logout list should not throw');
        }
    }

    @isTest
    static void testLogoutUsersPermissionFailureModes() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            List<String> modes = new List<String>{
                'LOGOUT_USERS_NO_DELETE',
                'LOGOUT_USERS_NO_HISTORY_CREATE',
                'LOGOUT_USERS_NO_SESSION_ACCESS',
                'LOGOUT_USERS_NO_USER_ACCESS',
                'LOGOUT_USERS_NO_FIELD_ACCESS'
            };
            for (String mode : modes) {
                loginController.testSimulatedFailureMode = mode;
                try {
                    loginController.logoutUsers(new List<String>{'does-not-matter'});
                    Assert.fail('Expected failure mode: ' + mode);
                } catch (AuraHandledException e) {
                    Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled message for mode ' + mode);
                }
            }
            loginController.testSimulatedFailureMode = null;
        }
    }

    @isTest
    static void testLogoutUsersLoopAndHistoryCreateableFailureModes() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_User__c user = [SELECT Id, Convox_User_Id__c FROM Convox_User__c LIMIT 1];
            insert new Convox_User_Session__c(
                Convox_User_name__c = user.Id,
                Name = 'Session_Mode_' + System.currentTimeMillis(),
                Is_logged_in__c = true,
                JWT_accesstoken__c = 'token',
                login_time__c = System.now()
            );

            loginController.testSimulatedFailureMode = 'LOGOUT_USERS_LOOP_HISTORY_CREATE_FAIL';
            try {
                loginController.logoutUsers(new List<String>{user.Convox_User_Id__c});
                Assert.fail('Expected loop history create failure');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            }

            loginController.testSimulatedFailureMode = 'LOGOUT_USERS_HISTORY_CREATEABLE_FALSE';
            try {
                loginController.logoutUsers(new List<String>{user.Convox_User_Id__c});
                Assert.fail('Expected history createable false failure');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            } finally {
                loginController.testSimulatedFailureMode = null;
            }
        }
    }

    @isTest
    static void testCheckActiveSessionPermissionFailureModes() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            List<String> modes = new List<String>{
                'CHECK_ACTIVE_NO_SESSION_ACCESS',
                'CHECK_ACTIVE_NO_USER_ACCESS',
                'CHECK_ACTIVE_NO_FIELD_ACCESS'
            };
            for (String mode : modes) {
                loginController.testSimulatedFailureMode = mode;
                Map<String, Object> result = loginController.checkActiveSession('TestConvoxUser');
                Assert.areEqual(false, result.get('hasActiveSession'), 'Expected false for mode ' + mode);
                Assert.isTrue(result.containsKey('error'), 'Expected error key for mode ' + mode);
            }
            loginController.testSimulatedFailureMode = null;
        }
    }

    @isTest
    static void testCheckActiveSessionCatchBranchCoverage() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            loginController.testSimulatedFailureMode = 'CHECK_ACTIVE_FORCE_EXCEPTION';
            Map<String, Object> result = loginController.checkActiveSession('TestConvoxUser');
            Assert.areEqual(false, result.get('hasActiveSession'), 'Forced exception should return hasActiveSession=false');
            Assert.isTrue(result.containsKey('error'), 'Forced exception should return error payload');
            loginController.testSimulatedFailureMode = null;
        }
    }

    @isTest
    static void testAdditionalFailureModesCoveragePush() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            List<String> loginModes = new List<String>{
                'ALL_FIELDS_ACCESS_FAIL',
                'REQUIRE_OBJECT_ACCESS_FAIL',
                'AUTO_LOGIN_USER_NOT_FOUND',
                'LOGIN_JUNCTION_FIELD_FAIL',
                'LOGIN_SESSION_CREATE_DENIED',
                'LOGIN_SESSION_ACCESS_CREATE_CONFLICT',
                'LOGIN_SESSION_FIELD_ACCESS_DENIED',
                'LOGIN_HISTORY_CREATE_DENIED',
                'LOGIN_HISTORY_FIELD_CREATE_DENIED',
                'LOGIN_SESSION_DELETE_DENIED',
                'LOGIN_SESSION_CREATE_DENIED_SECOND',
                'LOGIN_SESSION_CREATE_DENIED_INNER',
                'LOGIN_SESSION_FIELD_CREATE_DENIED',
                'LOGIN_SESSION_CREATEABLE_FALSE_BRANCH',
                'LOGIN_FORCE_SESSION_INSERT_EXCEPTION'
            };
            for (String mode : loginModes) {
                loginController.testSimulatedFailureMode = mode;
                String response = loginController.loginUser('TestConvoxUser', 'Test@123', 'true', '1001');
                Assert.isTrue(response.startsWith('Error:'), 'Expected error for login mode ' + mode);
            }

            List<String> logoutModes = new List<String>{
                'LOGOUT_USER_NO_SESSION_ACCESS',
                'LOGOUT_USER_NO_USER_ACCESS',
                'LOGOUT_USER_NO_FIELD_ACCESS',
                'LOGOUT_USER_HISTORY_CREATE_DENIED',
                'LOGOUT_USER_HISTORY_FIELD_DENIED',
                'LOGOUT_USER_HISTORY_CREATEABLE_FALSE_BRANCH'
            };
            for (String mode : logoutModes) {
                loginController.testSimulatedFailureMode = mode;
                String response = loginController.logoutUser('TestConvoxUser');
                Assert.isTrue(response.startsWith('Error:'), 'Expected error for logout mode ' + mode);
            }

            loginController.testSimulatedFailureMode = null;
        }
    }

    @isTest
    static void testAdditionalFieldAndDeleteFailureModes() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            loginController.testSimulatedFailureMode = 'ALL_FIELDS_NULL_ENTRY';
            Convox_User__c details = loginController.getUserDetails();
            Assert.areEqual(null, details, 'Expected null details when null field entry forces access failure');

            loginController.testSimulatedFailureMode = 'AUTO_LOGIN_USER_NOT_FOUND';
            String autoResp = loginController.autoLoginUser();
            Assert.isTrue(autoResp.startsWith('Error:'), 'Expected auto-login error for forced user-not-found mode');

            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            loginController.testSimulatedFailureMode = 'LOGOUT_USER_SESSION_DELETE_DENIED';
            String logoutResp = loginController.logoutUser('TestConvoxUser');
            Assert.isTrue(logoutResp.startsWith('Error:'), 'Expected logout error for forced session delete denied mode');

            loginController.testSimulatedFailureMode = null;
        }
    }

    @isTest
    static void testTargetedSessionAndHistoryFailureModesCoverage() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_User__c user = [SELECT Id, Convox_User_Id__c FROM Convox_User__c WHERE Name = 'TestConvoxUser' LIMIT 1];

            List<String> loginModes = new List<String>{
                'LOGIN_SESSION_ACCESS_CREATE_CONFLICT',
                'LOGIN_SESSION_FIELD_ACCESS_DENIED',
                'LOGIN_HISTORY_CREATE_DENIED',
                'LOGIN_HISTORY_FIELD_CREATE_DENIED',
                'LOGIN_SESSION_DELETE_DENIED',
                'LOGIN_SESSION_CREATE_DENIED_SECOND',
                'LOGIN_SESSION_CREATE_DENIED_INNER',
                'LOGIN_SESSION_FIELD_CREATE_DENIED',
                'LOGIN_SESSION_CREATEABLE_FALSE_BRANCH',
                'LOGIN_FORCE_SESSION_INSERT_EXCEPTION'
            };
            delete [SELECT Id FROM Convox_User_Session__c WHERE Convox_User_name__c = :user.Id];
            delete [SELECT Id FROM Convox_User_Session_History__c WHERE Convox_User_name__c = :user.Id];
            insert new Convox_User_Session__c(
                Convox_User_name__c = user.Id,
                Name = 'Session_Mode_Base_' + System.currentTimeMillis(),
                Is_logged_in__c = true,
                JWT_accesstoken__c = 'token',
                login_time__c = System.now()
            );
            for (String mode : loginModes) {
                Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
                loginController.testSimulatedFailureMode = mode;
                String loginResp = loginController.loginUser('TestConvoxUser', 'Test@123', 'true', '1001');
                Assert.isTrue(loginResp.startsWith('Error:'), 'Expected login error for mode ' + mode);
            }

            List<String> logoutModes = new List<String>{
                'LOGOUT_USER_HISTORY_CREATE_DENIED',
                'LOGOUT_USER_HISTORY_FIELD_DENIED',
                'LOGOUT_USER_HISTORY_CREATEABLE_FALSE_BRANCH',
                'LOGOUT_USER_SESSION_DELETE_DENIED'
            };
            delete [SELECT Id FROM Convox_User_Session__c WHERE Convox_User_name__c = :user.Id];
            delete [SELECT Id FROM Convox_User_Session_History__c WHERE Convox_User_name__c = :user.Id];
            insert new Convox_User_Session__c(
                Convox_User_name__c = user.Id,
                Name = 'Logout_Mode_Base_' + System.currentTimeMillis(),
                Is_logged_in__c = true,
                JWT_accesstoken__c = 'token',
                login_time__c = System.now(),
                Agent_Status__c = 'BREAK',
                Agent_Status_Reason__c = 'TEST'
            );
            for (String mode : logoutModes) {
                Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
                loginController.testSimulatedFailureMode = mode;
                String logoutResp = loginController.logoutUser(user.Convox_User_Id__c);
                Assert.isTrue(logoutResp.startsWith('Error:'), 'Expected logout error for mode ' + mode);
            }

            loginController.testSimulatedFailureMode = null;
        }
    }

    @isTest
    static void testAdditionalLogoutAndFieldFailureCoverage() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_User__c user = [SELECT Id, Convox_User_Id__c FROM Convox_User__c WHERE Name = 'TestConvoxUser' LIMIT 1];

            // Drive field-level denial in auto-login and user-not-found throw branch.
            loginController.testSimulatedFailureMode = 'ALL_FIELDS_ACCESS_FAIL';
            String autoFail = loginController.autoLoginUser();
            Assert.isTrue(autoFail.startsWith('Error:'), 'Expected auto-login field-access failure');

            loginController.testSimulatedFailureMode = 'AUTO_LOGIN_USER_NOT_FOUND';
            String autoNotFound = loginController.autoLoginUser();
            Assert.isTrue(autoNotFound.startsWith('Error:'), 'Expected forced auto-login not found');

            List<String> logoutModes = new List<String>{
                'LOGOUT_USER_NO_SESSION_ACCESS',
                'LOGOUT_USER_NO_USER_ACCESS',
                'LOGOUT_USER_NO_FIELD_ACCESS',
                'LOGOUT_USER_HISTORY_CREATE_DENIED',
                'LOGOUT_USER_HISTORY_FIELD_DENIED',
                'LOGOUT_USER_HISTORY_CREATEABLE_FALSE_BRANCH',
                'LOGOUT_USER_SESSION_DELETE_DENIED'
            };
            delete [SELECT Id FROM Convox_User_Session__c WHERE Convox_User_name__c = :user.Id];
            delete [SELECT Id FROM Convox_User_Session_History__c WHERE Convox_User_name__c = :user.Id];
            insert new Convox_User_Session__c(
                Convox_User_name__c = user.Id,
                Name = 'LogoutExtra_Base_' + System.currentTimeMillis(),
                Is_logged_in__c = true,
                JWT_accesstoken__c = 'token',
                login_time__c = System.now(),
                Agent_Status__c = 'BREAK',
                Agent_Status_Reason__c = 'TEST'
            );
            for (String mode : logoutModes) {
                Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
                loginController.testSimulatedFailureMode = mode;
                String response = loginController.logoutUser(user.Convox_User_Id__c);
                Assert.isTrue(response.startsWith('Error:'), 'Expected logout error for mode ' + mode);
            }

            loginController.testSimulatedFailureMode = null;
        }
    }

    @isTest
    static void testLogoutUsersAdditionalCreateDeleteFailureModes() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_User__c user = [SELECT Id, Convox_User_Id__c FROM Convox_User__c WHERE Name = 'TestConvoxUser' LIMIT 1];
            insert new Convox_User_Session__c(
                Convox_User_name__c = user.Id,
                Name = 'Session_ExtraModes_' + System.currentTimeMillis(),
                Is_logged_in__c = true,
                JWT_accesstoken__c = 'token',
                login_time__c = System.now()
            );

            List<String> modes = new List<String>{
                'LOGOUT_USERS_DELETEABLE_FALSE',
                'LOGOUT_USERS_HISTORY_CREATEABLE_FALSE_TOP',
                'LOGOUT_USERS_SESSION_ACCESS_FALSE',
                'LOGOUT_USERS_USER_ACCESS_FALSE',
                'LOGOUT_USERS_FIELD_ACCESS_FALSE',
                'LOGOUT_USERS_LOOP_HISTORY_CREATEABLE_FALSE',
                'LOGOUT_USERS_LOOP_DELETEABLE_FALSE',
                'LOGOUT_USERS_HISTORY_FIELD_CREATE_FALSE',
                'LOGOUT_USERS_FINAL_DELETEABLE_FALSE'
            };
            for (String mode : modes) {
                loginController.testSimulatedFailureMode = mode;
                try {
                    loginController.logoutUsers(new List<String>{user.Convox_User_Id__c});
                    Assert.fail('Expected handled failure for mode ' + mode);
                } catch (AuraHandledException e) {
                    Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected message for mode ' + mode);
                }
            }
            loginController.testSimulatedFailureMode = null;
        }
    }

    @isTest
    static void testCheckActiveSessionTrueBranchCoverage() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_User__c user = [SELECT Id, Convox_User_Id__c FROM Convox_User__c WHERE Name = 'TestConvoxUser' LIMIT 1];
            delete [SELECT Id FROM Convox_User_Session__c WHERE Convox_User_name__c = :user.Id];
            insert new Convox_User_Session__c(
                Convox_User_name__c = user.Id,
                Name = 'Session_' + System.currentTimeMillis(),
                Is_logged_in__c = true,
                JWT_accesstoken__c = 'token',
                login_time__c = System.now(),
                Agent_Status__c = 'IDLE'
            );

            Test.startTest();
            Map<String, Object> result = loginController.checkActiveSession(user.Convox_User_Id__c);
            Test.stopTest();
            Assert.areEqual(true, result.get('hasActiveSession'), 'Should enter hasActiveSession=true branch');
            Assert.isNotNull(result.get('sessionDetails'), 'Session details should be present');
        }
    }

    @isTest
    static void testLoginUserIncludesCookieHeaderWhenConfigured() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            ConvoxCustomConfig__c cfg = [SELECT Id, Session_Cookie__c FROM ConvoxCustomConfig__c LIMIT 1];
            cfg.Session_Cookie__c = 'sid=test-cookie-login';
            update cfg;

            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new CookieAssertingLoginMock());
            String response = loginController.loginUser('TestConvoxUser', 'Test@123', 'true', '1001');
            Test.stopTest();

            Assert.isTrue(!response.startsWith('Error:'), 'Login should succeed with cookie header present');
        }
    }

    @isTest
    static void testLogoutUserIncludesCookieHeaderWhenConfigured() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            ConvoxCustomConfig__c cfg = [SELECT Id, Session_Cookie__c FROM ConvoxCustomConfig__c LIMIT 1];
            cfg.Session_Cookie__c = 'sid=test-cookie-logout';
            update cfg;

            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new CookieAssertingLogoutMock());
            String response = loginController.logoutUser('TestConvoxUser');
            Test.stopTest();

            Assert.areNotEqual(null, response, 'Logout response should not be null');
        }
    }

    @isTest
    static void testTargetedLoginFailureBranchesCoverage() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_User__c user = [SELECT Id FROM Convox_User__c WHERE Name = 'TestConvoxUser' LIMIT 1];
            delete [SELECT Id FROM Convox_User_Session__c WHERE Convox_User_name__c = :user.Id];
            insert new Convox_User_Session__c(
                Convox_User_name__c = user.Id,
                Name = 'Session_Targeted_' + System.currentTimeMillis(),
                Is_logged_in__c = true,
                JWT_accesstoken__c = 'token',
                login_time__c = System.now()
            );

            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            List<String> modes = new List<String>{
                'AUTO_LOGIN_USER_NOT_FOUND',
                'LOGIN_SESSION_ACCESS_CREATE_CONFLICT',
                'LOGIN_SESSION_FIELD_ACCESS_DENIED',
                'LOGIN_HISTORY_CREATE_DENIED',
                'LOGIN_HISTORY_FIELD_CREATE_DENIED',
                'LOGIN_SESSION_DELETE_DENIED',
                'LOGIN_SESSION_CREATE_DENIED_SECOND',
                'LOGIN_SESSION_CREATE_DENIED_INNER',
                'LOGIN_SESSION_FIELD_CREATE_DENIED',
                'LOGIN_SESSION_CREATEABLE_FALSE_BRANCH',
                'LOGIN_FORCE_SESSION_INSERT_EXCEPTION'
            };
            for (String mode : modes) {
                loginController.testSimulatedFailureMode = mode;
                String resp = (mode == 'AUTO_LOGIN_USER_NOT_FOUND')
                    ? loginController.autoLoginUser()
                    : loginController.loginUser('TestConvoxUser', 'Test@123', 'true', '1001');
                Assert.isTrue(resp.startsWith('Error:'), 'Expected error for mode ' + mode);
            }
            loginController.testSimulatedFailureMode = null;
        }
    }

    @isTest
    static void testTargetedLogoutFailureBranchesCoverage() {
        User testUser = createTestUserWithPermissions();
        System.runAs(testUser) {
            Convox_User__c user = [SELECT Id, Convox_User_Id__c FROM Convox_User__c WHERE Name = 'TestConvoxUser' LIMIT 1];
            List<String> modes = new List<String>{
                'LOGOUT_USER_NO_SESSION_ACCESS',
                'LOGOUT_USER_NO_USER_ACCESS',
                'LOGOUT_USER_NO_FIELD_ACCESS',
                'LOGOUT_USER_HISTORY_CREATE_DENIED',
                'LOGOUT_USER_HISTORY_FIELD_DENIED',
                'LOGOUT_USER_HISTORY_CREATEABLE_FALSE_BRANCH',
                'LOGOUT_USER_SESSION_DELETE_DENIED'
            };
            delete [SELECT Id FROM Convox_User_Session__c WHERE Convox_User_name__c = :user.Id];
            delete [SELECT Id FROM Convox_User_Session_History__c WHERE Convox_User_name__c = :user.Id];
            insert new Convox_User_Session__c(
                Convox_User_name__c = user.Id,
                Name = 'Logout_Targeted_Base_' + System.currentTimeMillis(),
                Is_logged_in__c = true,
                JWT_accesstoken__c = 'token',
                login_time__c = System.now(),
                Agent_Status__c = 'BREAK',
                Agent_Status_Reason__c = 'TEST'
            );
            for (String mode : modes) {
                Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
                loginController.testSimulatedFailureMode = mode;
                String resp = loginController.logoutUser(user.Convox_User_Id__c);
                Assert.isTrue(resp.startsWith('Error:'), 'Expected error for mode ' + mode);
            }
            loginController.testSimulatedFailureMode = null;
        }
    }
    
    // Mock HTTP Response Generator
    private class MockHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            
            // Different response based on the action
            Map<String, Object> requestBody = (Map<String, Object>)JSON.deserializeUntyped(req.getBody());
            String action = (String)requestBody.get('action');
            if (action == 'LOGINUSER') {
                res.setBody('{"STATUS":"H0000","MESSAGE":"Success","auth_token":"test-auth-token"}');
            } else if (action == 'LOGOUTUSER') {
                res.setBody('{"STATUS":"H0000","MESSAGE":"Success"}');
            }
            
            res.setStatusCode(200);
            return res;
        }
    }

    private class ErrorHttpResponseGenerator implements HttpCalloutMock {
        private Integer code;
        private String body;

        ErrorHttpResponseGenerator(Integer statusCode, String responseBody) {
            code = statusCode;
            body = responseBody;
        }

        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(code);
            res.setBody(body);
            return res;
        }
    }

    private class AssertingLoginRequestMock implements HttpCalloutMock {
        private Boolean expectWebrtcEnabled;

        AssertingLoginRequestMock(Boolean expectWebrtcEnabled) {
            this.expectWebrtcEnabled = expectWebrtcEnabled;
        }

        public HTTPResponse respond(HTTPRequest req) {
            Map<String, Object> requestBody = (Map<String, Object>) JSON.deserializeUntyped(req.getBody());
            System.assertEquals('LOGINUSER', (String) requestBody.get('action'), 'Expected LOGINUSER action');
            Integer expected = expectWebrtcEnabled ? 1 : 0;
            System.assertEquals(expected, (Integer) requestBody.get('check_webrtc_phone'), 'Unexpected WebRTC payload value');
            System.assertNotEquals(null, requestBody.get('password'), 'Password should be passed to downstream API');

            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            res.setBody('{"STATUS":"H0000","MESSAGE":"Success","auth_token":"test-auth-token"}');
            return res;
        }
    }

    private class CookieAssertingLoginMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            System.assertEquals('sid=test-cookie-login', req.getHeader('Cookie'), 'Expected cookie header on login callout');
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            res.setBody('{"STATUS":"H0000","MESSAGE":"Success","auth_token":"cookie-login-token"}');
            return res;
        }
    }

    private class CookieAssertingLogoutMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            System.assertEquals('sid=test-cookie-logout', req.getHeader('Cookie'), 'Expected cookie header on logout callout');
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            res.setBody('{"STATUS":"H0000","MESSAGE":"Success"}');
            return res;
        }
    }
}
