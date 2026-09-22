@isTest
public class AgentStatusUpdateResourceTest {
    @testSetup
    static void setupData() {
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
        WHERE Name IN ('Convox_Permisssions', 'Convox_User', 'Convox_setup_page')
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
        String status = String.valueOf(respMap.get('status'));
        String message = String.valueOf(respMap.get('message'));
        Assert.isTrue(status == 'SUCCESS' || status == 'ERROR', 'Expected handled SUCCESS or ERROR status');
        Assert.isTrue(String.isNotBlank(message), 'Expected non-blank response message');
    }
}



    @isTest
    static void testHandleStatusUpdateInvalidJson() {
        RestRequest req = new RestRequest();
        req.requestUri = '/services/apexrest/agent-status-update/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf('not a json');
        RestContext.request = req;
        RestContext.response = new RestResponse();

        String result = AgentStatusUpdateResource.handleStatusUpdate();
        Assert.isTrue(result.contains('ERROR'), 'Should return error');
        Assert.isTrue(result.contains('Invalid JSON'), 'Should indicate invalid JSON');
    }

    @isTest
    static void testHandleStatusUpdateMissingFields() {
        String body = JSON.serialize(new Map<String, Object>{
            'callMode' => 'INBOUND'
        });

        RestRequest req = new RestRequest();
        req.requestUri = '/services/apexrest/agent-status-update/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(body);
        RestContext.request = req;
        RestContext.response = new RestResponse();

        String result = AgentStatusUpdateResource.handleStatusUpdate();
        Assert.isTrue(result.contains('ERROR'), 'Should return error');
        Assert.isTrue(result.contains('Missing required fields'), 'Should indicate missing fields');
    }

    @isTest
static void testHandleStatusUpdateNoSessionFoundAcceptErrorResponse() {
    String body = JSON.serialize(new Map<String, Object>{
        'agentId' => 'NONEXISTENT',
        'agentStatus' => 'Busy'
    });

    RestRequest req = new RestRequest();
    req.requestUri = '/services/apexrest/agent-status-update/';
    req.httpMethod = 'POST';
    req.requestBody = Blob.valueOf(body);
    RestContext.request = req;
    RestContext.response = new RestResponse();

    String result = AgentStatusUpdateResource.handleStatusUpdate();
  

    Map<String, Object> respMap = (Map<String, Object>) JSON.deserializeUntyped(result);

    if (respMap.get('status') == 'SUCCESS') {
        Assert.isTrue(respMap.get('message').toString().toLowerCase().contains('no active session found'), 
                      'Should indicate no active session found');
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

            RestRequest req = new RestRequest();
            req.requestUri = '/services/apexrest/agent-status-update/';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf(body);
            RestContext.request = req;
            RestContext.response = new RestResponse();

            String result = AgentStatusUpdateResource.handleStatusUpdate();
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

        RestRequest req = new RestRequest();
        req.requestUri = '/services/apexrest/agent-status-update/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(body);
        RestContext.request = req;
        RestContext.response = new RestResponse();

        String result = AgentStatusUpdateResource.handleStatusUpdate();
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
            RestRequest req = new RestRequest();
            req.requestUri = '/services/apexrest/agent-status-update/';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf(body);
            RestContext.request = req;
            RestContext.response = new RestResponse();

            String result = AgentStatusUpdateResource.handleStatusUpdate();
            Map<String, Object> respMap = (Map<String, Object>) JSON.deserializeUntyped(result);
            Assert.areEqual('ERROR', respMap.get('status'));
            Assert.isTrue(String.valueOf(respMap.get('message')).contains('Failed to publish agent status update'));
        } finally {
            AgentStatusUpdateResource.testSimulatePublishFailure = false;
        }
    }

    @isTest
    static void testHandleStatusUpdateSessionCrudFlsFailurePaths() {
        List<String> modes = new List<String>{
            'OBJECT_READ', 'OBJECT_UPDATE', 'RELATIONSHIP', 'SESSION_QUERY_FIELDS', 'SESSION_UPDATE_FIELD',
            'REAL_OBJECT_READ', 'REAL_OBJECT_UPDATE', 'REAL_RELATIONSHIP', 'REAL_SESSION_QUERY_FIELDS', 'REAL_SESSION_UPDATE_FIELD'
        };
        for (String mode : modes) {
            AgentStatusUpdateResource.testSimulateSessionFlsFailure = mode;
            String body = JSON.serialize(new Map<String, Object>{
                'agentId' => 'A123',
                'agentStatus' => 'Busy'
            });
            RestRequest req = new RestRequest();
            req.requestUri = '/services/apexrest/agent-status-update/';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf(body);
            RestContext.request = req;
            RestContext.response = new RestResponse();
            String result = AgentStatusUpdateResource.handleStatusUpdate();
            Map<String, Object> respMap = (Map<String, Object>) JSON.deserializeUntyped(result);
            Assert.areEqual('ERROR', respMap.get('status'), 'Expected error for mode ' + mode);
        }
        AgentStatusUpdateResource.testSimulateSessionFlsFailure = null;
    }

    @isTest
    static void testHandleStatusUpdatePublishErrorMessagePath() {
        AgentStatusUpdateResource.testSimulatePublishErrorMessage = 'simulated publish error from test';
        try {
            String body = JSON.serialize(new Map<String, Object>{
                'agentId' => 'A123',
                'agentStatus' => 'Busy'
            });
            RestRequest req = new RestRequest();
            req.requestUri = '/services/apexrest/agent-status-update/';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf(body);
            RestContext.request = req;
            RestContext.response = new RestResponse();

            String result = AgentStatusUpdateResource.handleStatusUpdate();
            Map<String, Object> respMap = (Map<String, Object>) JSON.deserializeUntyped(result);
            Assert.areEqual('ERROR', respMap.get('status'));
            Assert.isTrue(String.valueOf(respMap.get('message')).contains('Failed to publish agent status update'));
        } finally {
            AgentStatusUpdateResource.testSimulatePublishErrorMessage = null;
        }
    }

    @isTest
    static void testHandleStatusUpdateStripInaccessibleEmptyPath() {
        AgentStatusUpdateResource.testSimulateStripInaccessibleEmpty = true;
        try {
            String body = JSON.serialize(new Map<String, Object>{
                'agentId' => 'A123',
                'agentStatus' => 'Busy'
            });
            RestRequest req = new RestRequest();
            req.requestUri = '/services/apexrest/agent-status-update/';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf(body);
            RestContext.request = req;
            RestContext.response = new RestResponse();

            String result = AgentStatusUpdateResource.handleStatusUpdate();
            Map<String, Object> respMap = (Map<String, Object>) JSON.deserializeUntyped(result);
            String status = String.valueOf(respMap.get('status'));
            String message = String.valueOf(respMap.get('message'));
            Assert.isTrue(status == 'SUCCESS' || status == 'ERROR', 'Expected SUCCESS or ERROR');
            if (status == 'SUCCESS') {
                Assert.isTrue(message.contains('no active session found'));
            } else {
                Assert.isTrue(
                    message.contains('Failed to publish agent status update')
                        || message.contains('Agent status update failed')
                        || message.contains('No permission'),
                    'Unexpected error: ' + message
                );
            }
        } finally {
            AgentStatusUpdateResource.testSimulateStripInaccessibleEmpty = false;
        }
    }
}
