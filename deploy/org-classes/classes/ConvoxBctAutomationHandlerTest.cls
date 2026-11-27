@IsTest
private class ConvoxBctAutomationHandlerTest {
    private static Integer mockCalls = 0;
    private static String mockLastPhone;
    @TestSetup
    static void setup() {
        insert new ConvoxCustomConfig__c(
            Name = 'BCT Automation', ConVox_URL__c = 'https://convox.example'
        );
    }

    @IsTest
    static void sendsOnceWhenValueCrossesBelowThreshold() {
        configure(false, 'AnnualRevenue', 'Less Than', 500, 'Phone');
        Account account = new Account(Name = 'Threshold test', AnnualRevenue = 700, Phone = '+91 88859 12145');
        insert account;

        mockCalls = 0;
        Test.setMock(HttpCalloutMock.class, new RecordingMock());
        ConvoxSettingsUtil.testAccessToken = 'secret';
        Test.startTest();
        account.AnnualRevenue = 499;
        update account;
        account.AnnualRevenue = 400;
        update account;
        Test.stopTest();

        Assert.areEqual(1, mockCalls, 'Only the threshold crossing should send BCT.');
        Assert.areEqual('8885912145', mockLastPhone);
    }

    @IsTest
    static void doesNotSendWhenConditionIsNotMet() {
        configure(false, 'AnnualRevenue', 'Less Than', 500, 'Phone');
        Account account = new Account(Name = 'No threshold', AnnualRevenue = 700, Phone = '8885912145');
        insert account;
        mockCalls = 0;
        Test.setMock(HttpCalloutMock.class, new RecordingMock());
        ConvoxSettingsUtil.testAccessToken = 'secret';
        Test.startTest();
        account.AnnualRevenue = 600;
        update account;
        Test.stopTest();
        Assert.areEqual(0, mockCalls);
    }

    @IsTest
    static void optionallySendsForNewQualifyingAccount() {
        configure(true, 'AnnualRevenue', 'Less Or Equal', 500, 'Phone');
        mockCalls = 0;
        Test.setMock(HttpCalloutMock.class, new RecordingMock());
        ConvoxSettingsUtil.testAccessToken = 'secret';
        Test.startTest();
        insert new Account(Name = 'New low balance', AnnualRevenue = 500, Phone = '8885912145');
        Test.stopTest();
        Assert.areEqual(1, mockCalls);
    }

    @IsTest
    static void ignoresInvalidFieldAndMissingPhone() {
        ConvoxBctAutomationHandler.testRules = new List<ConvoxBctAutomationHandler.RuleConfig>{
            new ConvoxBctAutomationHandler.RuleConfig(
                'Invalid', 'Not_A_Field__c', 'Less Than', 500, 'Phone', 'MSG-1', 'CLIENT-1', true
            ),
            new ConvoxBctAutomationHandler.RuleConfig(
                'NoPhone', 'AnnualRevenue', 'Less Than', 500, 'Phone', 'MSG-1', 'CLIENT-1', true
            )
        };
        mockCalls = 0;
        Test.setMock(HttpCalloutMock.class, new RecordingMock());
        Test.startTest();
        insert new Account(Name = 'No phone', AnnualRevenue = 100);
        Test.stopTest();
        Assert.areEqual(0, mockCalls);
    }

    private static void configure(
        Boolean fireOnCreate, String amountField, String operatorName, Decimal threshold, String phoneFields
    ) {
        ConvoxBctAutomationHandler.testRules = new List<ConvoxBctAutomationHandler.RuleConfig>{
            new ConvoxBctAutomationHandler.RuleConfig(
                'GBG_Wallet', amountField, operatorName, threshold, phoneFields,
                'MSG-APPROVED', 'CLIENT-GBG', fireOnCreate
            )
        };
    }

    private class RecordingMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            mockCalls++;
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(request.getBody());
            mockLastPhone = String.valueOf(body.get('mobileNumber'));
            Assert.areEqual('MSG-APPROVED', body.get('messageId'));
            Assert.areEqual('CLIENT-GBG', body.get('clientId'));
            HttpResponse response = new HttpResponse();
            response.setStatusCode(202);
            response.setBody('{"status":"accepted"}');
            return response;
        }
    }
}