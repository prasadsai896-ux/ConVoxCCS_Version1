@IsTest
private class ConvoxBctBlastListTest {
    @IsTest
    static void markingActiveDialsAndRemovesTheRowFromPending() {
        prepareCallout();
        Test.setMock(HttpCalloutMock.class, new Accepted());

        Test.startTest();
        insert new BCT_Blast__c(
            Name = 'Ravi', Mobile_Number__c = '8885912145', Active__c = true,
            Status__c = 'Pending', Message_ID__c = 'MSG-1', Client_ID__c = 'CLIENT-1'
        );
        Test.stopTest();

        BCT_Blast__c row = [SELECT Status__c, Active__c, Result__c FROM BCT_Blast__c LIMIT 1];
        Assert.areEqual('Dialed', row.Status__c);
        Assert.areEqual(false, row.Active__c);
        Assert.areEqual('Dialed', row.Result__c);
        Assert.areEqual(0, [SELECT COUNT() FROM BCT_Blast__c WHERE Status__c != 'Dialed']);
        Assert.areEqual(1, ConvoxBctBlastController.report().size());
        Assert.areEqual(0, ConvoxBctBlastController.pending().size());
    }

    @IsTest
    static void bulkActivateSkipsInvalidNumbersAndDialsTheRest() {
        prepareCallout();
        Test.setMock(HttpCalloutMock.class, new Accepted());
        BCT_Blast__c good = new BCT_Blast__c(Name = 'Good', Mobile_Number__c = '8885912145', Active__c = false,
            Status__c = 'Pending', Message_ID__c = 'MSG-1', Client_ID__c = 'CLIENT-1');
        BCT_Blast__c bad = new BCT_Blast__c(Name = 'Bad', Mobile_Number__c = '123', Active__c = false, Status__c = 'Pending');
        insert new List<BCT_Blast__c>{ good, bad };

        Test.startTest();
        Integer skipped = ConvoxBctBlastController.setActiveRows(new List<Id>{ good.Id, bad.Id }, true);
        Test.stopTest();

        Assert.areEqual(1, skipped, 'The row with an invalid number is skipped, not the whole batch.');
        Assert.areEqual('Dialed', [SELECT Status__c FROM BCT_Blast__c WHERE Id = :good.Id].Status__c);
        Assert.areEqual(false, [SELECT Active__c FROM BCT_Blast__c WHERE Id = :bad.Id].Active__c);
        Assert.areEqual(0, ConvoxBctBlastController.setActiveRows(new List<Id>(), true));
    }

    @IsTest
    static void bulkDeactivateLeavesRowsWaiting() {
        BCT_Blast__c row = new BCT_Blast__c(Name = 'Wait', Mobile_Number__c = '8885912145', Active__c = false, Status__c = 'Pending');
        insert row;
        Test.startTest();
        Integer skipped = ConvoxBctBlastController.setActiveRows(new List<Id>{ row.Id }, false);
        Test.stopTest();
        Assert.areEqual(0, skipped);
        BCT_Blast__c saved = [SELECT Active__c, Status__c FROM BCT_Blast__c WHERE Id = :row.Id];
        Assert.areEqual(false, saved.Active__c);
        Assert.areEqual('Pending', saved.Status__c);
    }

    @IsTest
    static void aSuccessBodyMovesTheRowToTheReport() {
        prepareCallout();
        Test.setMock(HttpCalloutMock.class, new SuccessBody());
        Test.startTest();
        insert new BCT_Blast__c(
            Name = 'Sai', Mobile_Number__c = '8885912145', Active__c = true,
            Status__c = 'Pending', Message_ID__c = '34566', Client_ID__c = 'ACC5666'
        );
        Test.stopTest();
        Assert.areEqual(0, ConvoxBctBlastController.pending().size());
        List<BCT_Blast__c> report = ConvoxBctBlastController.report();
        Assert.areEqual(1, report.size());
        Assert.areEqual('Dialed', report[0].Result__c);
        Assert.areEqual('8885912145', report[0].Mobile_Number__c);
    }

    @IsTest
    static void reportGivesEachDialItsOwnAnswer() {
        prepareCallout();
        insert new List<BCT_Blast__c>{
            new BCT_Blast__c(
                Name = 'First dial', Mobile_Number__c = '8885912145', Status__c = 'Dialed', Result__c = 'Dialed',
                Dialed_At__c = Datetime.newInstanceGmt(2026, 10, 19, 9, 27, 0)
            ),
            new BCT_Blast__c(
                Name = 'Second dial', Mobile_Number__c = '8885912145', Status__c = 'Dialed', Result__c = 'Dialed',
                Dialed_At__c = Datetime.newInstanceGmt(2026, 10, 19, 12, 27, 0)
            )
        };
        Test.startTest();
        Test.stopTest();
        Test.setMock(HttpCalloutMock.class, new TwoCalls());
        Map<String, String> byName = new Map<String, String>();
        for (BCT_Blast__c row : ConvoxBctBlastController.report()) byName.put(row.Name, row.Result__c);
        Assert.areEqual('Answered', byName.get('First dial'));
        Assert.areEqual('Not answered', byName.get('Second dial'));
    }

