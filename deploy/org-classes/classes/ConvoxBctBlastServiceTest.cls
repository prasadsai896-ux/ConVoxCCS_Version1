@IsTest
private class ConvoxBctBlastServiceTest {
    @TestSetup static void setup() {
        insert new ConvoxCustomConfig__c(Name='BCT', ConVox_URL__c='https://convox.example');
    }
    @IsTest static void sendsExpectedRequest() {
        ConvoxSettingsUtil.testAccessToken = 'secret';
        Test.setMock(HttpCalloutMock.class, new Mock());
        Test.startTest();
        ConvoxBctBlastService.Result result = ConvoxBctBlastService.send('MSG-1', '8885912145', 'CLIENT-1');
        Test.stopTest();
        Assert.isTrue(result.success);
        Assert.areEqual(202, result.statusCode);
    }
    @IsTest static void validatesRequiredValues() {
        try { ConvoxBctBlastService.send(null, '1', '2'); Assert.fail('Expected validation error'); }
        catch (ConvoxBctBlastService.BctBlastException expected) { Assert.isTrue(expected.getMessage().contains('required')); }
    }
    private class Mock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            Assert.areEqual('https://convox.example/ConVoxCCS/rest/sfdc/api/v1/BCTBlast', req.getEndpoint());
            Assert.areEqual('secret', req.getHeader('Access-Token'));
            Assert.areEqual('SESSION=test', req.getHeader('Cookie'));
            Map<String,Object> body=(Map<String,Object>)JSON.deserializeUntyped(req.getBody());
            Assert.areEqual('MSG-1', body.get('messageId'));
            Assert.areEqual('8885912145', body.get('mobileNumber'));
            Assert.areEqual('CLIENT-1', body.get('clientId'));
            HttpResponse res=new HttpResponse(); res.setStatusCode(202); res.setBody('{"status":"accepted"}'); return res;
        }
    }
}