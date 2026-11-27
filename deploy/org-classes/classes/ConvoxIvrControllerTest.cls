@IsTest
private class ConvoxIvrControllerTest {
    private class Accepted implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            Assert.isTrue(request.getEndpoint().endsWith('/ConVoxCCS/rest/sfdc/api/v1/CTIConfig'));
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(request.getBody());
            String action = String.valueOf(body.get('action'));
            HttpResponse response = new HttpResponse();
            response.setStatusCode(200);
            if (action == 'LISTIVR') response.setBody('{"STATUS":"IV000","ivrs":[]}');
            else if (action == 'LISTIVRFILES') response.setBody('{"STATUS":"IV000","files":[]}');
            else {
                Assert.areEqual('ADDIVR', action);
                Assert.areEqual('Welcome', body.get('ivr_name'));
                response.setBody('{"STATUS":"IV000","MESSAGE":"IVR added","ivrId":4}');
            }
            return response;
        }
    }

    @IsTest
    static void saveSendsANormalIvr() {
        insert new ConvoxCustomConfig__c(
            Name = 'IVR', ConVox_URL__c = 'https://convox.example'
        );
        ConvoxSettingsUtil.testAccessToken = 'secret';
        Test.setMock(HttpCalloutMock.class, new Accepted());
        Test.startTest();
        String result = ConvoxIvrController.saveIvr('{"name":"Welcome","description":"Main","voiceFile":1,"secondsToWait":5,"maxAttempts":2,"options":[{"option_key":"1","destination":"Sales"}]}');
        ConvoxIvrController.listIvrs();
        ConvoxIvrController.listFiles();
        Test.stopTest();
        Assert.isTrue(result.contains('IV000'));
    }

    private class Deleted implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(request.getBody());
            String action = String.valueOf(body.get('action'));
            Assert.isTrue(action == 'EDITIVR' || action == 'DELETEIVR');
            HttpResponse response = new HttpResponse();
            response.setStatusCode(200);
            response.setBody(action == 'DELETEIVR'
                ? '{"STATUS":"IV000","MESSAGE":"IVR deleted"}'
                : '{"STATUS":"IV000","MESSAGE":"IVR updated"}');
            return response;
        }
    }

    private class Rejected implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(400);
            response.setBody('{"STATUS":"IV001","MESSAGE":"IVR name is required and must be 30 characters or less."}');
            return response;
        }
    }

    @IsTest
    static void anExistingIvrCanBeUpdatedAndDeleted() {
        insert new ConvoxCustomConfig__c(Name = 'IVR2', ConVox_URL__c = 'https://convox.example');
        ConvoxSettingsUtil.testAccessToken = 'secret';
        Test.setMock(HttpCalloutMock.class, new Deleted());
        Test.startTest();
        String updated = ConvoxIvrController.saveIvr('{"ivrId":4,"name":"Welcome","description":"Main","voiceFile":0,"secondsToWait":5,"maxAttempts":2,"options":[]}');
        Assert.isTrue(updated.contains('IV000'));
        String removed = ConvoxIvrController.deleteIvr(4);
        Test.stopTest();
        Assert.isTrue(removed.contains('deleted'));
    }

    @IsTest
    static void aRejectedIvrShowsTheServerMessage() {
        insert new ConvoxCustomConfig__c(Name = 'IVR3', ConVox_URL__c = 'https://convox.example');
        ConvoxSettingsUtil.testAccessToken = 'secret';
        Test.setMock(HttpCalloutMock.class, new Rejected());
        Test.startTest();
        try {
            ConvoxIvrController.saveIvr('{"name":"","description":"","voiceFile":0,"secondsToWait":5,"maxAttempts":1,"options":[]}');
            Assert.fail('A rejected IVR should raise an error');
        } catch (AuraHandledException expected) {
            Assert.isNotNull(expected);
        }
        Test.stopTest();
    }
}