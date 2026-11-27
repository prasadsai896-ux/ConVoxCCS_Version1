public with sharing class ConvoxCallHistoryController {
    private static Boolean canViewAllAgents() {
        return FeatureManagement.checkPermission('Convox_View_All_Reports');
    }

    @AuraEnabled
    public static MyDay myDay() {
        MyDay day = new MyDay();
        String todayKey = Datetime.now().format('yyyy-MM-dd');
        String tomorrowKey = Datetime.now().addDays(1).format('yyyy-MM-dd');
        Datetime nextAt = null;
        for (Task call : [
            SELECT Status, CallDisposition, Description, ActivityDate, CreatedDate,
                   Convox_Phone_Number__c, Convox_Call_Start_Time__c
            FROM Task
            WHERE OwnerId = :UserInfo.getUserId()
            AND Convox_Call_Reference__c != null
            AND (CreatedDate = LAST_N_DAYS:14 OR ActivityDate >= TODAY)
            ORDER BY ActivityDate ASC NULLS LAST, CreatedDate DESC
            LIMIT 200
        ]) {
            Datetime started = call.Convox_Call_Start_Time__c == null ? call.CreatedDate : call.Convox_Call_Start_Time__c;
            if (started != null && started.format('yyyy-MM-dd') == todayKey) {
                day.callsToday++;
                if (isMissedTask(call)) day.missedToday++;
            }
            String description = call.Description == null ? '' : call.Description;
            if (isMissedTask(call) || !description.toLowerCase().contains('follow-up')) continue;
            Date dueDate = call.ActivityDate;
            String dueTime = '';
            Matcher followup = Pattern.compile('(?i)follow-up:\\s*(\\d{4}-\\d{2}-\\d{2})(?:\\s+(\\d{2}:\\d{2}))?').matcher(description);
            if (followup.find()) {
                dueDate = Date.valueOf(followup.group(1));
                dueTime = followup.group(2) == null ? '' : followup.group(2);
            }
            if (dueDate == null || dueDate < Date.today()) continue;
            Datetime dueAt = Datetime.newInstance(dueDate, Time.newInstance(0, 0, 0, 0));
            if (nextAt != null && dueAt > nextAt) continue;
            nextAt = dueAt;
            day.nextPhone = String.isBlank(call.Convox_Phone_Number__c) ? 'Callback' : call.Convox_Phone_Number__c;
            String dueKey = dueAt.format('yyyy-MM-dd');
            String whenLabel = dueKey == todayKey ? 'Today' : dueKey == tomorrowKey ? 'Tomorrow' : dueAt.format('dd MMM');
            day.nextWhen = String.isBlank(dueTime) ? whenLabel : whenLabel + ' ' + dueTime;
        }
        day.hasNext = String.isNotBlank(day.nextPhone);
        return day;
    }

    private static Boolean isMissedTask(Task call) {
        String text = ((call.Status == null ? '' : call.Status) + ' ' + (call.CallDisposition == null ? '' : call.CallDisposition)).toLowerCase();
        return text.contains('missed') || text.contains('unanswered');
    }

    public class MyDay {
        @AuraEnabled public Integer callsToday = 0;
        @AuraEnabled public Integer missedToday = 0;
        @AuraEnabled public String nextPhone = '';
        @AuraEnabled public String nextWhen = '';
        @AuraEnabled public Boolean hasNext = false;
    }

    @AuraEnabled(cacheable=true)
    public static Boolean isCallHistoryAdmin() {
        return [
            SELECT COUNT()
            FROM PermissionSetAssignment
            WHERE AssigneeId = :UserInfo.getUserId()
            AND PermissionSet.Name IN ('Convox_Permisssions', 'Convox_setup_page')
        ] > 0;
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getCalls(Integer rowLimit, Id agentId, String processName) {
        Boolean viewAll = isCallHistoryAdmin();
        Integer safeLimit = rowLimit == null ? 500 : Math.max(1, Math.min(rowLimit, 2000));
        if (!viewAll) {
            agentId = UserInfo.getUserId();
            processName = null;
            safeLimit = Math.min(safeLimit, 50);
        }
        List<Task> calls;
        if (agentId != null) calls = [
            SELECT Id, Subject, Status, ActivityDate, CreatedDate, WhoId, Who.Name, WhatId, What.Name, OwnerId, Owner.Name,
                   CallType, CallDisposition, CallDurationInSeconds, Description,
                   Convox_Call_Reference__c, Convox_Phone_Number__c, Convox_Process_Name__c,
                   Convox_Recording_URL__c, Convox_Call_Start_Time__c, Convox_Call_End_Time__c
            FROM Task
            WHERE Convox_Call_Reference__c != null AND OwnerId = :agentId
            ORDER BY Convox_Call_Start_Time__c DESC NULLS LAST, CreatedDate DESC
            LIMIT :safeLimit
        ];
        else if (String.isNotBlank(processName)) calls = [
            SELECT Id, Subject, Status, ActivityDate, CreatedDate, WhoId, Who.Name, WhatId, What.Name, OwnerId, Owner.Name,
                   CallType, CallDisposition, CallDurationInSeconds, Description,
                   Convox_Call_Reference__c, Convox_Phone_Number__c, Convox_Process_Name__c,
                   Convox_Recording_URL__c, Convox_Call_Start_Time__c, Convox_Call_End_Time__c
            FROM Task WHERE Convox_Call_Reference__c != null AND Convox_Process_Name__c = :processName
            ORDER BY Convox_Call_Start_Time__c DESC NULLS LAST, CreatedDate DESC LIMIT :safeLimit
        ];
        else calls = [
            SELECT Id, Subject, Status, ActivityDate, CreatedDate, WhoId, Who.Name, WhatId, What.Name, OwnerId, Owner.Name,
                   CallType, CallDisposition, CallDurationInSeconds, Description,
                   Convox_Call_Reference__c, Convox_Phone_Number__c, Convox_Process_Name__c,
                   Convox_Recording_URL__c, Convox_Call_Start_Time__c, Convox_Call_End_Time__c
            FROM Task WHERE Convox_Call_Reference__c != null
            ORDER BY Convox_Call_Start_Time__c DESC NULLS LAST, CreatedDate DESC LIMIT :safeLimit
        ];
        Map<Id, String> referenceByTaskId = new Map<Id, String>();
        Map<Id, String> processByTaskId = new Map<Id, String>();
        Map<Id, String> phoneByTaskId = new Map<Id, String>();
        Set<String> callReferences = new Set<String>();
        for (Task callRecord : calls) {
            referenceByTaskId.put(callRecord.Id, callRecord.Convox_Call_Reference__c);
            processByTaskId.put(callRecord.Id, callRecord.Convox_Process_Name__c);
            phoneByTaskId.put(callRecord.Id, callRecord.Convox_Phone_Number__c);
            if (String.isNotBlank(callRecord.Convox_Call_Reference__c)) callReferences.add(callRecord.Convox_Call_Reference__c);
        }
        calls = (List<Task>) Security.stripInaccessible(AccessType.READABLE, calls).getRecords();
        Map<String, String> summariesByReference = new Map<String, String>();
        if (!callReferences.isEmpty() && Schema.sObjectType.Convox_QA_Result__c.isAccessible()) {
            List<Convox_QA_Result__c> qaResults = [
                SELECT Call_Reference__c, QA_Call_Summary__c
                FROM Convox_QA_Result__c
                WHERE Call_Reference__c IN :callReferences
            ];
            qaResults = (List<Convox_QA_Result__c>) Security.stripInaccessible(AccessType.READABLE, qaResults).getRecords();
            for (Convox_QA_Result__c qaResult : qaResults) {
                String reference = textField(qaResult, 'Call_Reference__c');
                if (String.isNotBlank(reference)) {
                    summariesByReference.put(reference, textField(qaResult, 'QA_Call_Summary__c'));
                }
            }
        }
        Set<String> maskedProcesses = maskedProcessNames();
        List<Map<String, Object>> rows = new List<Map<String, Object>>();
        for (Task callRecord : calls) {
            Map<String, Object> row = (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(callRecord));
            String reference = referenceByTaskId.get(callRecord.Id);
            String callProcess = processByTaskId.get(callRecord.Id);
            String phone = phoneByTaskId.get(callRecord.Id);
            row.put('Convox_Call_Reference__c', reference);
            row.put('ConVoxCCS__Convox_Call_Reference__c', reference);
            row.put('Convox_Process_Name__c', callProcess);
            row.put('ConVoxCCS__Convox_Process_Name__c', callProcess);
            if (maskedProcesses.contains(callProcess)) phone = maskPhone(phone);
            row.put('Convox_Phone_Number__c', phone);
            row.put('ConVoxCCS__Convox_Phone_Number__c', phone);
            row.put('Convox_QA_Call_Summary__c', summariesByReference.get(reference));
            rows.add(row);
        }
        return rows;
    }

    public class FilterOptions {
        @AuraEnabled public List<SelectOption> agents = new List<SelectOption>();
        @AuraEnabled public List<SelectOption> processes = new List<SelectOption>();
    }
    public class SelectOption {
        @AuraEnabled public String label;
        @AuraEnabled public String value;
        public SelectOption(String label, String value) { this.label=label; this.value=value; }
    }

    @AuraEnabled(cacheable=true)
    public static FilterOptions getFilterOptions() {
        FilterOptions options = new FilterOptions();
        Id currentUserId = UserInfo.getUserId();
        Set<Id> ownerIds = new Set<Id>();
        Set<String> processNames = new Set<String>();
        Boolean viewAll = isCallHistoryAdmin();
        Id onlyOwner = UserInfo.getUserId();
        List<Task> callOwners = viewAll
            ? [SELECT OwnerId, Convox_Process_Name__c FROM Task WHERE Convox_Call_Reference__c != null LIMIT 2000]
            : [SELECT OwnerId, Convox_Process_Name__c FROM Task WHERE Convox_Call_Reference__c != null AND OwnerId = :onlyOwner LIMIT 50];
        for (Task call : callOwners) {
            ownerIds.add(call.OwnerId);
            if (String.isNotBlank(call.Convox_Process_Name__c)) processNames.add(call.Convox_Process_Name__c);
        }
        for (User agent : [SELECT Id, Name FROM User WHERE Id IN :ownerIds ORDER BY Name])
            options.agents.add(new SelectOption(agent.Name, agent.Id));
        List<String> sortedProcesses = new List<String>(processNames); sortedProcesses.sort();
        for (String processName : sortedProcesses) options.processes.add(new SelectOption(processName, processName));
        return options;
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getAgentStatuses() {
        if (!Schema.sObjectType.Convox_User_Session__c.isAccessible()) return new List<Map<String, Object>>();
        Boolean viewAll = isCallHistoryAdmin();
        Id currentUserId = UserInfo.getUserId();
        List<Convox_User_Session__c> sessions = viewAll ? [
            SELECT Id, Name, Agent_Status__c, Agent_Status_Reason__c,
                   Convox_Agent_Number__c, Convox_Process_Name__c,
                   Convox_Customer_Number__c, Convox_Call_Hit_Reference_No__c,
                   Convox_Last_Updated_Time__c, login_time__c, Is_logged_in__c,
                   Convox_User_name__r.Convox_User_Id__c,
                   Convox_User_name__r.salesforce_user__r.Name
            FROM Convox_User_Session__c
            ORDER BY Convox_Last_Updated_Time__c DESC NULLS LAST, LastModifiedDate DESC
            LIMIT 2000
        ] : [
            SELECT Id, Name, Agent_Status__c, Agent_Status_Reason__c,
                   Convox_Agent_Number__c, Convox_Process_Name__c,
                   Convox_Customer_Number__c, Convox_Call_Hit_Reference_No__c,
                   Convox_Last_Updated_Time__c, login_time__c, Is_logged_in__c,
                   Convox_User_name__r.Convox_User_Id__c,
                   Convox_User_name__r.salesforce_user__r.Name
            FROM Convox_User_Session__c
            WHERE Convox_User_name__r.salesforce_user__c = :currentUserId
            ORDER BY Convox_Last_Updated_Time__c DESC NULLS LAST, LastModifiedDate DESC
            LIMIT 50
        ];
        sessions = (List<Convox_User_Session__c>) Security.stripInaccessible(AccessType.READABLE, sessions).getRecords();
        Set<String> maskedProcesses = maskedProcessNames();
        List<Map<String, Object>> rows = new List<Map<String, Object>>();
        for (Convox_User_Session__c session : sessions) {
            Map<String, Object> row = (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(session));
            row.put('SalesforceAgentName', session.Convox_User_name__r?.salesforce_user__r?.Name);
            row.put('ConvoxAgentId', session.Convox_User_name__r?.Convox_User_Id__c);
            if (maskedProcesses.contains(textField(session, 'Convox_Process_Name__c'))) {
                maskRowPhone(row, 'Convox_Customer_Number__c');
            }
            rows.add(row);
        }
        return rows;
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getAgentStatusTimeline() {
        if (!Schema.sObjectType.Convox_User_Session_History__c.isAccessible()) return new List<Map<String, Object>>();
        Boolean viewAll = isCallHistoryAdmin();
        Id currentUserId = UserInfo.getUserId();
        List<Convox_User_Session_History__c> history = viewAll ? [
            SELECT Id, Agent_Status__c, Agent_Status_Reason__c, Convox_Agent_Number__c,
                   Convox_Process_Name__c, Convox_Call_Hit_Reference_No__c,
                   Convox_Last_Updated_Time__c, login_time__c, logout_time__c, Is_logged_in__c,
                   Convox_User_name__r.Convox_User_Id__c,
                   Convox_User_name__r.salesforce_user__r.Name
            FROM Convox_User_Session_History__c
            ORDER BY Convox_Last_Updated_Time__c DESC NULLS LAST, CreatedDate DESC
            LIMIT 2000
        ] : [
            SELECT Id, Agent_Status__c, Agent_Status_Reason__c, Convox_Agent_Number__c,
                   Convox_Process_Name__c, Convox_Call_Hit_Reference_No__c,
                   Convox_Last_Updated_Time__c, login_time__c, logout_time__c, Is_logged_in__c,
                   Convox_User_name__r.Convox_User_Id__c,
                   Convox_User_name__r.salesforce_user__r.Name
            FROM Convox_User_Session_History__c
            WHERE Convox_User_name__r.salesforce_user__c = :currentUserId
            ORDER BY Convox_Last_Updated_Time__c DESC NULLS LAST, CreatedDate DESC
            LIMIT 50
        ];
        history = (List<Convox_User_Session_History__c>) Security.stripInaccessible(AccessType.READABLE, history).getRecords();
        List<Map<String, Object>> rows = new List<Map<String, Object>>();
        for (Convox_User_Session_History__c item : history) {
            Map<String, Object> row = (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(item));
            row.put('SalesforceAgentName', item.Convox_User_name__r?.salesforce_user__r?.Name);
            row.put('ConvoxAgentId', item.Convox_User_name__r?.Convox_User_Id__c);
            rows.add(row);
        }
        return rows;
    }

    private static String textField(SObject record, String fieldName) {
        if (record == null) return null;
        Map<String, Object> populated = record.getPopulatedFieldsAsMap();
        Schema.SObjectField fieldToken = ConvoxSchemaUtil.resolveField(record.getSObjectType().getDescribe().fields.getMap(), fieldName);
        String qualifiedName = fieldToken == null ? fieldName : fieldToken.getDescribe().getName();
        Object value = populated.get(qualifiedName);
        if (value == null) value = populated.get(fieldName);
        return value == null ? null : String.valueOf(value);
    }

    private static Set<String> maskedProcessNames() {
        Set<String> names = new Set<String>();
        for (Process__c processRecord : [
            SELECT Name, convox_Process_Name__c
            FROM Process__c
            WHERE Number_Masking__c = true
        ]) {
            if (String.isNotBlank(processRecord.Name)) names.add(processRecord.Name);
            if (String.isNotBlank(processRecord.convox_Process_Name__c)) names.add(processRecord.convox_Process_Name__c);
        }
        return names;
    }

    private static void maskRowPhone(Map<String, Object> row, String fieldName) {
        String prefixed = 'ConVoxCCS__' + fieldName;
        String source = row.containsKey(prefixed) ? (String) row.get(prefixed) : (String) row.get(fieldName);
        String masked = maskPhone(source);
        row.put(fieldName, masked);
        if (row.containsKey(prefixed)) row.put(prefixed, masked);
    }

    private static String maskPhone(String phone) {
        if (String.isBlank(phone) || phone.length() <= 5) return phone;
        return phone.substring(0, 2) + 'X'.repeat(phone.length() - 6) + phone.substring(phone.length() - 4);
    }
}