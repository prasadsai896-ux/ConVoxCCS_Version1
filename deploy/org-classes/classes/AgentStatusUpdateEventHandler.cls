/** Processes public-site webhook events as the platform-event subscriber, not as the guest user. */
public without sharing class AgentStatusUpdateEventHandler {
    private static final Integer QA_SUMMARY_MAX_LENGTH = 10000;

    public static void process(List<AgentStatusUpdate__e> events) {
        Map<String, Map<String,Object>> statusPayloads = new Map<String, Map<String,Object>>();
        List<Map<String,Object>> taskPayloads = new List<Map<String,Object>>();
        for (AgentStatusUpdate__e eventRecord : events) {
            try {
                Map<String,Object> body = (Map<String,Object>)JSON.deserializeUntyped(eventRecord.Payload__c);
                String agentId = text(body.get('agentId'));
                String agentStatus = text(body.get('agentStatus'));
                if (String.isNotBlank(agentId) && String.isNotBlank(agentStatus)) {
                    statusPayloads.put(agentId, body);
                }
                if (String.isNotBlank(text(body.get('callHitRefNumber'))) && !isRingingStatus(agentStatus)) taskPayloads.add(body);
            } catch (Exception ignored) { }
        }

        List<Convox_User_Session__c> updates = new List<Convox_User_Session__c>();
        List<Convox_User_Session_History__c> historyUpdates = new List<Convox_User_Session_History__c>();
        if (!statusPayloads.isEmpty()) {
            for (Convox_User_Session__c session : [
                SELECT Id, Convox_User_name__c, Convox_User_name__r.Convox_User_Id__c,
                    Agent_Status__c, Convox_Call_Hit_Reference_No__c, Convox_Customer_Number__c
                FROM Convox_User_Session__c
                WHERE Convox_User_name__r.Convox_User_Id__c IN :statusPayloads.keySet() AND Is_logged_in__c = true
            ]) {
                Map<String,Object> body = statusPayloads.get(session.Convox_User_name__r.Convox_User_Id__c);
                attachMissedCall(body, session, taskPayloads);
                session.Is_logged_in__c = true;
                session.Agent_Status__c = text(body.get('agentStatus'));
                session.Agent_Status_Reason__c = text(body.get('agentStatusReason'));
                session.Convox_Action_ID__c = text(body.get('convoxActionId'));
                String incomingPhone = text(body.get('mobileNumber'));
                if (String.isNotBlank(incomingPhone)) {
                    session.Convox_Customer_Number__c = incomingPhone;
                }
                String incomingRef = text(body.get('callHitRefNumber'));
                if (String.isNotBlank(incomingRef)) {
                    session.Convox_Call_Hit_Reference_No__c = incomingRef;
                }
                session.Convox_Call_Mode__c = text(body.get('callMode'));
                session.Convox_Lead_ID__c = text(body.get('convoxLeadId'));
                session.Convox_Oncall_Queue_ID__c = text(body.get('oncallQueueId'));
                if (String.isNotBlank(text(body.get('queueName')))) {
                    session.Convox_Oncall_Queue_Name__c = text(body.get('queueName'))
                        .left(Schema.sObjectType.Convox_User_Session__c.fields.Convox_Oncall_Queue_Name__c.getLength());
                }
                session.Convox_Hold_Flag__c = text(body.get('convoxHoldFlag')) == '1';
                session.Convox_Mute_Flag__c = text(body.get('convoxMuteFlag')) == '1';
                session.Convox_Last_Updated_Time__c = dateTimeValue(body.get('lastUpdatedTime'));
                updates.add(session);
                historyUpdates.add(new Convox_User_Session_History__c(
                    Name = 'Status ' + session.Convox_User_name__r.Convox_User_Id__c,
                    Convox_User_name__c = session.Convox_User_name__c,
                    Agent_Status__c = text(body.get('agentStatus')),
                    Agent_Status_Reason__c = text(body.get('agentStatusReason')),
                    Convox_Action_ID__c = text(body.get('convoxActionId')),
                    Convox_Customer_Number__c = text(body.get('mobileNumber')),
                    Convox_Call_Hit_Reference_No__c = isRingingStatus(text(body.get('agentStatus'))) ? null : text(body.get('callHitRefNumber')),
                    Convox_Call_Mode__c = text(body.get('callMode')),
                    Convox_Process_Name__c = text(body.get('processName')),
                    Convox_Last_Updated_Time__c = session.Convox_Last_Updated_Time__c == null ? System.now() : session.Convox_Last_Updated_Time__c,
                    Is_logged_in__c = true
                ));
            }
        }
        if (!updates.isEmpty()) Database.update(updates, false);
        if (!historyUpdates.isEmpty()) Database.insert(historyUpdates, false);
        attachUnmatchedMissedCalls(statusPayloads, taskPayloads);
        if (!taskPayloads.isEmpty()) synchronizeTasks(taskPayloads);
    }

    private static void attachUnmatchedMissedCalls(Map<String, Map<String,Object>> statusPayloads, List<Map<String,Object>> taskPayloads) {
        for (Map<String,Object> body : statusPayloads.values()) {
            if (body == null || !isMissedStatus(text(body.get('agentStatus')))) continue;
            if (String.isNotBlank(text(body.get('callHitRefNumber')))) continue;
            String stamp = text(body.get('lastUpdatedTime'));
            if (String.isBlank(stamp)) stamp = String.valueOf(System.now().getTime());
            body.put('callHitRefNumber', 'MISSED-' + text(body.get('agentId')) + '-' + stamp.replaceAll('[^0-9]', ''));
            taskPayloads.add(body);
        }
    }

    private static void attachMissedCall(Map<String,Object> body, Convox_User_Session__c session, List<Map<String,Object>> taskPayloads) {
        if (body == null || !isMissedStatus(text(body.get('agentStatus')))) return;
        if (String.isNotBlank(text(body.get('callHitRefNumber')))) return;
        String previousStatus = session == null ? '' : session.Agent_Status__c;
        String previousRef = session == null ? '' : session.Convox_Call_Hit_Reference_No__c;
        if ('RINGING'.equalsIgnoreCase(previousStatus) && String.isNotBlank(previousRef)) {
            body.put('callHitRefNumber', previousRef);
            if (String.isBlank(text(body.get('mobileNumber'))) && String.isNotBlank(session.Convox_Customer_Number__c)) {
                body.put('mobileNumber', session.Convox_Customer_Number__c);
            }
        } else {
            String stamp = text(body.get('lastUpdatedTime'));
            if (String.isBlank(stamp)) stamp = String.valueOf(System.now().getTime());
            body.put('callHitRefNumber', 'MISSED-' + text(body.get('agentId')) + '-' + stamp.replaceAll('[^0-9]', ''));
        }
        taskPayloads.add(body);
    }

    private static void synchronizeTasks(List<Map<String,Object>> bodies) {
        Set<String> refs = new Set<String>();
        Set<String> phones = new Set<String>();
        Set<String> agentIds = new Set<String>();
        for (Map<String,Object> body : bodies) {
            if (String.isNotBlank(text(body.get('callHitRefNumber')))) refs.add(text(body.get('callHitRefNumber')));
            // A transferring agent's Task lives on a leg reference (see PhoneNumberSearchController).
            if (String.isNotBlank(text(body.get('callHitRefNumber'))) && String.isNotBlank(text(body.get('agentId')))) {
                refs.add(PhoneNumberSearchController.transferLegReference(text(body.get('callHitRefNumber')), text(body.get('agentId'))));
            }
            if (String.isNotBlank(text(body.get('mobileNumber')))) phones.add(text(body.get('mobileNumber')));
            if (String.isNotBlank(text(body.get('agentId')))) agentIds.add(text(body.get('agentId')));
        }
        if (refs.isEmpty()) return;
        Map<String,Task> byRef = new Map<String,Task>();
        for (Task taskRecord : [
            SELECT Id, Subject, Description, Status, CallType, CallDisposition,
                WhoId, WhatId, CallDurationInSeconds, Convox_Call_Reference__c, Convox_Recording_URL__c,
                Convox_Agent_Id__c, Convox_Call_Mode__c, Convox_DID__c, Convox_Completed_By__c,
                Convox_Queue_Name__c, Convox_Transfer_Path__c, Convox_Feedback_IVR__c,
                Convox_Is_Transferred__c, Convox_Process_Name__c, Convox_Phone_Number__c,
                Convox_Call_Start_Time__c, Convox_Call_End_Time__c
            FROM Task WHERE Convox_Call_Reference__c IN :refs
        ]) byRef.put(taskRecord.Convox_Call_Reference__c, taskRecord);
        Map<String,Id> personByPhone = new Map<String,Id>();
        Map<String,Id> accountByPhone = new Map<String,Id>();
        Map<String,Id> ownerByAgentId = new Map<String,Id>();
        Map<String,String> processByAgentId = new Map<String,String>();
        if (!agentIds.isEmpty()) {
            for (Convox_User__c agent : [
                SELECT Convox_User_Id__c, salesforce_user__c, Process__r.Name
                FROM Convox_User__c
                WHERE Convox_User_Id__c IN :agentIds
            ]) {
                if (agent.salesforce_user__c != null) ownerByAgentId.put(agent.Convox_User_Id__c, agent.salesforce_user__c);
                if (agent.Process__r != null && String.isNotBlank(agent.Process__r.Name)) {
                    processByAgentId.put(agent.Convox_User_Id__c, agent.Process__r.Name);
                }
            }
        }
        if (!phones.isEmpty()) {
            for (Lead leadRecord : [SELECT Id, Phone, MobilePhone FROM Lead WHERE Phone IN :phones OR MobilePhone IN :phones]) {
                if (String.isNotBlank(leadRecord.Phone) && !personByPhone.containsKey(leadRecord.Phone)) personByPhone.put(leadRecord.Phone, leadRecord.Id);
                if (String.isNotBlank(leadRecord.MobilePhone) && !personByPhone.containsKey(leadRecord.MobilePhone)) personByPhone.put(leadRecord.MobilePhone, leadRecord.Id);
            }
            for (Contact contactRecord : [SELECT Id, Phone, MobilePhone FROM Contact WHERE Phone IN :phones OR MobilePhone IN :phones]) {
                if (String.isNotBlank(contactRecord.Phone) && !personByPhone.containsKey(contactRecord.Phone)) personByPhone.put(contactRecord.Phone, contactRecord.Id);
                if (String.isNotBlank(contactRecord.MobilePhone) && !personByPhone.containsKey(contactRecord.MobilePhone)) personByPhone.put(contactRecord.MobilePhone, contactRecord.Id);
            }
            for (Account accountRecord : [SELECT Id, Phone FROM Account WHERE Phone IN :phones]) {
                if (String.isNotBlank(accountRecord.Phone) && !accountByPhone.containsKey(accountRecord.Phone)) accountByPhone.put(accountRecord.Phone, accountRecord.Id);
            }
        }
        Map<String, Task> savesByRef = new Map<String, Task>();
        for (Map<String,Object> body : bodies) {
            String ref = text(body.get('callHitRefNumber')); if (String.isBlank(ref)) continue;
            String mode = text(body.get('callMode'));
            String phone = text(body.get('mobileNumber'));
            String agentId = text(body.get('agentId'));
            if (String.isNotBlank(agentId)) {
                String legRef = PhoneNumberSearchController.transferLegReference(ref, agentId);
                // Events from the agent who transferred the call update their own leg Task.
                if (byRef.containsKey(legRef)) ref = legRef;
            }
            Task taskRecord = byRef.get(ref);
            String summary = truncateText(text(body.get('qaCallSummary')), QA_SUMMARY_MAX_LENGTH);
            String recordingUrl = text(body.get('callRecordingUrl'));
            String lineStatus = text(body.get('conflinestatus'));
            if (String.isBlank(lineStatus)) lineStatus = text(body.get('confLineStatus'));
            if (String.isNotBlank(lineStatus) && String.isBlank(agentId) && String.isBlank(text(body.get('agentStatus')))
                && String.isBlank(summary) && String.isBlank(recordingUrl)) {
                continue;
            }
            Boolean callPatchOnly = String.isBlank(agentId) && String.isBlank(text(body.get('agentStatus')))
                && (String.isNotBlank(summary) || String.isNotBlank(recordingUrl));
            // A recording or summary callback must update the existing Task only.
            // It must not create a partial Task or replace a recording already saved.
            if (callPatchOnly) {
                if (taskRecord != null) {
                    keepRecording(taskRecord, recordingUrl);
                    savesByRef.put(ref, taskRecord);
                }
                continue;
            }
            String direction = resolveDirection(mode, taskRecord);
            if (taskRecord == null) taskRecord = new Task(
                Subject=direction + ' call',
                Status='Not Started', Priority='Normal', ActivityDate=Date.today(),
                TaskSubtype='Call', Convox_Call_Reference__c=ref
            );
            byRef.put(ref, taskRecord);
            Id lookupRecordId = salesforceRecordId(body);
            if (lookupRecordId != null) {
                Schema.SObjectType recordType = lookupRecordId.getSObjectType();
                if (recordType == Lead.SObjectType || recordType == Contact.SObjectType) taskRecord.WhoId = lookupRecordId;
                else taskRecord.WhatId = lookupRecordId;
            } else if (taskRecord.WhoId == null && personByPhone.containsKey(phone)) {
                taskRecord.WhoId = personByPhone.get(phone);
            } else if (taskRecord.WhatId == null && accountByPhone.containsKey(phone)) {
                taskRecord.WhatId = accountByPhone.get(phone);
            }
            if (String.isNotBlank(phone)) taskRecord.Convox_Phone_Number__c = phone;
            fillCallDetail(taskRecord, Task.Convox_Agent_Id__c, agentId);
            fillCallDetail(taskRecord, Task.Convox_Call_Mode__c, mode);
            fillCallDetail(taskRecord, Task.Convox_DID__c, text(body.get('did')));
            fillCallDetail(taskRecord, Task.Convox_Completed_By__c, text(body.get('completedBy')));
            fillCallDetail(taskRecord, Task.Convox_Queue_Name__c, firstText(body, new List<String>{ 'queueName', 'oncallQueueName', 'queue' }));
            fillCallDetail(taskRecord, Task.Convox_Transfer_Path__c, text(body.get('traversePath')));
            fillCallDetail(taskRecord, Task.Convox_Feedback_IVR__c, text(body.get('feedbackIvrId')));
            fillCallDetail(taskRecord, Task.Convox_Agent_Status__c, text(body.get('agentStatus')));
            fillCallDetail(taskRecord, Task.Convox_Status_Reason__c, text(body.get('agentStatusReason')));
            fillCallDetail(taskRecord, Task.Convox_Action_Id__c, text(body.get('convoxActionId')));
            fillCallDetail(taskRecord, Task.Convox_Lead_Id__c, text(body.get('convoxLeadId')));
            fillCallDetail(taskRecord, Task.Convox_Queue_Id__c, text(body.get('oncallQueueId')));
            fillCallDetail(taskRecord, Task.Convox_Hold_State__c, text(body.get('convoxHoldFlag')));
            fillCallDetail(taskRecord, Task.Convox_Mute_State__c, text(body.get('convoxMuteFlag')));
            fillCallDetail(taskRecord, Task.Convox_Transfer_Type__c, text(body.get('transferType')));
            fillCallDetail(taskRecord, Task.Convox_Event_Updated_At__c, text(body.get('lastUpdatedTime')));
            String transferred = text(body.get('isTransferred'));
            if (transferred == '1' || 'true'.equalsIgnoreCase(transferred)) {
                taskRecord.Convox_Is_Transferred__c = true;
            }
            if (ownerByAgentId.containsKey(agentId)) taskRecord.OwnerId = ownerByAgentId.get(agentId);
            String processName = text(body.get('processName'));
            if (String.isBlank(processName)) processName = processByAgentId.get(agentId);
            if (String.isNotBlank(processName)) taskRecord.Convox_Process_Name__c = processName;
            if (String.isNotBlank(recordingUrl) && String.isBlank(taskRecord.Convox_Recording_URL__c)) {
                taskRecord.Convox_Recording_URL__c = recordingUrl;
            }
            Datetime callStart = dateTimeValue(body.get('callStartTime'));
            Datetime callEnd = dateTimeValue(body.get('callEndTime'));
            if (callStart != null) taskRecord.Convox_Call_Start_Time__c = callStart;
            if (callEnd != null) taskRecord.Convox_Call_End_Time__c = callEnd;
            Integer incomingDuration = integerValue(body.get('callDurationSeconds'));
            if (incomingDuration != null && incomingDuration > 0) taskRecord.CallDurationInSeconds = incomingDuration;
            applyDurationFromTimes(taskRecord);
            // Values entered by the agent in Salesforce at manual End Call are
            // authoritative. Webhook data fills only fields that remain empty.
            if (String.isBlank(taskRecord.CallDisposition)) {
                taskRecord.CallDisposition = text(body.get('disposition'));
                String agentStatus = text(body.get('agentStatus'));
                if (String.isBlank(taskRecord.CallDisposition) && isMissedStatus(agentStatus)) {
                    taskRecord.CallDisposition = 'Missed';
                }
            }
            if (String.isBlank(taskRecord.Description)) {
                taskRecord.Description = text(body.get('comments'));
            }
            if (String.isNotBlank(direction)) taskRecord.CallType = direction;
            String status = text(body.get('agentStatus')); if (status == 'WRAPUP' || status == 'IDLE') taskRecord.Status='Completed';
            savesByRef.put(ref, taskRecord);
        }
        List<Task> saves = savesByRef.values();
        if (!saves.isEmpty()) {
            Database.upsert(saves, false);
        }
    }
    private static String resolveDirection(String mode, Task existingTask) {
        // An outbound Task created by click-to-call is authoritative. Some status
        // payloads report the process mode as INBOUND even for a manual outbound call.
        if (existingTask != null) {
            if ('Outbound'.equalsIgnoreCase(existingTask.CallType) ||
                (String.isNotBlank(existingTask.Subject) && existingTask.Subject.toLowerCase().startsWith('outbound'))) {
                return 'Outbound';
            }
            if ('Inbound'.equalsIgnoreCase(existingTask.CallType) ||
                (String.isNotBlank(existingTask.Subject) && existingTask.Subject.toLowerCase().startsWith('inbound'))) {
                return 'Inbound';
            }
        }
        String normalized = String.isBlank(mode) ? '' : mode.trim().toLowerCase();
        if (normalized.contains('outbound') || normalized == 'out' || normalized.contains('manual')) return 'Outbound';
        return 'Inbound';
    }
    // Field lengths, described once per transaction instead of once per Task and field.
    private static final Map<Schema.SObjectField, Integer> FIELD_LENGTHS = new Map<Schema.SObjectField, Integer>();

    private static void fillCallDetail(Task taskRecord, Schema.SObjectField field, String value) {
        if (taskRecord == null || String.isBlank(value)) return;
        // Cut to the field's own length so one long webhook value cannot fail the Task save.
        Integer maxLength = FIELD_LENGTHS.get(field);
        if (maxLength == null) {
            maxLength = field.getDescribe().getLength();
            FIELD_LENGTHS.put(field, maxLength);
        }
        taskRecord.put(field, maxLength > 0 ? value.left(maxLength) : value);
    }

    private static void applyDurationFromTimes(Task taskRecord) {
        if (taskRecord == null || (taskRecord.CallDurationInSeconds != null && taskRecord.CallDurationInSeconds > 0)) return;
        if (taskRecord.Convox_Call_Start_Time__c == null || taskRecord.Convox_Call_End_Time__c == null) return;
        Long seconds = (taskRecord.Convox_Call_End_Time__c.getTime() - taskRecord.Convox_Call_Start_Time__c.getTime()) / 1000;
        if (seconds > 0 && seconds < 86400) taskRecord.CallDurationInSeconds = seconds.intValue();
    }

    private static String firstText(Map<String, Object> body, List<String> keys) {
        if (body == null) return null;
        for (String key : keys) {
            String value = text(body.get(key));
            if (String.isNotBlank(value)) return value;
        }
        return null;
    }

    private static void keepRecording(Task taskRecord, String recordingUrl) {
        if (taskRecord != null && String.isNotBlank(recordingUrl) && String.isBlank(taskRecord.Convox_Recording_URL__c)) {
            taskRecord.Convox_Recording_URL__c = recordingUrl;
        }
    }
    private static Boolean isRingingStatus(String agentStatus) {
        return String.isNotBlank(agentStatus) && agentStatus.trim().equalsIgnoreCase('RINGING');
    }
    private static Boolean isMissedStatus(String agentStatus) {
        if (String.isBlank(agentStatus)) return false;
        String status = agentStatus.trim().toUpperCase();
        return status == 'MISSED' || status == 'ABANDONED' || status == 'NOANSWER';
    }
    private static String text(Object value) { return value == null ? null : String.valueOf(value); }
    private static String truncateText(String value, Integer maximumLength) {
        return value != null && value.length() > maximumLength ? value.left(maximumLength) : value;
    }
    private static Integer integerValue(Object value) {
        if (value == null || String.isBlank(String.valueOf(value))) return null;
        try { return Decimal.valueOf(String.valueOf(value)).intValue(); } catch (Exception ignored) { return null; }
    }
    private static Id salesforceRecordId(Map<String,Object> body) {
        String candidate = text(body.get('salesforceRecordId'));
        if (String.isBlank(candidate)) candidate = text(body.get('convoxLeadId'));
        if (String.isBlank(candidate) || (candidate.length() != 15 && candidate.length() != 18)) return null;
        try { return (Id)candidate; } catch (Exception ignored) { return null; }
    }
    private static Datetime dateTimeValue(Object value) {
        String raw = text(value);
        if (String.isBlank(raw)) return null;
        String trimmed = raw.trim();
        Boolean hasZone = trimmed.endsWith('Z') || trimmed.contains('+') || trimmed.lastIndexOf('-') > 9;
        if (!hasZone) {
            String wall = trimmed.replace('T', ' ');
            if (wall.endsWith('.000')) wall = wall.substring(0, wall.length() - 4);
            try { return Datetime.valueOfGmt(wall).addMinutes(-330); } catch (Exception ignored) { return null; }
        }
        try { return (Datetime)JSON.deserialize(JSON.serialize(trimmed), Datetime.class); }
        catch (Exception firstError) {
            try { return Datetime.valueOf(trimmed.replace('T', ' ').replace('Z', '')); } catch (Exception ignored) { return null; }
        }
    }
}