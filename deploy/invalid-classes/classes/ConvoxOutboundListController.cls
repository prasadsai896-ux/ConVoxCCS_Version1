/** Lists the agent's Leads to call and missed calls that still need a callback. */
public with sharing class ConvoxOutboundListController {
    public class LeadRow {
        @AuraEnabled public Id recordId;
        @AuraEnabled public String name;
        @AuraEnabled public String company;
        @AuraEnabled public String phone;
    }

    public class MissedRow {
        @AuraEnabled public Id taskId;
        @AuraEnabled public Id recordId;
        @AuraEnabled public String customer;
        @AuraEnabled public String phone;
        @AuraEnabled public String phoneLabel;
        @AuraEnabled public Datetime missedAt;
    }

    @AuraEnabled
    public static List<LeadRow> listLeads() {
        List<LeadRow> rows = new List<LeadRow>();
        for (Lead leadRecord : [
            SELECT Id, Name, Company, Phone, MobilePhone
            FROM Lead
            WHERE OwnerId = :UserInfo.getUserId() AND IsConverted = false
            ORDER BY LastModifiedDate DESC
            LIMIT 200
        ]) {
            LeadRow row = new LeadRow();
            row.recordId = leadRecord.Id;
            row.name = leadRecord.Name;
            row.company = leadRecord.Company;
            row.phone = String.isNotBlank(leadRecord.Phone) ? leadRecord.Phone : leadRecord.MobilePhone;
            rows.add(row);
        }
        return rows;
    }

    @AuraEnabled
    public static List<MissedRow> listMissed() {
        Boolean viewAll = ConvoxCallHistoryController.isCallHistoryAdmin();
        Id ownerId = UserInfo.getUserId();
        Datetime since = System.now().addDays(-14);
        List<Task> missed = viewAll
            ? missedTasks(null, since)
            : missedTasks(ownerId, since);
        List<Task> later = viewAll
            ? laterCalls(null, since)
            : laterCalls(ownerId, since);
        Map<String, Datetime> answeredAt = new Map<String, Datetime>();
        for (Task callRecord : later) {
            if (callRecord.CallDurationInSeconds == null || callRecord.CallDurationInSeconds <= 0) continue;
            String key = lastTen(callRecord.Convox_Phone_Number__c);
            if (String.isBlank(key)) continue;
            Datetime stamp = callRecord.Convox_Call_Start_Time__c == null ? callRecord.CreatedDate : callRecord.Convox_Call_Start_Time__c;
            if (!answeredAt.containsKey(key) || stamp > answeredAt.get(key)) answeredAt.put(key, stamp);
        }
        Set<String> maskedProcesses = maskedProcessNames();
        List<MissedRow> rows = new List<MissedRow>();
        Set<String> seen = new Set<String>();
        for (Task callRecord : missed) {
            String key = lastTen(callRecord.Convox_Phone_Number__c);
            if (String.isBlank(key) || seen.contains(key)) continue;
            Datetime missedAt = callRecord.Convox_Call_Start_Time__c == null ? callRecord.CreatedDate : callRecord.Convox_Call_Start_Time__c;
            Datetime answered = answeredAt.get(key);
            if (answered != null && answered > missedAt) continue;
            seen.add(key);
            MissedRow row = new MissedRow();
            row.taskId = callRecord.Id;
            row.recordId = callRecord.WhoId != null ? callRecord.WhoId : callRecord.WhatId;
            row.customer = customerName(callRecord);
            row.phone = callRecord.Convox_Phone_Number__c;
            row.phoneLabel = maskedProcesses.contains(callRecord.Convox_Process_Name__c)
                ? maskPhone(callRecord.Convox_Phone_Number__c)
                : callRecord.Convox_Phone_Number__c;
            row.missedAt = missedAt;
            rows.add(row);
        }
        return rows;
    }

    private static List<Task> missedTasks(Id ownerId, Datetime since) {
        if (ownerId == null) {
            return [
                SELECT Id, WhoId, Who.Name, WhatId, What.Name, Convox_Phone_Number__c, Convox_Process_Name__c,
                       Convox_Call_Start_Time__c, CreatedDate
                FROM Task
                WHERE CallDisposition = 'Missed'
                    AND Convox_Phone_Number__c != null
                    AND CreatedDate >= :since
                ORDER BY CreatedDate DESC
                LIMIT 500
            ];
        }
        return [
            SELECT Id, WhoId, Who.Name, WhatId, What.Name, Convox_Phone_Number__c, Convox_Process_Name__c,
                   Convox_Call_Start_Time__c, CreatedDate
            FROM Task
            WHERE OwnerId = :ownerId
                AND CallDisposition = 'Missed'
                AND Convox_Phone_Number__c != null
                AND CreatedDate >= :since
            ORDER BY CreatedDate DESC
            LIMIT 200
        ];
    }

    private static List<Task> laterCalls(Id ownerId, Datetime since) {
        if (ownerId == null) {
            return [
                SELECT Convox_Phone_Number__c, Convox_Call_Start_Time__c, CreatedDate, CallDurationInSeconds
                FROM Task
                WHERE Convox_Call_Reference__c != null
                    AND CallDisposition != 'Missed'
                    AND Status = 'Completed'
                    AND CreatedDate >= :since
                ORDER BY CreatedDate DESC
                LIMIT 2000
            ];
        }
        return [
            SELECT Convox_Phone_Number__c, Convox_Call_Start_Time__c, CreatedDate, CallDurationInSeconds
            FROM Task
            WHERE OwnerId = :ownerId
                AND Convox_Call_Reference__c != null
                AND CallDisposition != 'Missed'
                AND Status = 'Completed'
                AND CreatedDate >= :since
            ORDER BY CreatedDate DESC
            LIMIT 200
        ];
    }

    private static String customerName(Task callRecord) {
        if (callRecord.Who != null && String.isNotBlank(callRecord.Who.Name)) return callRecord.Who.Name;
        if (callRecord.What != null && String.isNotBlank(callRecord.What.Name)) return callRecord.What.Name;
        return 'Unknown';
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

    private static String maskPhone(String phone) {
        if (String.isBlank(phone) || phone.length() <= 5) return phone;
        return phone.substring(0, 2) + 'X'.repeat(phone.length() - 6) + phone.substring(phone.length() - 4);
    }

    private static String lastTen(String value) {
        if (String.isBlank(value)) return null;
        String digits = value.replaceAll('[^0-9]', '');
        if (digits.length() == 12 && digits.startsWith('91')) digits = digits.substring(2);
        else if (digits.length() == 11 && digits.startsWith('0')) digits = digits.substring(1);
        return digits.length() >= 10 ? digits.right(10) : null;
    }
}