@IsTest
private class ConvoxOutboundListControllerTest {
    @IsTest
    static void listsTheAgentsLeads() {
        insert new Lead(LastName = 'Ready', Company = 'ConVox', Phone = '8885912145');
        Test.startTest();
        List<ConvoxOutboundListController.LeadRow> rows = ConvoxOutboundListController.listLeads();
        Test.stopTest();
        Assert.areEqual(1, rows.size());
        Assert.areEqual('8885912145', rows[0].phone);
        Assert.areEqual('ConVox', rows[0].company);
    }

    @IsTest
    static void keepsAnUnansweredMissAndHidesOneThatWasAnswered() {
        Lead waiting = new Lead(LastName = 'Waiting', Company = 'ConVox', Phone = '8885912145');
        Lead reached = new Lead(LastName = 'Reached', Company = 'ConVox', Phone = '9502586032');
        insert new List<Lead>{ waiting, reached };
        insert new Task(
            Subject = 'Inbound call',
            Status = 'Completed',
            Priority = 'Normal',
            WhoId = waiting.Id,
            CallDisposition = 'Missed',
            Convox_Call_Reference__c = 'MISS-1',
            Convox_Phone_Number__c = '8885912145',
            Convox_Call_Start_Time__c = System.now().addMinutes(-30)
        );
        insert new Task(
            Subject = 'Inbound call',
            Status = 'Completed',
            Priority = 'Normal',
            WhoId = reached.Id,
            CallDisposition = 'Missed',
            Convox_Call_Reference__c = 'MISS-2',
            Convox_Phone_Number__c = '9502586032',
            Convox_Call_Start_Time__c = System.now().addMinutes(-20)
        );
        insert new Task(
            Subject = 'Outbound call',
            Status = 'Completed',
            Priority = 'Normal',
            WhoId = reached.Id,
            CallDisposition = 'Answered',
            CallDurationInSeconds = 45,
            Convox_Call_Reference__c = 'BACK-2',
            Convox_Phone_Number__c = '9502586032',
            Convox_Call_Start_Time__c = System.now().addMinutes(-5)
        );
        Test.startTest();
        List<ConvoxOutboundListController.MissedRow> rows = ConvoxOutboundListController.listMissed();
        Test.stopTest();
        Assert.areEqual(1, rows.size());
        Assert.areEqual('8885912145', rows[0].phone);
        Assert.areEqual(waiting.Id, rows[0].recordId);
        Assert.areEqual('Waiting', rows[0].customer);
    }
}