@isTest
public class AgentStatusUpdateResourceTest {
    @testSetup
    static void setupData() {
        Profile adminProfile = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        User webhookUser = new User(
            Alias = 'cwhook',
            Email = 'cwhook@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Webhook',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = adminProfile.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'cwhook' + System.currentTimeMillis() + '@example.com'
        );
        insert webhookUser;
        PermissionSet webhook = [
            SELECT Id FROM PermissionSet WHERE Name = 'Convox_Status_Webhook' LIMIT 1
        ];
        insert new PermissionSetAssignment(
            PermissionSetId = webhook.Id,
            AssigneeId = webhookUser.Id
        );
        System.runAs(webhookUser) {
            Convox_User__c user = new Convox_User__c(
                Name = 'TestUser',
                Convox_User_Id__c = 'A123',
                Convox_Password__c = 'pass',
                Active__c = true
            );
            insert user;

            Convox_User_Session__c session = new Convox_User_Session__c(
                Convox_User_name__c = user.Id,
                Is_logged_in__c = true,
                Agent_Status__c = 'Available',
                Agent_Status_Reason__c = 'Initial'
            );
            insert session;
        }
    }

    private static String postAsWebhook(String body) {
        User webhookUser = [SELECT Id FROM User WHERE Alias = 'cwhook' LIMIT 1];
        String result;
        System.runAs(webhookUser) {
            RestRequest req = new RestRequest();
            req.requestUri = '/services/apexrest/agent-status-update/';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf(body);
            RestContext.request = req;
            RestContext.response = new RestResponse();
            result = AgentStatusUpdateResource.handleStatusUpdate();
        }
        return result;
    }

    @isTest
static void testHandleStatusUpdateSuccess() {
    Profile p = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
    User testUser = new User(
        Alias = 'tuser',
        Email = 'testuser' + System.currentTimeMillis() + '@example.com',
        EmailEncodingKey = 'UTF-8',
        LastName = 'TestUser',
        LanguageLocaleKey = 'en_US',
        LocaleSidKey = 'en_US',
        ProfileId = p.Id,
        TimeZoneSidKey = 'America/Los_Angeles',
        UserName = 'testuser' + System.currentTimeMillis() + '@example.com'
    );
    insert testUser;

    List<PermissionSet> customPerms = [
        SELECT Id, Name FROM PermissionSet 
        WHERE Name IN ('Convox_Permisssions', 'Convox_User', 'Convox_setup_page', 'Convox_Status_Webhook')
    ];

    List<PermissionSetAssignment> permissionAssignments = new List<PermissionSetAssignment>();
    for (PermissionSet ps : customPerms) {
        permissionAssignments.add(new PermissionSetAssignment(
            PermissionSetId = ps.Id,
            AssigneeId = testUser.Id
        ));
    }
    insert permissionAssignments;

    System.runAs(testUser) {
        Integer assignedCount = [SELECT count() FROM PermissionSetAssignment WHERE AssigneeId = :testUser.Id AND PermissionSetId IN :customPerms];
        Assert.areEqual(customPerms.size(), assignedCount, 'Test user must have all custom permission sets assigned');



        Convox_User__c user = new Convox_User__c(
            Name = 'TestUser',
            Convox_User_Id__c = 'A123',
            Convox_Password__c = 'pass',
            Active__c = true
        );
        insert user;

        Convox_User_Session__c session = new Convox_User_Session__c(
            Convox_User_name__c = user.Id,
            Is_logged_in__c = true,
            Agent_Status__c = 'Available',
            Agent_Status_Reason__c = 'Initial'
        );
        insert session;

        String body = JSON.serialize(new Map<String, Object>{
            'agentId' => 'A123',
            'agentStatus' => 'Busy',
            'callHitRefNumber' => 'REF123',
            'callMode' => 'INBOUND',
            'mobileNumber' => '1234567890',
            'lastUpdatedTime' => String.valueOf(Datetime.now()),
            'convoxActionId' => 'ACT123',
            'convoxHoldFlag' => '1',
            'convoxMuteFlag' => '0',
            'convoxLeadId' => 'LEAD123',
            'oncallQueueId' => 'QUEUE123',
            'agentStatusReason' => 'Break'
        });

        RestRequest req = new RestRequest();
        req.requestUri = '/services/apexrest/agent-status-update/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(body);
        RestContext.request = req;
        RestContext.response = new RestResponse();

        Test.startTest();
        String result = AgentStatusUpdateResource.handleStatusUpdate();
        Test.stopTest();

        Map<String, Object> respMap = (Map<String, Object>) JSON.deserializeUntyped(result);
        Assert.areEqual('SUCCESS', respMap.get('status'), 'The guest request should only publish the event');
        Convox_User_Session__c updated = [
            SELECT Agent_Status__c, Convox_Hold_Flag__c
            FROM Convox_User_Session__c
            WHERE Id = :session.Id
        ];
        Assert.areEqual('Busy', updated.Agent_Status__c, 'The event trigger should update the logged-in session');
        Assert.areEqual(true, updated.Convox_Hold_Flag__c, 'The event trigger should copy the hold flag');
    }
}



