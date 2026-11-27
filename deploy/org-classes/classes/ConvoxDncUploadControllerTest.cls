@IsTest
private class ConvoxDncUploadControllerTest {
    private static Integer serverFailureCalls = 0;
    private static Integer timeoutCalls = 0;
    private class ServerFailure implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            // configureDnc() inserts a Process__c, whose @future ADDPROCESS sync also reaches this mock
            // at Test.stopTest(). Only the DNC upload is under test here.
            if (!request.getEndpoint().endsWith('/dnc_upload_v2')) {
                HttpResponse other = new HttpResponse();
                other.setStatusCode(200);
                other.setBody('{}');
                return other;
            }
            serverFailureCalls++;
            Assert.areEqual('test-dnc-token', request.getHeader('Access-Token'));
            String expectedCookie = ConvoxSettingsUtil.getSessionCookie();
            Assert.areEqual(String.isBlank(expectedCookie) ? null : expectedCookie, request.getHeader('Cookie'));
            HttpResponse response = new HttpResponse();
            response.setStatusCode(500);
            response.setHeader('Content-Type', 'text/html');
            response.setBody('<html>Server error</html>');
            return response;
        }
    }
    private class TimedOut implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) { timeoutCalls++; throw new CalloutException('Read timed out'); }
    }
    private static void configureDnc() {
        insert new ConvoxCustomConfig__c(Name='DNC diagnostics', ConVox_URL__c='https://voice.example.com');
        ConvoxSettingsUtil.testAccessToken='test-dnc-token';
        insert new Process__c(Name='DNCDIAG', Process_Type__c='manual', Process_Description__c='DNC',
            List_Selection__c='Serial', convox_Process_Name__c='DNCDIAG');
    }
    @IsTest static void serverErrorReturnsSafeRequestDetailsAndKeepsRecord() {
        configureDnc();
        Test.setMock(HttpCalloutMock.class, new ServerFailure());
        Test.startTest();
        ConvoxDncUploadController.DncSave saved = ConvoxDncUploadController.addNumbers('DNCDIAG', '8885912145');
        Assert.areEqual(1, serverFailureCalls, saved.notice + ' Details: ' + saved.diagnostics);
        Assert.areEqual('No', saved.rows[0].sentLabel);
        Assert.isTrue(saved.notice.contains('HTTP 500'), saved.notice + ' Details: ' + saved.diagnostics);
        Assert.isTrue(saved.diagnostics.contains('https://voice.example.com/ConVoxCCS/rest/sfdc/api/v1/dnc_upload_v2'));
        Assert.isTrue(saved.diagnostics.contains('Cookie included: ' + String.valueOf(String.isNotBlank(ConvoxSettingsUtil.getSessionCookie()))));
        Assert.isTrue(saved.diagnostics.contains('text/html'));
        Assert.isFalse(saved.diagnostics.contains('test-dnc-token'));
        Assert.isFalse(saved.diagnostics.contains('test-session'));
        Test.stopTest();
    }
    @IsTest static void timeoutKeepsUnsentNumberAndExistingNumberOnFailedEdit() {
        configureDnc();
        Test.setMock(HttpCalloutMock.class, new TimedOut());
        Test.startTest();
        ConvoxDncUploadController.DncSave saved = ConvoxDncUploadController.addNumbers('DNCDIAG', '8885912145');
        Assert.areEqual(1, timeoutCalls, saved.diagnostics);
        Assert.areEqual('No', saved.rows[0].sentLabel);
        Assert.isTrue(saved.diagnostics.contains('No confirmed response'));
        ConvoxDncUploadController.DncSave edited = ConvoxDncUploadController.saveNumber(saved.rows[0].id, 'DNCDIAG', '8885912146', true);
        Assert.isTrue(edited.notice.contains('not changed'));
        Assert.areEqual('8885912145', edited.rows[0].mobile);
        Test.stopTest();
    }
    private class Accepted implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            Assert.isTrue(request.getEndpoint().endsWith('/ConVoxCCS/rest/sfdc/api/v1/dnc_upload_v2'));
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(request.getBody());
            Assert.areEqual('DNCUPLOAD', body.get('action'));
            Assert.isTrue(String.valueOf(body.get('batchid')).length() > 6);
            List<Object> rows = (List<Object>) body.get('data');
            Map<String, Object> row = (Map<String, Object>) rows[0];
            Assert.areEqual('8885912145', row.get('mobile'));
            Assert.areEqual('WEBRTC_P', row.get('processName'));
            Assert.areEqual('1', row.get('dncType'));
            Assert.areEqual('1', row.get('status'));
            HttpResponse response = new HttpResponse();
            response.setStatusCode(200);
            response.setBody('{"STATUS":"DU000","MESSAGE":"Data received successfully"}');
            return response;
        }
    }

    @IsTest
    static void uploadSendsTheSameApiAsTheWeb() {
        insert new ConvoxCustomConfig__c(
            Name = 'DNC', ConVox_URL__c = 'https://convox.example'
        );
        ConvoxSettingsUtil.testAccessToken = 'secret';
        Test.setMock(HttpCalloutMock.class, new Accepted());
        Test.startTest();
        Integer count = ConvoxDncUploadController.upload('WEBRTC_P', '88859 12145\nabc');
        Test.stopTest();
        Assert.areEqual(1, count);
    }

    private class AnySuccess implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(200);
            response.setBody('{"STATUS":"DU000","MESSAGE":"Data received successfully"}');
            return response;
        }
    }

    private class Rejected implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(200);
            response.setBody('{"STATUS":"DU003","MESSAGE":"Something went wrong, Please contact Administrator"}');
            return response;
        }
    }

    @IsTest
    static void setActiveSavesTheStatusWhenConVoxAccepts() {
        configureDnc();
        Process__c process = [SELECT Id FROM Process__c WHERE Name = 'DNCDIAG' LIMIT 1];
        Convox_DNC__c row = new Convox_DNC__c(Name = '8885912145', Process__c = process.Id, Active__c = true, Sent_To_ConVox__c = true);
        insert row;
        Test.setMock(HttpCalloutMock.class, new AnySuccess());
        Test.startTest();
        ConvoxDncUploadController.DncSave result = ConvoxDncUploadController.setActive(row.Id, false);
        Test.stopTest();
        Assert.isTrue(result.succeeded, result.notice);
        Assert.areEqual(false, [SELECT Active__c FROM Convox_DNC__c WHERE Id = :row.Id].Active__c);
        Assert.areEqual('Inactive', result.rows[0].activeLabel);
    }

    @IsTest
    static void setActiveKeepsTheStatusWhenConVoxRejects() {
        configureDnc();
        Process__c process = [SELECT Id FROM Process__c WHERE Name = 'DNCDIAG' LIMIT 1];
        Convox_DNC__c row = new Convox_DNC__c(Name = '8885912145', Process__c = process.Id, Active__c = true, Sent_To_ConVox__c = true);
        insert row;
        Test.setMock(HttpCalloutMock.class, new Rejected());
        Test.startTest();
        ConvoxDncUploadController.DncSave result = ConvoxDncUploadController.setActive(row.Id, false);
        Test.stopTest();
        Assert.isFalse(result.succeeded, 'A rejected change must not report success.');
        Assert.areEqual(true, [SELECT Active__c FROM Convox_DNC__c WHERE Id = :row.Id].Active__c);
        try {
            ConvoxDncUploadController.setActive(null, true);
            Assert.fail('A missing record must raise an error.');
        } catch (AuraHandledException expected) {
            Assert.isNotNull(expected);
        }
    }

    @IsTest
    static void uploadShowsTheServerMessage() {
        insert new ConvoxCustomConfig__c(
            Name = 'DNC reject', ConVox_URL__c = 'https://convox.example'
        );
        ConvoxSettingsUtil.testAccessToken = 'secret';
        Test.setMock(HttpCalloutMock.class, new Rejected());
        Test.startTest();
        try {
            ConvoxDncUploadController.upload('WEBRTC_P', '9502586032');
            Assert.fail('A rejected upload should be shown');
        } catch (AuraHandledException expected) {
            Assert.isNotNull(expected);
        }
        Test.stopTest();
    }

    @IsTest
    static void deleteNumberRemovesTheRowAfterConVoxAccepts() {
        insert new ConvoxCustomConfig__c(
            Name = 'DNC delete', ConVox_URL__c = 'https://convox.example'
        );
        ConvoxSettingsUtil.testAccessToken = 'secret';
        Process__c process = new Process__c(
            Name = 'WEBRTC_P',
            Process_Type__c = 'manual',
            Process_Description__c = 'DNC',
            List_Selection__c = 'Serial',
            convox_Process_Name__c = 'WEBRTC_P'
        );
        insert process;
        Convox_DNC__c row = new Convox_DNC__c(Name = '8885912145', Process__c = process.Id, Sent_To_ConVox__c = true);
        insert row;
        Test.startTest();
        Test.stopTest();
        Test.setMock(HttpCalloutMock.class, new AnySuccess());
        ConvoxDncUploadController.deleteNumber(row.Id);
        Assert.areEqual(0, [SELECT COUNT() FROM Convox_DNC__c WHERE Id = :row.Id]);
    }

    @IsTest
    static void uploadRequiresAValidMobile() {
        try {
            ConvoxDncUploadController.upload('WEBRTC_P', 'abc');
            Assert.fail('An invalid mobile should be rejected');
        } catch (AuraHandledException expected) {
            Assert.isNotNull(expected);
        }
    }

    @IsTest
    static void addNumbersStoresTheRowInSalesforce() {
        insert new ConvoxCustomConfig__c(
            Name = 'DNC save', ConVox_URL__c = 'https://convox.example'
        );
        ConvoxSettingsUtil.testAccessToken = 'secret';
        insert new Process__c(
            Name = 'WEBRTC_P',
            Process_Type__c = 'manual',
            Process_Description__c = 'DNC',
            List_Selection__c = 'Serial',
            convox_Process_Name__c = 'WEBRTC_P'
        );
        Test.setMock(HttpCalloutMock.class, new AnySuccess());
        Test.startTest();
        ConvoxDncUploadController.DncSave saved = ConvoxDncUploadController.addNumbers('WEBRTC_P', '8885912145');
        Test.stopTest();
        Assert.areEqual(1, [SELECT COUNT() FROM Convox_DNC__c WHERE Name = '8885912145']);
        Assert.areEqual(1, saved.rows.size());
        Assert.areEqual('Yes', saved.rows[0].saved);
        Assert.areEqual('Yes', saved.rows[0].sentLabel);
        Assert.areEqual(1, ConvoxDncUploadController.listNumbers().size());
        Id savedId = saved.rows[0].id;
        ConvoxDncUploadController.DncSave edited = ConvoxDncUploadController.saveNumber(savedId, 'WEBRTC_P', '8885912146', true);
        Assert.areEqual('8885912146', edited.rows[0].mobile);
        Assert.areEqual(0, [SELECT COUNT() FROM Convox_DNC__c WHERE Name = '8885912145']);
    }

    @IsTest
    static void addNumbersKeepsTheSalesforceRowWhenConVoxRejects() {
        insert new ConvoxCustomConfig__c(
            Name = 'DNC keep', ConVox_URL__c = 'https://convox.example'
        );
        ConvoxSettingsUtil.testAccessToken = 'secret';
        insert new Process__c(
            Name = 'WEBRTC_P',
            Process_Type__c = 'manual',
            Process_Description__c = 'DNC',
            List_Selection__c = 'Serial',
            convox_Process_Name__c = 'WEBRTC_P'
        );
        Test.setMock(HttpCalloutMock.class, new Rejected());
        Test.startTest();
        ConvoxDncUploadController.DncSave saved = ConvoxDncUploadController.addNumbers('WEBRTC_P', '9502586032');
        Test.stopTest();
        Assert.areEqual(1, saved.rows.size());
        Assert.areEqual('No', saved.rows[0].sentLabel);
        Assert.isTrue(saved.notice.contains('Salesforce'));
    }

    @IsTest
    static void addNumbersRequiresProcessAndMobile() {
        try {
            ConvoxDncUploadController.addNumbers('', '8885912145');
            Assert.fail('A process is required');
        } catch (AuraHandledException expected) {
            Assert.isNotNull(expected);
        }
        try {
            ConvoxDncUploadController.addNumbers('WEBRTC_P', 'abc');
            Assert.fail('A mobile number is required');
        } catch (AuraHandledException expected) {
            Assert.isNotNull(expected);
        }
        try {
            ConvoxDncUploadController.addNumbers('Missing', '8885912145');
            Assert.fail('An unknown process should be rejected');
        } catch (AuraHandledException expected) {
            Assert.isNotNull(expected);
        }
    }
}