    @IsTest
    static void aRejectedBlastStaysOnThePendingList() {
        prepareCallout();
        Test.setMock(HttpCalloutMock.class, new Rejected());
        Test.startTest();
        Id savedId = ConvoxBctBlastController.savePending('Ravi', '88859 12145', false, 'MSG-1', 'CLIENT-1');
        ConvoxBctBlastController.setActive(savedId, true);
        Test.stopTest();
        BCT_Blast__c row = [SELECT Status__c, Active__c, Result__c FROM BCT_Blast__c WHERE Id = :savedId];
        Assert.areEqual('Pending', row.Status__c);
        Assert.areEqual(false, row.Active__c);
        Assert.isTrue(row.Result__c.contains('did not accept'));
        Assert.areEqual(1, ConvoxBctBlastController.pending().size());
    }

    @IsTest
    static void aRowWithoutAMessageStaysPending() {
        Test.startTest();
        insert new BCT_Blast__c(Name = 'No message', Mobile_Number__c = '8885912145', Active__c = true, Status__c = 'Pending');
        Test.stopTest();
        BCT_Blast__c row = [SELECT Status__c, Active__c, Result__c FROM BCT_Blast__c LIMIT 1];
        Assert.areEqual('Pending', row.Status__c);
        Assert.areEqual(false, row.Active__c);
        Assert.isTrue(row.Result__c.contains('Setup'));
    }

    @IsTest
    static void csvRowsAreAddedToTheWaitingList() {
        Integer added = ConvoxBctBlastController.importRows('[{"name":"Ravi","mobileNumber":"88859 12145","active":false},{"name":"","mobileNumber":"1"}]');
        Assert.areEqual(1, added);
        Assert.areEqual(1, ConvoxBctBlastController.pending().size());
    }

    @IsTest
    static void anInvalidMobileCannotBeSaved() {
        try {
            ConvoxBctBlastController.savePending('Ravi', 'abc', false, null, null);
            Assert.fail('An invalid mobile number should be rejected');
        } catch (AuraHandledException expected) {
            Assert.isNotNull(expected);
        }
        Assert.areEqual(0, [SELECT COUNT() FROM BCT_Blast__c]);
    }

    @IsTest
    static void aWaitingNumberCanBeEditedAndDeleted() {
        Id recordId = ConvoxBctBlastController.savePending('Ravi', '88859 12145', false, null, null);
        ConvoxBctBlastController.updatePending(recordId, 'Ravi Rao', '9999988888', false);
        BCT_Blast__c row = [SELECT Name, Mobile_Number__c FROM BCT_Blast__c WHERE Id = :recordId];
        Assert.areEqual('Ravi Rao', row.Name);
        Assert.areEqual('9999988888', row.Mobile_Number__c);
        ConvoxBctBlastController.deletePending(recordId);
        Assert.areEqual(0, [SELECT COUNT() FROM BCT_Blast__c]);
    }

    @IsTest
    static void saveRequiresANameAndMobile() {
        try {
            ConvoxBctBlastController.savePending('', '8885912145', false, null, null);
            Assert.fail('A blank name should be rejected');
        } catch (AuraHandledException expected) {
            Assert.isNotNull(expected);
        }
    }

    static void prepareCallout() {
        insert new ConvoxCustomConfig__c(
            Name = 'BCT', ConVox_URL__c = 'https://convox.example'
        );
        ConvoxSettingsUtil.testAccessToken = 'secret';
    }

    @IsTest
    static void aCalloutExceptionIsStoredOnTheRow() {
        prepareCallout();
        Test.setMock(HttpCalloutMock.class, new Broken());
        Test.startTest();
        insert new BCT_Blast__c(
            Name = 'Broken', Mobile_Number__c = '8885912145', Active__c = true,
            Status__c = 'Pending', Message_ID__c = 'MSG-1', Client_ID__c = 'CLIENT-1'
        );
        Test.stopTest();
        BCT_Blast__c failed = [SELECT Active__c, Result__c FROM BCT_Blast__c LIMIT 1];
        Assert.areEqual(false, failed.Active__c);
        Assert.isTrue(failed.Result__c.contains('failed'));
    }

    private class Broken implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            throw new CalloutException('down');
        }
    }

    private class Rejected implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(500);
            response.setBody('{"status":"failed"}');
            return response;
        }
    }

    private class SuccessBody implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(503);
            response.setBody('{"status":"SUCCESS"}');
            return response;
        }
    }

    private class TwoCalls implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            Long firstEpoch = Datetime.newInstanceGmt(2026, 10, 19, 9, 27, 0).getTime() / 1000;
            Long secondEpoch = Datetime.newInstanceGmt(2026, 10, 19, 12, 27, 0).getTime() / 1000;
            HttpResponse response = new HttpResponse();
            response.setStatusCode(200);
            response.setBody(
                '{"calls":[{"mobile":"8885912145","leadStatus":"ANSWERED","entryEpoch":' + firstEpoch +
                '},{"mobile":"8885912145","leadStatus":"NEW","entryEpoch":' + secondEpoch + '}]}'
            );
            return response;
        }
    }

    private class Accepted implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(202);
            response.setBody('{"status":"accepted"}');
            return response;
        }
    }
}