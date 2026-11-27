@IsTest
private class ConvoxSetupDiagnosticsControllerTest {
    private class HealthMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            Assert.areEqual('HEAD', request.getMethod());
            Assert.areEqual('https://example.test', request.getEndpoint());
            HttpResponse response = new HttpResponse();
            response.setStatusCode(200);
            return response;
        }
    }
    @IsTest
    static void checks() {
        insert new ConvoxCustomConfig__c(
            Name = 'Setup',
            ConVox_URL__c = 'https://example.test'
        );
        ConvoxSettingsUtil.rememberOrgDefaultsForTests('https://example.test', 'secret', null);

        Test.startTest();
        ConvoxSetupDiagnosticsController.Result result = ConvoxSetupDiagnosticsController.runChecks();
        Test.stopTest();

        Assert.isTrue(result.settingsConfigured, 'The inserted ConVox URL must be detected.');
        Assert.isTrue(result.tokenConfigured, 'The inserted access token must be detected.');
        Assert.areEqual(0, result.synchronizedCallCount, 'No synchronized Tasks were created.');
    }

    @IsTest static void connectionHealth() {
        insert new ConvoxCustomConfig__c(Name='Health', ConVox_URL__c='https://example.test');
        ConvoxSettingsUtil.rememberOrgDefaultsForTests('https://example.test', 'secret', null);
        Test.setMock(HttpCalloutMock.class, new HealthMock());
        Test.startTest();
        ConvoxSetupDiagnosticsController.ConnectionResult result = ConvoxSetupDiagnosticsController.testConnection();
        Test.stopTest();
        Assert.isTrue(result.success);
        Assert.areEqual(200, result.statusCode);
        Assert.areEqual('example.test', result.host);
    }

    @IsTest static void operationalLogsAreSanitizedAndCombined() {
        Convox_User__c agent = new Convox_User__c(Name='Log Agent', Convox_User_Id__c='LOG-A1',
            Convox_Password__c='test-password', salesforce_user__c=UserInfo.getUserId());
        insert agent;
        insert new Convox_User_Session_History__c(Name='Status log', Convox_User_name__c=agent.Id,
            Agent_Status__c='BREAK', Agent_Status_Reason__c='Tea',
            Convox_Call_Hit_Reference_No__c='LOG-REF-1', Convox_Last_Updated_Time__c=System.now(), Is_logged_in__c=true);
        insert new Task(Subject='Inbound call', Status='Completed', Priority='Normal',
            Convox_Call_Reference__c='LOG-REF-1', Convox_Call_Start_Time__c=System.now());
        Test.startTest();
        List<Map<String, Object>> logs = ConvoxSetupDiagnosticsController.getOperationalLogs();
        Test.stopTest();
        Assert.areEqual(2, logs.size());
        Assert.isTrue(new Set<String>{'Agent Status Sync','Incoming Call & Task'}.contains((String) logs[0].get('module')));
        Assert.isFalse(JSON.serialize(logs).contains('test-password'));
    }
}