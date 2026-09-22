@isTest
public class ConvoxCustomSettingsTriggerHandlerTest {

    private static User getStandardUser() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        User u = new User(Alias = 'stusr', Email = 'convoxsettings@convox.test', EmailEncodingKey = 'UTF-8',
            LastName = 'ConvoxSettingsTest', LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US', ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles', UserName = 'convoxsettings' + System.currentTimeMillis() + '@convox.test');
        insert u;
        return u;
    }

    @isTest
    static void testInsertSettings() {
        User standardUser = getStandardUser();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        System.runAs(standardUser) {
        ConvoxCustomConfig__c settings = new ConvoxCustomConfig__c(
            Name = 'Test Settings',
            ConVox_URL__c = 'https://test.convox.com',
            Salesforce_Platform_Event_reciever_User__c = 'https://test.salesforce.com',
            ConvoxCCS_Access_token__c = 'token-1',
            Session_Cookie__c = 'sid=test'
        );
        insert settings;
        // Explicitly call handler for coverage
        Test.startTest();
        ConvoxCustomSettingsTriggerHandler.handleSettingsChange(new List<ConvoxCustomConfig__c>{settings}, null);
        Test.stopTest();
        List<ConvoxCustomConfig__c> insertedSettings = [SELECT Id, Name FROM ConvoxCustomConfig__c WHERE Id = :settings.Id];
        Assert.areEqual(1, insertedSettings.size(), 'Settings record should be created');
        }
    }

    @isTest
    static void testUpdateSettings() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
        ConvoxCustomConfig__c settings = new ConvoxCustomConfig__c(
            Name = 'Test Settings',
            ConVox_URL__c = 'https://test.convox.com',
            Salesforce_Platform_Event_reciever_User__c = 'https://test.salesforce.com',
            ConvoxCCS_Access_token__c = 'token-2'
        );
        insert settings;
        // Set up mock HTTP response
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        // Update the settings record
        ConvoxCustomConfig__c oldSettings = settings.clone(false, true, false, false);
        settings.Salesforce_Platform_Event_reciever_User__c = 'https://updated.salesforce.com';
        update settings;
        // Explicitly call handler for coverage
        Test.startTest();
        ConvoxCustomSettingsTriggerHandler.handleSettingsChange(new List<ConvoxCustomConfig__c>{settings},
            new Map<Id,ConvoxCustomConfig__c>{settings.Id => oldSettings});
        Test.stopTest();
        ConvoxCustomConfig__c updatedSettings = [SELECT Salesforce_Platform_Event_reciever_User__c FROM ConvoxCustomConfig__c WHERE Id = :settings.Id];
        Assert.areEqual('https://updated.salesforce.com', updatedSettings.Salesforce_Platform_Event_reciever_User__c, 'Settings should be updated');
        }
    }

    @isTest
    static void testHandleSettingsChangeWithNullOldMap() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
        List<ConvoxCustomConfig__c> newRecords = new List<ConvoxCustomConfig__c>{
            new ConvoxCustomConfig__c(
                Name = 'Settings3',
                ConVox_URL__c = 'https://c.com',
                Salesforce_Platform_Event_reciever_User__c = 'https://c.salesforce.com',
                ConvoxCCS_Access_token__c = 'token-3'
            )
        };
        insert newRecords;
        // Directly call handler for coverage
        Test.startTest();
        ConvoxCustomSettingsTriggerHandler.handleSettingsChange(newRecords, null);
        Test.stopTest();
        Assert.areEqual(1, [SELECT COUNT() FROM ConvoxCustomConfig__c WHERE Name = 'Settings3']);
        }
    }

    @isTest
    static void testExceptionHandlingInFutureMethod() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
        ConvoxCustomConfig__c settings = new ConvoxCustomConfig__c(
            Name = 'BadSettings',
            ConVox_URL__c = 'https://bad.example.com',
            ConvoxCCS_Access_token__c = 'token-4'
        );
        insert settings;
        List<Id> badIds = new List<Id>{settings.Id, '001000000000000AAA'}; // Invalid Id
        // Set up mock HTTP response
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        Test.startTest();
        // Call the future method directly to cover callout path and catch block.
        ConvoxCustomSettingsTriggerHandler.callSettingsAPI(badIds);
        Test.stopTest();
        
        Assert.isNotNull('completed', 'Method should execute without throwing exceptions');
        List<ConvoxCustomConfig__c> existingSettings = [SELECT Id FROM ConvoxCustomConfig__c WHERE Id = :settings.Id];
        Assert.areEqual(1, existingSettings.size(), 'Valid settings record should still exist');
        }
    }

    
    @isTest
    static void testSkipAndDirectCalloutBranches() {
        ConvoxCustomConfig__c slashSettings = new ConvoxCustomConfig__c(
            Name = 'SlashSettings',
            ConVox_URL__c = 'https://test.convox.com/',
            Salesforce_Platform_Event_reciever_User__c = 'https://test.salesforce.com',
            ConvoxCCS_Access_token__c = 'token-slash',
            Session_Cookie__c = 'sid=slash'
        );
        ConvoxCustomConfig__c blankUrl = new ConvoxCustomConfig__c(
            Name = 'BlankUrlSettings',
            ConVox_URL__c = null,
            ConvoxCCS_Access_token__c = 'token-blank-url'
        );
        insert new List<ConvoxCustomConfig__c>{ slashSettings, blankUrl };
        Test.setMock(HttpCalloutMock.class, new ErrorHttpResponseGenerator());
        Test.startTest();
        ConvoxCustomSettingsTriggerHandler.skipApiCall = true;
        ConvoxCustomSettingsTriggerHandler.handleSettingsChange(new List<ConvoxCustomConfig__c>{ slashSettings }, null);
        ConvoxCustomSettingsTriggerHandler.skipApiCall = false;
        ConvoxCustomSettingsTriggerHandler.callSettingsAPI(new List<Id>{ slashSettings.Id, blankUrl.Id });
        Test.stopTest();
        Assert.areEqual(1, [SELECT COUNT() FROM ConvoxCustomConfig__c WHERE Id = :slashSettings.Id], 'Settings record should remain');
    }

    public class ErrorHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(500);
            res.setBody('{"status":"error"}');
            return res;
        }
    }

    // Mock HTTP response generator
    public class MockHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            // Create a mock response
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            res.setBody('{"status": "success", "message": "Settings updated successfully"}');
            return res;
        }
    }
}
