@IsTest
private class ConvoxSalesforceLogoutServiceTest {
    @TestSetup
    static void setupData() {
        insert new ConvoxCustomConfig__c(
            Name = 'Logout Config',
            ConVox_URL__c = 'https://test.convox.example'
        );
        ConvoxSettingsUtil.rememberOrgDefaultsForTests('https://test.convox.example', 'test-access-token', null);
        Convox_User__c agent = new Convox_User__c(
            Name = 'Logout Agent',
            Convox_User_Id__c = 'logout-agent',
            Convox_Password__c = PasswordEncryptionUtil.encryptPassword('Test@123'),
            Salesforce_User__c = UserInfo.getUserId()
        );
        insert agent;
        insert new Convox_User_Session__c(
            Name = 'Logout Session',
            Convox_User_name__c = agent.Id,
            Is_logged_in__c = true,
            login_time__c = System.now(),
            Agent_Status__c = 'IDLE'
        );
    }

    @IsTest
    static void salesforceLogoutLogsOutOnlyMappedConvoxAgent() {
        Test.setMock(HttpCalloutMock.class, new LogoutSuccessMock());
        LogoutEventStream logoutEvent = (LogoutEventStream)JSON.deserialize(
            '{"UserId":"' + UserInfo.getUserId() + '"}',
            LogoutEventStream.class
        );

        Test.startTest();
        ConvoxSalesforceLogoutService.handleLogoutEvents(new List<LogoutEventStream>{ logoutEvent });
        Test.stopTest();

        Assert.areEqual(0, [SELECT COUNT() FROM Convox_User_Session__c WHERE Is_logged_in__c = true]);
        Assert.areEqual(1, [SELECT COUNT() FROM Convox_User_Session_History__c WHERE Is_logged_in__c = false]);
    }

    @IsTest
    static void failedRemoteLogoutPreservesSession() {
        Test.setMock(HttpCalloutMock.class, new LogoutFailureMock());

        Test.startTest();
        System.enqueueJob(new ConvoxSalesforceLogoutService(new Set<Id>{ UserInfo.getUserId() }));
        Test.stopTest();

        Assert.areEqual(1, [SELECT COUNT() FROM Convox_User_Session__c WHERE Is_logged_in__c = true]);
        Assert.areEqual(0, [SELECT COUNT() FROM Convox_User_Session_History__c]);
    }

    @IsTest
    static void emptyEventsDoNothing() {
        Test.startTest();
        ConvoxSalesforceLogoutService.handleLogoutEvents(null);
        ConvoxSalesforceLogoutService.handleLogoutEvents(new List<LogoutEventStream>());
        System.enqueueJob(new ConvoxSalesforceLogoutService(new Set<Id>()));
        Test.stopTest();
        Assert.areEqual(1, [SELECT COUNT() FROM Convox_User_Session__c]);
    }

    @IsTest
    static void logoutEventTriggerIsCovered() {
        Test.startTest();
        Database.SaveResult publishResult = EventBus.publish(new LogoutEventStream());
        Test.stopTest();

        Assert.isTrue(publishResult.isSuccess(), 'The standard logout event should be publishable in a test.');
    }

    private class LogoutSuccessMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            Map<String, Object> body = (Map<String, Object>)JSON.deserializeUntyped(request.getBody());
            Assert.areEqual('LOGOUTUSER', body.get('action'));
            Assert.areEqual('logout-agent', body.get('userid'));
            HttpResponse response = new HttpResponse();
            response.setStatusCode(200);
            response.setBody('{"STATUS":"LO000","MESSAGE":"Success"}');
            return response;
        }
    }

    private class LogoutFailureMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(500);
            response.setBody('{"STATUS":"LO500"}');
            return response;
        }
    }
}