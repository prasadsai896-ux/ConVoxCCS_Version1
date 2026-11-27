@IsTest
private class ConvoxLiveAgentControllerTest {
    private class LiveMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(200);
            String body = request.getBody() == null ? '' : request.getBody();
            if (body.contains('LISTLIVEAGENTS')) {
                response.setBody('{"STATUS":"LA000","MESSAGE":"Live agents.","summary":{"totalAgents":2,"login":2,"idle":2},"agents":[{"agentId":"prasadsai896","agentName":"prasadsai896","mode":"processmode","status":"IDLE","reason":"FIRSTLOGIN","duration":"00:02:25","process":"MaskHist","extension":"1002","phone":"9876543210","queue":"1-WEBRTC_P","totalCalls":2,"loggedIn":true},{"agentId":"cloud","agentName":"cloud","status":"IDLE","loggedIn":true,"phone":"9000000000"}]}');
            } else {
                response.setBody('{"STATUS":"SUCCESS"}');
            }
            return response;
        }
    }

    private static void mapCurrentUser() {
        insert new ConvoxCustomConfig__c(Name = 'Live', ConVox_URL__c = 'https://example.test');
        ConvoxSettingsUtil.rememberOrgDefaultsForTests('https://example.test', 'secret', null);
        Convox_User__c agent = new Convox_User__c(
            Name = 'Live Agent', Convox_User_Id__c = 'prasadsai896', Convox_Password__c = 'test-password',
            salesforce_user__c = UserInfo.getUserId(), Active__c = true
        );
        insert agent;
        insert new Convox_User_Session__c(
            Name = 'LIVE-SESSION', Convox_User_name__c = agent.Id, Is_logged_in__c = true,
            Call_Credential__c = PasswordEncryptionUtil.encryptPassword('token-part')
        );
    }

    @IsTest static void returnsMaskedLiveAgents() {
        mapCurrentUser();
        insert new Process__c(
            Name = 'MaskHist', convox_Process_Name__c = 'MaskHist', Process_Type__c = 'manual',
            Process_Description__c = 'Masking test', List_Selection__c = 'Serial', Number_Masking__c = true
        );
        Test.setMock(HttpCalloutMock.class, new LiveMock());
        Test.startTest();
        Map<String, Object> result = ConvoxLiveAgentController.getLiveAgents();
        Test.stopTest();
        Assert.areEqual(true, result.get('ok'));
        List<Object> agents = (List<Object>) result.get('agents');
        Assert.areEqual(1, agents.size());
        Assert.areEqual('prasadsai896', ((Map<String, Object>) agents[0]).get('agentId'));
        Assert.areEqual('98XXXX3210', ((Map<String, Object>) agents[0]).get('phone'));
        Assert.areEqual(1, ((Map<String, Object>) result.get('summary')).get('totalAgents'));
    }

    @IsTest static void asksForLoginWhenSessionIsMissing() {
        insert new Convox_User__c(
            Name = 'Offline Agent', Convox_User_Id__c = 'offline-agent', Convox_Password__c = 'test-password',
            salesforce_user__c = UserInfo.getUserId(), Active__c = true
        );
        Test.startTest();
        Map<String, Object> result = ConvoxLiveAgentController.getLiveAgents();
        Test.stopTest();
        Assert.areEqual(false, result.get('ok'));
        Assert.isTrue(String.valueOf(result.get('message')).contains('Log in to ConVoxCTI'));
    }
}