@isTest
private class ConvoxSettingsUtilTest {
    @TestSetup
    static void setupTestData() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User standardUser = new User(Alias = 'stusr', Email = 'settingsutil@convox.test', EmailEncodingKey = 'UTF-8',
            LastName = 'SettingsUtilTest', LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US', ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles', UserName = 'settingsutil' + System.currentTimeMillis() + '@convox.test');
        insert standardUser;

        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        User settingsAdmin = new User(
            Alias = 'cfgadm',
            Email = 'cfgadm@convox.test',
            EmailEncodingKey = 'UTF-8',
            LastName = 'SettingsAdmin',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = adminProfile.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'cfgadm' + System.currentTimeMillis() + '@convox.test'
        );
        insert settingsAdmin;
        List<PermissionSetAssignment> grants = new List<PermissionSetAssignment>();
        for (PermissionSet ps : [
            SELECT Id FROM PermissionSet WHERE Name IN ('Convox_setup_page', 'Convox_Permisssions')
        ]) {
            grants.add(new PermissionSetAssignment(AssigneeId = settingsAdmin.Id, PermissionSetId = ps.Id));
        }
        insert grants;
        System.runAs(settingsAdmin) {
            insert new ConvoxCustomConfig__c(
                Name = 'Test Settings',
                ConVox_URL__c = 'https://test.convox.com'
            );
        }
    }

    private static User getStandardUser() {
        return [SELECT Id FROM User WHERE UserName LIKE 'settingsutil%@convox.test' ORDER BY CreatedDate DESC LIMIT 1];
    }

    private static User getSettingsAdmin() {
        return [SELECT Id FROM User WHERE Alias = 'cfgadm' LIMIT 1];
    }

    @isTest
    static void testGetBaseUrl() {
        System.runAs(getSettingsAdmin()) {
            Test.startTest();
            String baseUrl = ConvoxSettingsUtil.getBaseUrl();
            Assert.areEqual('https://test.convox.com', baseUrl, 'Base URL should match');
            Test.stopTest();
        }
    }

    @isTest
    static void testGetBaseUrlWithTrailingSlash() {
        System.runAs(getSettingsAdmin()) {
            Test.startTest();
            ConvoxCustomConfig__c settings = [SELECT Id FROM ConvoxCustomConfig__c LIMIT 1];
            settings.ConVox_URL__c = 'https://test.convox.com/';
            update settings;
            String baseUrl = ConvoxSettingsUtil.getBaseUrl();
            Assert.areEqual('https://test.convox.com', baseUrl, 'Base URL should not have trailing slash');
            Test.stopTest();
        }
    }

    @isTest
    static void testGetEndpoint() {
        System.runAs(getSettingsAdmin()) {
            Test.startTest();
            String endpoint = ConvoxSettingsUtil.getEndpoint('/api/v1/test');
            Assert.areEqual('https://test.convox.com/api/v1/test', endpoint, 'Endpoint should be correctly formed');
            Test.stopTest();
        }
    }

    @isTest
    static void testGetEndpointWithoutLeadingSlash() {
        System.runAs(getSettingsAdmin()) {
            Test.startTest();
            String endpoint = ConvoxSettingsUtil.getEndpoint('api/v1/test');
            Assert.areEqual('https://test.convox.com/api/v1/test', endpoint, 'Endpoint should be correctly formed with leading slash');
            Test.stopTest();
        }
    }

    @isTest
    static void testMissingSettings() {
        User standardUser = getStandardUser();
        Test.startTest();
        delete [SELECT Id FROM ConvoxCustomConfig__c];
        System.runAs(standardUser) {
            try {
                ConvoxSettingsUtil.getBaseUrl();
                Assert.fail('Should have thrown an exception');
            } catch (ConvoxSettingsUtil.ConvoxSettingsException e) {
                Assert.areEqual('Convox URL is not configured. Please set up the URL in Convox Settings.', e.getMessage(), 'Error message should match');
            }
        }
        Test.stopTest();
    }

    @isTest
    static void testGetNamedEndpoint() {
        System.runAs(getSettingsAdmin()) {
            Test.startTest();
            String endpoint1 = ConvoxSettingsUtil.getNamedEndpoint('/ConVoxCCS/rest/sfdc/api/v1/CTIConfig');
            String endpoint2 = ConvoxSettingsUtil.getNamedEndpoint('ConVoxCCS/rest/sfdc/api/v1/CTIConfig');
            Test.stopTest();

            Assert.areEqual('https://test.convox.com/ConVoxCCS/rest/sfdc/api/v1/CTIConfig', endpoint1, 'Callouts should use the ConVox URL from settings');
            Assert.areEqual('https://test.convox.com/ConVoxCCS/rest/sfdc/api/v1/CTIConfig', endpoint2, 'Path without a leading slash should still use the configured URL');
        }
    }

    @isTest
    static void testGetAccessToken() {
        System.runAs(getSettingsAdmin()) {
            ConvoxSettingsUtil.rememberOrgDefaultsForTests('https://test.convox.com', 'Test Access Token', null);
            Test.startTest();
            String token = ConvoxSettingsUtil.getAccessToken();
            Test.stopTest();
            Assert.isTrue(
                token == 'Test Access Token' || (String.isNotBlank(token) && token.replace('*', '') == ''),
                'Access token should match configured value or be masked by the installed package context'
            );
        }
    }

    @isTest
    static void testGetAccessTokenMissingThrows() {
        Test.startTest();
        Convox_Encryption_Key__c setting = Convox_Encryption_Key__c.getOrgDefaults();
        setting.Access_Token__c = null;
        upsert setting;
        try {
            ConvoxSettingsUtil.getAccessToken();
            Assert.fail('Expected missing access token exception');
        } catch (ConvoxSettingsUtil.ConvoxSettingsException e) {
            Assert.areEqual('Integration settings are incomplete. Open Convox Settings and save them again.', e.getMessage(), 'Error message should match');
        }
        Test.stopTest();
    }

    @isTest
    static void testGetSessionCookieValueAndFallback() {
        System.runAs(getSettingsAdmin()) {
        Test.startTest();
        ConvoxCustomConfig__c settings = [SELECT ConVox_URL__c FROM ConvoxCustomConfig__c LIMIT 1];
        ConvoxSettingsUtil.rememberOrgDefaultsForTests(settings.ConVox_URL__c, null, 'SESSIONID=abc123');
        String cookieValue = ConvoxSettingsUtil.getSessionCookie();
        Convox_Encryption_Key__c setting = Convox_Encryption_Key__c.getOrgDefaults();
        setting.Session_Cookie__c = null;
        upsert setting;
        String fallback = ConvoxSettingsUtil.getSessionCookie();
        Test.stopTest();

        Assert.areEqual('SESSIONID=abc123', cookieValue, 'Should return configured session cookie');
        Assert.areEqual('', fallback, 'Should return empty string when cookie is absent');
        }
    }

    @isTest
    static void testSimulatedPermissionAndExceptionPaths() {
        Test.startTest();
        try {
            ConvoxSettingsUtil.testSimulateNoConfigAccess = true;
            try {
                ConvoxSettingsUtil.getBaseUrl();
                Assert.fail('Expected base URL permission failure');
            } catch (ConvoxSettingsUtil.ConvoxSettingsException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected wrapped settings exception');
            }

            ConvoxSettingsUtil.testSimulateNoConfigAccess = false;
            ConvoxSettingsUtil.testSimulateNoTokenFieldAccess = true;
            try {
                ConvoxSettingsUtil.getAccessToken();
                Assert.fail('Expected token permission failure');
            } catch (ConvoxSettingsUtil.ConvoxSettingsException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected wrapped settings exception');
            }

            ConvoxSettingsUtil.testSimulateNoTokenFieldAccess = false;
            ConvoxSettingsUtil.testForceBaseUrlException = true;
            try {
                ConvoxSettingsUtil.getBaseUrl();
                Assert.fail('Expected forced base URL exception');
            } catch (ConvoxSettingsUtil.ConvoxSettingsException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected wrapped settings exception');
            }
            ConvoxSettingsUtil.testForceBaseUrlException = false;

            ConvoxSettingsUtil.testForceAccessTokenException = true;
            try {
                ConvoxSettingsUtil.getAccessToken();
                Assert.fail('Expected forced access token exception');
            } catch (ConvoxSettingsUtil.ConvoxSettingsException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected wrapped settings exception');
            }
            ConvoxSettingsUtil.testForceAccessTokenException = false;

            ConvoxSettingsUtil.testSimulateNoCookieFieldAccess = true;
            String deniedCookie = ConvoxSettingsUtil.getSessionCookie();
            Assert.areEqual('', deniedCookie, 'Session cookie should be empty when field access is denied');

            ConvoxSettingsUtil.testSimulateNoCookieFieldAccess = false;
            ConvoxSettingsUtil.testForceSessionCookieException = true;
            String erroredCookie = ConvoxSettingsUtil.getSessionCookie();
            Assert.areEqual('', erroredCookie, 'Session cookie should be empty when exception path is hit');
        } finally {
            ConvoxSettingsUtil.testSimulateNoConfigAccess = false;
            ConvoxSettingsUtil.testSimulateNoTokenFieldAccess = false;
            ConvoxSettingsUtil.testSimulateNoCookieFieldAccess = false;
            ConvoxSettingsUtil.testForceSessionCookieException = false;
            ConvoxSettingsUtil.testForceBaseUrlException = false;
            ConvoxSettingsUtil.testForceAccessTokenException = false;
        }
        Test.stopTest();
    }

    @isTest
    static void testApplyCtiHeadersUsesSavedSettings() {
        System.runAs(getSettingsAdmin()) {
            ConvoxSettingsUtil.rememberOrgDefaultsForTests('https://test.convox.com', 'Test Access Token', null);
            Test.startTest();
            HttpRequest req = new HttpRequest();
            ConvoxSettingsUtil.applyCtiHeaders(req);
            Test.stopTest();
            Assert.areEqual('application/json', req.getHeader('Content-Type'), 'Content-Type should be set');
            Assert.isTrue(String.isNotBlank(req.getHeader('Access-Token')), 'Access-Token should come from Settings');
        }
    }
}
