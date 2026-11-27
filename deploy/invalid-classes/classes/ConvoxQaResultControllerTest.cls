@IsTest
private class ConvoxQaResultControllerTest {
    @IsTest
    static void findsSummaryByCallReferenceAfterTaskRelink() {
        Task original = new Task(Subject='Original call', Status='Completed', Priority='Normal');
        Task current = new Task(Subject='Relinked call', Status='Completed', Priority='Normal', Convox_Call_Reference__c='RELINK-QA');
        Task unrelated = new Task(Subject='Unrelated call', Status='Completed', Priority='Normal');
        insert new List<Task>{original, current, unrelated};
        insert new Convox_QA_Result__c(Call_Reference__c='RELINK-QA', Task_Record_Id__c=String.valueOf(original.Id), QA_Call_Summary__c='Saved quality review');
        Assert.areEqual('Saved quality review', ConvoxQaResultController.getLatestForTask(current.Id).qaCallSummary);
        Assert.areEqual(null, ConvoxQaResultController.getLatestForTask(unrelated.Id).qaCallSummary, 'A blank reference must not match another call.');
    }

    @IsTest
    static void returnsCompleteLatestResultForTask() {
        Task callTask = new Task(
            Subject = 'Outbound call',
            Status = 'Completed',
            Priority = 'Normal',
            ActivityDate = Date.today()
        );
        insert callTask;
        String completeSummary = 'Quality_score: 28.0\n';
        for (Integer index = 0; index < 50; index++) completeSummary += 'complete transcript segment ' + index + '\n';
        insert new Convox_QA_Result__c(
            Call_Reference__c = 'VIEWER-REF',
            Task_Record_Id__c = String.valueOf(callTask.Id),
            QA_Call_Summary__c = completeSummary
        );

        Test.startTest();
        ConvoxQaResultController.QAResultView result = ConvoxQaResultController.getLatestForTask(callTask.Id);
        Test.stopTest();

        Assert.areEqual('VIEWER-REF', result.callReference);
        Assert.areEqual(callTask.Id, result.taskId);
        Assert.areEqual('Outbound call', result.subject);
        Assert.areEqual('Completed', result.status);
        String normalizedResult = result.qaCallSummary.replace('\r\n', '\n');
        Assert.areEqual(
            completeSummary.trim().length(),
            normalizedResult.length(),
            'The viewer must return the complete Long Text Area value.'
        );
        Assert.isTrue(normalizedResult.startsWith('Quality_score: 28.0'));
        Assert.isTrue(normalizedResult.contains('complete transcript segment 49'));
        Assert.isTrue(normalizedResult.length() > 255);
    }

    @IsTest
    static void returnsNullWhenTaskHasNoResult() {
        Task callTask = new Task(
            Subject = 'Call without QA',
            Status = 'Not Started',
            Priority = 'Normal',
            ActivityDate = Date.today()
        );
        insert callTask;
        ConvoxQaResultController.QAResultView result = ConvoxQaResultController.getLatestForTask(callTask.Id);
        Assert.areEqual(callTask.Id, result.taskId);
        Assert.areEqual('Call without QA', result.subject);
        Assert.areEqual(null, result.qaCallSummary);
        Assert.areEqual(null, ConvoxQaResultController.getLatestForTask(null));
    }

    @IsTest
    static void proxiesRecordingFromConfiguredConvoxHost() {
        insert new ConvoxCustomConfig__c(Name = 'Playback', ConVox_URL__c = 'https://voice.example.com');
        Task callTask = new Task(
            Subject = 'Call with recording',
            Status = 'Completed',
            Priority = 'Normal',
            Convox_Recording_URL__c = 'https://voice.example.com/calls/sample.WAV'
        );
        insert callTask;
        Test.setMock(HttpCalloutMock.class, new RecordingMock());

        Test.startTest();
        ConvoxQaResultController.RecordingAudioView audio = ConvoxQaResultController.getRecordingAudio(callTask.Id);
        Test.stopTest();

        Assert.areEqual('audio/wav', audio.mimeType);
        Assert.areEqual('sample.WAV', audio.fileName);
        Assert.areEqual(EncodingUtil.base64Encode(Blob.valueOf('audio-bytes')), audio.base64Data);
    }

    @IsTest
    static void playsWavWhenStoredMp3IsMissing() {
        insert new ConvoxCustomConfig__c(Name = 'Playback Wav', ConVox_URL__c = 'https://voice.example.com');
        Task callTask = new Task(
            Subject = 'Call with wav recording',
            Status = 'Completed',
            Priority = 'Normal',
            Convox_Recording_URL__c = 'https://voice.example.com/calls/sample.mp3'
        );
        insert callTask;
        Test.setMock(HttpCalloutMock.class, new MissingMp3Mock());

        Test.startTest();
        ConvoxQaResultController.RecordingAudioView audio = ConvoxQaResultController.getRecordingAudio(callTask.Id);
        Test.stopTest();

        Assert.areEqual('audio/wav', audio.mimeType);
        Assert.areEqual('sample.wav', audio.fileName);
    }

    @IsTest
    static void rejectsRecordingFromAnotherHost() {
        insert new ConvoxCustomConfig__c(Name = 'Playback', ConVox_URL__c = 'https://voice.example.com');
        Task callTask = new Task(
            Subject = 'Unsafe recording',
            Status = 'Completed',
            Priority = 'Normal',
            Convox_Recording_URL__c = 'https://other.example.com/calls/sample.wav'
        );
        insert callTask;
        Boolean rejected = false;
        try {
            ConvoxQaResultController.getRecordingAudio(callTask.Id);
        } catch (AuraHandledException expected) {
            rejected = true;
        }
        Assert.isTrue(rejected, 'A recording from a host other than the configured ConVox host must be rejected.');
    }

    private class MissingMp3Mock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            if (request.getEndpoint().endsWith('.mp3')) {
                response.setStatusCode(404);
                response.setBody('missing');
                return response;
            }
            response.setStatusCode(200);
            response.setHeader('Content-Type', 'audio/wav');
            response.setBodyAsBlob(Blob.valueOf('wav-bytes'));
            return response;
        }
    }

    private class RecordingMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            Assert.areEqual('https://voice.example.com/calls/sample.WAV', request.getEndpoint());
            HttpResponse response = new HttpResponse();
            response.setStatusCode(200);
            response.setHeader('Content-Type', 'audio/wav');
            response.setBodyAsBlob(Blob.valueOf('audio-bytes'));
            return response;
        }
    }
}