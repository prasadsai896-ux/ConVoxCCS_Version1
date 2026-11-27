public with sharing class ConvoxQaResultController {
    public class QAResultView {
        @AuraEnabled public Id resultId;
        @AuraEnabled public Id taskId;
        @AuraEnabled public String subject;
        @AuraEnabled public String status;
        @AuraEnabled public String priority;
        @AuraEnabled public Date activityDate;
        @AuraEnabled public Id whoId;
        @AuraEnabled public String whoName;
        @AuraEnabled public Id whatId;
        @AuraEnabled public String whatName;
        @AuraEnabled public String ownerName;
        @AuraEnabled public String callType;
        @AuraEnabled public String callDisposition;
        @AuraEnabled public Integer callDurationSeconds;
        @AuraEnabled public String comments;
        @AuraEnabled public String phoneNumber;
        @AuraEnabled public String processName;
        @AuraEnabled public String recordingUrl;
        @AuraEnabled public Datetime callStartTime;
        @AuraEnabled public Datetime callEndTime;
        @AuraEnabled public String callReference;
        @AuraEnabled public String agentId;
        @AuraEnabled public String queueName;
        @AuraEnabled public String didNumber;
        @AuraEnabled public String completedBy;
        @AuraEnabled public String callMode;
        @AuraEnabled public List<Map<String,String>> additionalCallDetails;
        @AuraEnabled public String qaCallSummary;
        @AuraEnabled public Datetime lastModifiedDate;
    }

    // Shown in order under "Additional call details"; each pair is a Task field and its label.
    private static final List<Schema.SObjectField> ADDITIONAL_DETAIL_FIELDS = new List<Schema.SObjectField>{
        Task.Convox_Agent_Status__c, Task.Convox_Status_Reason__c, Task.Convox_Action_Id__c,
        Task.Convox_Lead_Id__c, Task.Convox_Queue_Id__c, Task.Convox_Hold_State__c,
        Task.Convox_Mute_State__c, Task.Convox_Transfer_Type__c, Task.Convox_Event_Updated_At__c,
        Task.Convox_Transfer_Path__c, Task.Convox_Feedback_IVR__c, Task.Convox_Is_Transferred__c
    };
    private static final List<String> ADDITIONAL_DETAIL_LABELS = new List<String>{
        'Agent status', 'Status reason', 'Action ID',
        'ConVox lead ID', 'Queue ID', 'Hold state',
        'Mute state', 'Transfer type', 'Event updated at (source)',
        'Transfer path', 'Feedback IVR', 'Transferred'
    };

    public class RecordingAudioView {
        @AuraEnabled public String base64Data;
        @AuraEnabled public String mimeType;
        @AuraEnabled public String fileName;
    }

    @AuraEnabled(cacheable=true)
    public static QAResultView getLatestForTask(Id taskId) {
        if (taskId == null) return null;
        List<Task> tasks = [
            SELECT Id, Subject, Status, Priority, ActivityDate, WhoId, Who.Name,
                WhatId, What.Name, Owner.Name, CallType, CallDisposition,
                CallDurationInSeconds, Description, Convox_Call_Reference__c,
                Convox_Phone_Number__c, Convox_Process_Name__c,
                Convox_Recording_URL__c, Convox_Call_Start_Time__c,
                Convox_Call_End_Time__c, Convox_Agent_Id__c, Convox_Queue_Name__c,
                Convox_DID__c, Convox_Completed_By__c, Convox_Call_Mode__c,
                Convox_Agent_Status__c, Convox_Status_Reason__c, Convox_Action_Id__c,
                Convox_Lead_Id__c, Convox_Queue_Id__c, Convox_Hold_State__c,
                Convox_Mute_State__c, Convox_Transfer_Type__c, Convox_Event_Updated_At__c,
                Convox_Transfer_Path__c, Convox_Feedback_IVR__c, Convox_Is_Transferred__c
            FROM Task
            WHERE Id = :taskId
            LIMIT 1
        ];
        if (tasks.isEmpty()) return null;
        Task taskRecord = tasks[0];
        QAResultView view = new QAResultView();
        view.taskId = taskRecord.Id;
        view.subject = taskRecord.Subject;
        view.status = taskRecord.Status;
        view.priority = taskRecord.Priority;
        view.activityDate = taskRecord.ActivityDate;
        view.whoId = taskRecord.WhoId;
        view.whoName = taskRecord.Who == null ? null : taskRecord.Who.Name;
        view.whatId = taskRecord.WhatId;
        view.whatName = taskRecord.What == null ? null : taskRecord.What.Name;
        view.ownerName = taskRecord.Owner.Name;
        view.callType = taskRecord.CallType;
        view.callDisposition = taskRecord.CallDisposition;
        view.callDurationSeconds = taskRecord.CallDurationInSeconds;
        view.comments = taskRecord.Description;
        view.callReference = taskRecord.Convox_Call_Reference__c;
        view.phoneNumber = taskRecord.Convox_Phone_Number__c;
        view.processName = taskRecord.Convox_Process_Name__c;
        view.agentId = taskRecord.Convox_Agent_Id__c;
        view.queueName = taskRecord.Convox_Queue_Name__c;
        view.didNumber = taskRecord.Convox_DID__c;
        view.completedBy = taskRecord.Convox_Completed_By__c;
        view.callMode = taskRecord.Convox_Call_Mode__c;
        view.additionalCallDetails = new List<Map<String,String>>();
        for (Integer i = 0; i < ADDITIONAL_DETAIL_FIELDS.size(); i++) {
            Schema.SObjectField field = ADDITIONAL_DETAIL_FIELDS[i];
            Schema.DescribeFieldResult describe = field.getDescribe();
            if (!describe.isAccessible()) continue;
            Object value = taskRecord.get(field);
            view.additionalCallDetails.add(new Map<String,String>{
                'key' => describe.getName(),
                'label' => ADDITIONAL_DETAIL_LABELS[i],
                'value' => value == null ? 'Not provided' : String.valueOf(value)
            });
        }
        view.recordingUrl = taskRecord.Convox_Recording_URL__c;
        view.callStartTime = taskRecord.Convox_Call_Start_Time__c;
        view.callEndTime = taskRecord.Convox_Call_End_Time__c;
        String callReference = taskRecord.Convox_Call_Reference__c;
        String taskRecordId = String.valueOf(taskId);
        List<Convox_QA_Result__c> results = String.isBlank(callReference) ? [
            SELECT Id, Call_Reference__c, QA_Call_Summary__c, LastModifiedDate
            FROM Convox_QA_Result__c
            WHERE Task_Record_Id__c = :taskRecordId
            ORDER BY LastModifiedDate DESC
            LIMIT 1
        ] : [
            SELECT Id, Call_Reference__c, QA_Call_Summary__c, LastModifiedDate
            FROM Convox_QA_Result__c
            WHERE Task_Record_Id__c = :taskRecordId OR Call_Reference__c = :callReference
            ORDER BY LastModifiedDate DESC
            LIMIT 1
        ];
        if (!results.isEmpty()) {
            Convox_QA_Result__c resultRecord = results[0];
            view.resultId = resultRecord.Id;
            if (String.isNotBlank(resultRecord.Call_Reference__c)) view.callReference = resultRecord.Call_Reference__c;
            view.qaCallSummary = resultRecord.QA_Call_Summary__c;
            view.lastModifiedDate = resultRecord.LastModifiedDate;
        }
        return view;
    }

    @AuraEnabled
    public static RecordingAudioView getRecordingAudio(Id taskId) {
        if (taskId == null) throw new AuraHandledException('A Task is required to play the recording.');
        Task callTask = [
            SELECT Convox_Recording_URL__c
            FROM Task
            WHERE Id = :taskId
            LIMIT 1
        ];
        String recordingUrl = callTask.Convox_Recording_URL__c;
        if (String.isBlank(recordingUrl)) throw new AuraHandledException('No recording URL is available for this Task.');

        Url recordingUri;
        Url configuredUri;
        try {
            recordingUri = new Url(recordingUrl);
            configuredUri = new Url(ConvoxSettingsUtil.getBaseUrl());
        } catch (Exception invalidUrl) {
            throw new AuraHandledException('The recording URL is invalid.');
        }
        if (recordingUri.getProtocol() != 'https' ||
            !recordingUri.getHost().equalsIgnoreCase(configuredUri.getHost())) {
            throw new AuraHandledException('The recording URL must use the configured HTTPS ConVox host.');
        }

        HttpResponse response;
        String playedUrl = recordingUrl;
        try {
            response = fetchRecording(recordingUrl);
            if (response.getStatusCode() == 404 && recordingUrl.toLowerCase().endsWith('.mp3')) {
                String stem = recordingUrl.substring(0, recordingUrl.length() - 4);
                for (String extension : new List<String>{ '.wav', '.WAV' }) {
                    HttpResponse alternate = fetchRecording(stem + extension);
                    if (alternate.getStatusCode() >= 200 && alternate.getStatusCode() < 300) {
                        response = alternate;
                        playedUrl = stem + extension;
                        break;
                    }
                }
            }
        } catch (Exception calloutError) {
            throw new AuraHandledException('Salesforce could not retrieve this recording from ConVox.');
        }
        if (response.getStatusCode() < 200 || response.getStatusCode() >= 300) {
            throw new AuraHandledException('ConVox returned HTTP ' + response.getStatusCode() + ' for this recording.');
        }
        Blob audioBody = response.getBodyAsBlob();
        if (audioBody == null || audioBody.size() == 0) throw new AuraHandledException('ConVox returned an empty recording.');
        if (audioBody.size() > 3000000) {
            throw new AuraHandledException('This recording is too large for inline Salesforce playback. Contact your administrator.');
        }

        String contentType = response.getHeader('Content-Type');
        if (String.isBlank(contentType)) contentType = playedUrl.toLowerCase().endsWith('.mp3') ? 'audio/mpeg' : 'audio/wav';
        if (contentType.contains(';')) contentType = contentType.substringBefore(';').trim();
        if (!contentType.startsWith('audio/') && contentType != 'application/octet-stream') {
            throw new AuraHandledException('ConVox did not return a supported audio file.');
        }

        RecordingAudioView result = new RecordingAudioView();
        result.base64Data = EncodingUtil.base64Encode(audioBody);
        result.mimeType = contentType == 'application/octet-stream'
            ? (playedUrl.toLowerCase().endsWith('.mp3') ? 'audio/mpeg' : 'audio/wav')
            : contentType;
        String recordingPath = new Url(playedUrl).getPath();
        Integer slashPosition = recordingPath.lastIndexOf('/');
        result.fileName = slashPosition >= 0 ? recordingPath.substring(slashPosition + 1) : recordingPath;
        return result;
    }

    private static HttpResponse fetchRecording(String recordingUrl) {
        HttpRequest request = new HttpRequest();
        request.setEndpoint(recordingUrl);
        request.setMethod('GET');
        request.setTimeout(120000);
        request.setHeader('Accept', 'audio/wav,audio/mpeg,audio/mp4,application/octet-stream');
        return ConvoxApiLog.send(request, 'Recording');
    }
}