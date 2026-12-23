/**
 * Applies a published agent-status event to the logged-in session.
 * Runs from the platform-event trigger, not from the site guest request.
 * The trigger user cannot use USER_MODE here: the automated process user
 * cannot see the agent session under user-mode sharing. Field access is
 * checked before the query and again before the update.
 */
public with sharing class AgentStatusSessionHandler {
    public static void apply(List<AgentStatusUpdate__e> events) {
        if (events == null || events.isEmpty() || !canReadSession() || !canUpdateSession()) {
            return;
        }
        Map<String, AgentStatusUpdate__e> latestByAgent = new Map<String, AgentStatusUpdate__e>();
        for (AgentStatusUpdate__e eventRecord : events) {
            if (eventRecord == null || String.isBlank(eventRecord.Agent_Id__c) || String.isBlank(eventRecord.Agent_Status__c)) {
                continue;
            }
            latestByAgent.put(eventRecord.Agent_Id__c, eventRecord);
        }
        if (latestByAgent.isEmpty()) {
            return;
        }
        if (!canReadSession()) {
            return;
        }
        List<Convox_User_Session__c> sessions;
        try {
            sessions = [
                SELECT Id, Convox_User_name__r.Convox_User_Id__c
                FROM Convox_User_Session__c
                WHERE Convox_User_name__r.Convox_User_Id__c IN :latestByAgent.keySet()
                AND Is_logged_in__c = true
            ];
        } catch (QueryException e) {
            return;
        }
        List<Convox_User_Session__c> updates = new List<Convox_User_Session__c>();
        for (Convox_User_Session__c session : sessions) {
            AgentStatusUpdate__e eventRecord = latestByAgent.get(session.Convox_User_name__r.Convox_User_Id__c);
            if (eventRecord == null) {
                continue;
            }
            session.Is_logged_in__c = true;
            session.Agent_Status__c = eventRecord.Agent_Status__c;
            session.Agent_Status_Reason__c = eventRecord.Agent_Status_Reason__c;
            session.Convox_Action_ID__c = eventRecord.Convox_Action_ID__c;
            session.Convox_Customer_Number__c = eventRecord.Mobile_Number__c;
            session.Convox_Last_Updated_Time__c = eventRecord.Last_Updated_Time__c;
            session.Convox_Call_Hit_Reference_No__c = eventRecord.Call_Hit_reference_Number__c;
            session.Convox_Call_Mode__c = eventRecord.Call_Mode__c;
            session.Convox_Lead_ID__c = eventRecord.Convox_Lead_ID__c;
            session.Convox_Oncall_Queue_ID__c = eventRecord.Oncall_Queue_ID__c;
            session.Convox_Hold_Flag__c = eventRecord.Convox_Hold_Flag__c;
            session.Convox_Mute_Flag__c = eventRecord.Convox_Mute_Flag__c;
            updates.add(session);
        }
        if (updates.isEmpty() || !canUpdateSession()) {
            return;
        }
        List<Convox_User_Session__c> safeUpdates = Security.stripInaccessible(
            AccessType.UPDATABLE,
            updates
        ).getRecords();
        if (!safeUpdates.isEmpty()) {
            Database.update(safeUpdates, false);
        }
    }

    private static Boolean canReadSession() {
        return Schema.sObjectType.Convox_User_Session__c.isAccessible()
            && Schema.sObjectType.Convox_User_Session__c.fields.Is_logged_in__c.isAccessible()
            && Schema.sObjectType.Convox_User_Session__c.fields.Convox_User_name__c.isAccessible()
            && Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible();
    }

    private static Boolean canUpdateSession() {
        Map<String, Schema.SObjectField> fields = Schema.sObjectType.Convox_User_Session__c.fields.getMap();
        String[] required = new String[]{
            'Is_logged_in__c', 'Agent_Status__c', 'Agent_Status_Reason__c', 'Convox_Action_ID__c',
            'Convox_Customer_Number__c', 'Convox_Last_Updated_Time__c', 'Convox_Call_Hit_Reference_No__c',
            'Convox_Call_Mode__c', 'Convox_Lead_ID__c', 'Convox_Oncall_Queue_ID__c',
            'Convox_Hold_Flag__c', 'Convox_Mute_Flag__c', 'Convox_User_name__c'
        };
        for (String fieldName : required) {
            Schema.SObjectField fieldToken = fields.get(fieldName);
            if (fieldToken == null
                || !fieldToken.getDescribe().isAccessible()
                || !fieldToken.getDescribe().isUpdateable()) {
                return false;
            }
        }
        return Schema.sObjectType.Convox_User_Session__c.isAccessible()
            && Schema.sObjectType.Convox_User_Session__c.isUpdateable()
            && Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible();
    }
}
