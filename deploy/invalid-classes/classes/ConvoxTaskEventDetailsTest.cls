@IsTest
private class ConvoxTaskEventDetailsTest {
    @IsTest static void savesDetailsAndPreservesThemOnBlankUpdates() {
        Map<String,Object> body = new Map<String,Object>{'agentId'=>'detail-agent','agentStatus'=>'WRAPUP','callHitRefNumber'=>'DETAIL-CALL','agentStatusReason'=>'Completed','convoxActionId'=>'886','convoxLeadId'=>'41','oncallQueueId'=>'7','convoxHoldFlag'=>'0','convoxMuteFlag'=>'1','transferType'=>'external','lastUpdatedTime'=>'2026-11-05 10:00:00','traversePath'=>'Sales > Support','feedbackIvrId'=>'9','isTransferred'=>'1'};
        AgentStatusUpdateEventHandler.process(new List<AgentStatusUpdate__e>{new AgentStatusUpdate__e(Payload__c=JSON.serialize(body))});
        body.put('transferType',''); body.put('convoxActionId','');
        AgentStatusUpdateEventHandler.process(new List<AgentStatusUpdate__e>{new AgentStatusUpdate__e(Payload__c=JSON.serialize(body))});
        List<Task> rows=[SELECT Convox_Action_Id__c,Convox_Hold_State__c,Convox_Mute_State__c,Convox_Transfer_Type__c,Convox_Transfer_Path__c,Convox_Feedback_IVR__c,Convox_Is_Transferred__c FROM Task WHERE Convox_Call_Reference__c='DETAIL-CALL'];
        Assert.areEqual(1,rows.size());
        Assert.areEqual('886',rows[0].Convox_Action_Id__c);
        Assert.areEqual('0',rows[0].Convox_Hold_State__c);
        Assert.areEqual('1',rows[0].Convox_Mute_State__c);
        Assert.areEqual('external',rows[0].Convox_Transfer_Type__c);
        Assert.areEqual('Sales > Support',rows[0].Convox_Transfer_Path__c);
        Assert.areEqual('9',rows[0].Convox_Feedback_IVR__c);
        Assert.isTrue(rows[0].Convox_Is_Transferred__c);
    }
    @IsTest static void longWebhookValuesAreCutToFieldLength() {
        String longText = 'X'.repeat(300);
        Map<String,Object> body = new Map<String,Object>{'agentId'=>'detail-agent','agentStatus'=>'WRAPUP','callHitRefNumber'=>'LONG-CALL',
            'completedBy'=>longText,'did'=>longText,'callMode'=>longText,'queueName'=>longText,'transferType'=>longText};
        AgentStatusUpdateEventHandler.process(new List<AgentStatusUpdate__e>{new AgentStatusUpdate__e(Payload__c=JSON.serialize(body))});
        Task row = [SELECT Convox_Completed_By__c, Convox_DID__c, Convox_Queue_Name__c, Convox_Transfer_Type__c FROM Task WHERE Convox_Call_Reference__c='LONG-CALL'];
        Assert.areEqual(Schema.sObjectType.Task.fields.Convox_Completed_By__c.getLength(), row.Convox_Completed_By__c.length());
        Assert.areEqual(Schema.sObjectType.Task.fields.Convox_DID__c.getLength(), row.Convox_DID__c.length());
        Assert.areEqual(Schema.sObjectType.Task.fields.Convox_Queue_Name__c.getLength(), row.Convox_Queue_Name__c.length());
        Assert.areEqual(255, row.Convox_Transfer_Type__c.length());
    }
    @IsTest static void breakWithoutReferenceDoesNotCreateTask() {
        AgentStatusUpdateEventHandler.process(new List<AgentStatusUpdate__e>{new AgentStatusUpdate__e(Payload__c='{"agentId":"detail-agent","agentStatus":"BREAK","callHitRefNumber":""}')});
        Assert.areEqual(0,[SELECT COUNT() FROM Task]);
    }
}