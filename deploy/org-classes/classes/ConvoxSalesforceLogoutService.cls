/**
 * Logs out the mapped ConVox agent after an actual Salesforce UI logout.
 * Browser refreshes and Lightning navigation never call this service.
 */
public without sharing class ConvoxSalesforceLogoutService implements Queueable, Database.AllowsCallouts {
    private static final Integer MAX_USERS_PER_JOB = 50;
    private final Set<Id> salesforceUserIds;

    public ConvoxSalesforceLogoutService(Set<Id> salesforceUserIds) {
        this.salesforceUserIds = salesforceUserIds == null ? new Set<Id>() : salesforceUserIds.clone();
    }

    public static void handleLogoutEvents(List<LogoutEventStream> events) {
        Set<Id> userIds = new Set<Id>();
        if (events != null) {
            for (LogoutEventStream logoutEvent : events) {
                if (logoutEvent.UserId != null) userIds.add(logoutEvent.UserId);
            }
        }
        if (userIds.isEmpty()) return;

        List<Id> orderedIds = new List<Id>(userIds);
        for (Integer startIndex = 0; startIndex < orderedIds.size(); startIndex += MAX_USERS_PER_JOB) {
            Set<Id> chunk = new Set<Id>();
            Integer endIndex = Math.min(startIndex + MAX_USERS_PER_JOB, orderedIds.size());
            for (Integer index = startIndex; index < endIndex; index++) chunk.add(orderedIds[index]);
            System.enqueueJob(new ConvoxSalesforceLogoutService(chunk));
        }
    }

    public void execute(QueueableContext context) {
        if (salesforceUserIds.isEmpty()) return;

        List<Convox_User__c> agents = [
            SELECT Id, Convox_User_Id__c
            FROM Convox_User__c
            WHERE Salesforce_User__c IN :salesforceUserIds
              AND Convox_User_Id__c != null
        ];
        if (agents.isEmpty()) return;

        List<Convox_User_Session__c> sessions = [
            SELECT Id, Name, Convox_User_name__c, login_time__c,
                   Agent_Status__c, Agent_Status_Reason__c,
                   Convox_User_name__r.Convox_User_Id__c
            FROM Convox_User_Session__c
            WHERE Is_logged_in__c = true
              AND Convox_User_name__c IN :agents
        ];

        String endpoint;
        try {
            endpoint = ConvoxSettingsUtil.getNamedEndpoint('/ConVoxCCS/rest/sfdc/api/v1/users');
        } catch (Exception ignored) {
            return;
        }
        Set<Id> loggedOutAgentIds = new Set<Id>();

        for (Convox_User__c agent : agents) {
            try {
                HttpRequest request = new HttpRequest();
                request.setEndpoint(endpoint);
                request.setMethod('POST');
                request.setHeader('Content-Type', 'application/json');
                ConvoxSettingsUtil.applyCtiHeaders(request);
                request.setTimeout(120000);
                request.setBody(JSON.serialize(new Map<String, Object>{
                    'action' => 'LOGOUTUSER',
                    'userid' => agent.Convox_User_Id__c,
                    'refno' => String.valueOf(System.currentTimeMillis())
                }));

                HttpResponse response = ConvoxApiLog.send(request, 'Logout');
                if (response.getStatusCode() == 200 && isSuccessfulLogout(response.getBody())) {
                    loggedOutAgentIds.add(agent.Id);
                }
            } catch (Exception ignored) {
                // Preserve the active session when the remote logout fails so an
                // administrator can diagnose or retry it safely.
            }
        }

        List<Convox_User_Session__c> successfullyLoggedOut = new List<Convox_User_Session__c>();
        for (Convox_User_Session__c session : sessions) {
            if (loggedOutAgentIds.contains(session.Convox_User_name__c)) {
                successfullyLoggedOut.add(session);
            }
        }

        archiveAndDelete(successfullyLoggedOut);
    }

    private static Boolean isSuccessfulLogout(String responseBody) {
        if (String.isBlank(responseBody)) return false;
        try {
            Map<String, Object> payload = (Map<String, Object>)JSON.deserializeUntyped(responseBody);
            String status = String.valueOf(payload.get('STATUS'));
            return status == 'LO000' || status == 'LO004';
        } catch (Exception ignored) {
            return false;
        }
    }

    private static void archiveAndDelete(List<Convox_User_Session__c> sessions) {
        if (sessions.isEmpty()) return;
        List<Convox_User_Session_History__c> historyRecords = new List<Convox_User_Session_History__c>();
        for (Convox_User_Session__c session : sessions) {
            historyRecords.add(new Convox_User_Session_History__c(
                Name = session.Name,
                Convox_User_name__c = session.Convox_User_name__c,
                login_time__c = session.login_time__c,
                logout_time__c = System.now(),
                Is_logged_in__c = false,
                Agent_Status__c = session.Agent_Status__c,
                Agent_Status_Reason__c = session.Agent_Status_Reason__c
            ));
        }

        Database.SaveResult[] insertResults = Database.insert(historyRecords, false);
        List<Convox_User_Session__c> sessionsToDelete = new List<Convox_User_Session__c>();
        for (Integer index = 0; index < insertResults.size(); index++) {
            if (insertResults[index].isSuccess()) sessionsToDelete.add(sessions[index]);
        }
        if (!sessionsToDelete.isEmpty()) Database.delete(sessionsToDelete, false);
    }
}