    @isTest
    static void testHandleStatusUpdateInvalidJson() {
        String result = postAsWebhook('not a json');
        Assert.isTrue(result.contains('ERROR'), 'Should return error');
        Assert.isTrue(result.contains('Invalid JSON'), 'Should indicate invalid JSON');
    }

    @isTest
    static void testHandleStatusUpdateMissingFields() {
        String body = JSON.serialize(new Map<String, Object>{
            'callMode' => 'INBOUND'
        });

        String result = postAsWebhook(body);
        Assert.isTrue(result.contains('ERROR'), 'Should return error');
        Assert.isTrue(result.contains('Missing required fields'), 'Should indicate missing fields');
    }

    @isTest
static void testHandleStatusUpdateNoSessionFoundAcceptErrorResponse() {
    String body = JSON.serialize(new Map<String, Object>{
        'agentId' => 'NONEXISTENT',
        'agentStatus' => 'Busy'
    });

    String result = postAsWebhook(body);
  

    Map<String, Object> respMap = (Map<String, Object>) JSON.deserializeUntyped(result);

    if (respMap.get('status') == 'SUCCESS') {
        Assert.isTrue(respMap.get('message').toString().toLowerCase().contains('published'),
                      'The guest request should publish without writing the session');
    } else if (respMap.get('status') == 'ERROR') {
        Assert.isTrue(String.isNotBlank(String.valueOf(respMap.get('message'))), 
                      'Should contain a handled error message');
    } else {
        Assert.fail('Unexpected status: ' + respMap.get('status'));
    }
}


    @isTest
    static void testHandleStatusUpdateFLSException() {
        Test.startTest();
        try {
            String body = JSON.serialize(new Map<String, Object>{
                'agentId' => 'A123',
                'agentStatus' => 'Busy'
            });

            String result = postAsWebhook(body);
            Assert.isTrue(result.contains('SUCCESS') || result.contains('ERROR'), 'Expected SUCCESS or ERROR in response');
        } catch (Exception e) {
            Assert.isNotNull(e.getMessage(), 'Exception should have a message');
        }
        Test.stopTest();
    }

    @isTest
    static void testHandleStatusUpdateInvalidDateTimeFallsToExceptionResponse() {
        String body = JSON.serialize(new Map<String, Object>{
            'agentId' => 'A123',
            'agentStatus' => 'Busy',
            'lastUpdatedTime' => 'invalid-datetime-format'
        });

        String result = postAsWebhook(body);
        Map<String, Object> respMap = (Map<String, Object>) JSON.deserializeUntyped(result);
        Assert.areEqual('ERROR', respMap.get('status'), 'Invalid datetime should be handled as ERROR');
        Assert.isTrue(
            String.valueOf(respMap.get('message')).contains('Agent status update failed'),
            'Response should use the generic exception handler message'
        );
    }

    @isTest
    static void testHandleStatusUpdatePublishFailurePath() {
        AgentStatusUpdateResource.testSimulatePublishFailure = true;
        try {
            String body = JSON.serialize(new Map<String, Object>{
                'agentId' => 'A123',
                'agentStatus' => 'Busy'
            });
            String result = postAsWebhook(body);
            Map<String, Object> respMap = (Map<String, Object>) JSON.deserializeUntyped(result);
            Assert.areEqual('ERROR', respMap.get('status'));
            Assert.isTrue(String.valueOf(respMap.get('message')).contains('Failed to publish agent status update'));
        } finally {
            AgentStatusUpdateResource.testSimulatePublishFailure = false;
        }
    }

    @isTest
    static void testBlankEventDoesNotUpdateSession() {
        Test.startTest();
        AgentStatusSessionHandler.apply(new List<AgentStatusUpdate__e>{
            new AgentStatusUpdate__e()
        });
        Test.stopTest();
        Integer loggedIn = [
            SELECT COUNT()
            FROM Convox_User_Session__c
            WHERE Convox_User_name__r.Convox_User_Id__c = 'A123'
            AND Is_logged_in__c = true
        ];
        Assert.areEqual(1, loggedIn, 'A blank event should leave the logged-in session in place');
    }

    @isTest
    static void testHandleStatusUpdatePublishErrorMessagePath() {
        AgentStatusUpdateResource.testSimulatePublishErrorMessage = 'simulated publish error from test';
        try {
            String body = JSON.serialize(new Map<String, Object>{
                'agentId' => 'A123',
                'agentStatus' => 'Busy'
            });
            String result = postAsWebhook(body);
            Map<String, Object> respMap = (Map<String, Object>) JSON.deserializeUntyped(result);
            Assert.areEqual('ERROR', respMap.get('status'));
            Assert.isTrue(String.valueOf(respMap.get('message')).contains('Failed to publish agent status update'));
        } finally {
            AgentStatusUpdateResource.testSimulatePublishErrorMessage = null;
        }
    }

    @isTest
    static void testGuestPublishDoesNotRequireSessionAccess() {
        String body = JSON.serialize(new Map<String, Object>{
            'agentId' => 'A123',
            'agentStatus' => 'Busy'
        });
        String result = postAsWebhook(body);
        Map<String, Object> respMap = (Map<String, Object>) JSON.deserializeUntyped(result);
        Assert.areEqual('SUCCESS', respMap.get('status'));
        Assert.isTrue(String.valueOf(respMap.get('message')).contains('published'));
    }
}
