@IsTest
private class ConvoxCallHistoryControllerTest {
    @IsTest static void includesCompleteQaSummaryInCallReport() {
        User reviewer = makeUser('qareview');
        insert reviewer;
        insert new PermissionSetAssignment(AssigneeId=reviewer.Id,
            PermissionSetId=[SELECT Id FROM PermissionSet WHERE Name='Convox_User' LIMIT 1].Id);
        System.runAs(reviewer) {
        Assert.isTrue(Schema.sObjectType.Convox_QA_Result__c.isAccessible(), 'QA report reader requires object access.');
        Assert.isTrue(Schema.sObjectType.Convox_QA_Result__c.fields.QA_Call_Summary__c.isAccessible(), 'QA report reader requires summary access.');
        Task callTask = new Task(Subject='QA report call', Status='Completed', Priority='Normal', Convox_Call_Reference__c='REPORT-QA');
        insert callTask;
        String summary = '';
        for (Integer index=0; index<40; index++) summary += 'Quality review segment ' + index + '. ';
        insert new Convox_QA_Result__c(Call_Reference__c='REPORT-QA', Task_Record_Id__c=String.valueOf(callTask.Id), QA_Call_Summary__c=summary);
        List<Map<String,Object>> rows = ConvoxCallHistoryController.getCalls(5, null, null);
        Assert.areEqual(1, rows.size());
        String actualSummary = (String)rows[0].get('Convox_QA_Call_Summary__c');
        Assert.isNotNull(actualSummary, 'The authorized report reader must receive the saved QA summary.');
        Assert.areEqual(summary.trim(), actualSummary.trim(), 'Report must read the full summary in the managed namespace.');
        }
    }

    private static User makeUser(String key) {
        return new User(
            Alias=key.left(8), Email=key + '@example.com',
            EmailEncodingKey='UTF-8', LastName=key,
            LanguageLocaleKey='en_US', LocaleSidKey='en_US',
            ProfileId=UserInfo.getProfileId(), TimeZoneSidKey='America/Los_Angeles',
            Username=key + '.' + System.now().getTime() + '@example.com'
        );
    }

    @IsTest static void myDayCountsTodayAndTheNextCallback() {
        insert new Task(
            Subject = 'Outbound call', Status = 'Completed', Priority = 'Normal',
            Convox_Call_Reference__c = 'DAY-1', Convox_Phone_Number__c = '8885912145',
            Convox_Call_Start_Time__c = System.now()
        );
        insert new Task(
            Subject = 'Inbound call', Status = 'Completed', Priority = 'Normal', CallDisposition = 'Missed',
            Convox_Call_Reference__c = 'DAY-2', Convox_Phone_Number__c = '9502586032',
            Convox_Call_Start_Time__c = System.now()
        );
        insert new Task(
            Subject = 'Outbound call', Status = 'Completed', Priority = 'Normal',
            Convox_Call_Reference__c = 'DAY-3', Convox_Phone_Number__c = '9676824652',
            ActivityDate = Date.today().addDays(1),
            Description = 'Follow-up: ' + String.valueOf(Date.today().addDays(1)) + ' 10:00:00',
            Convox_Call_Start_Time__c = System.now()
        );
        Test.startTest();
        ConvoxCallHistoryController.MyDay day = ConvoxCallHistoryController.myDay();
        Test.stopTest();
        Assert.areEqual(3, day.callsToday);
        Assert.areEqual(1, day.missedToday);
        Assert.areEqual('9676824652', day.nextPhone);
        Assert.isTrue(day.nextWhen.startsWith('Tomorrow'));
    }

    @IsTest static void returnsOnlySynchronizedCalls() {
        insert new Task(Subject='Call', Status='Completed', Priority='Normal', Convox_Call_Reference__c='HISTORY-1', CallType='Inbound');
        insert new Task(Subject='Other', Status='Not Started', Priority='Normal');
        Test.startTest();
        List<Map<String, Object>> rows = ConvoxCallHistoryController.getCalls(5, null, null);
        Test.stopTest();
        Assert.areEqual(1, rows.size());
        Assert.areEqual('Call', rows[0].get('Subject'));
        ConvoxCallHistoryController.FilterOptions options = ConvoxCallHistoryController.getFilterOptions();
        Assert.isTrue(options.agents.size() > 0);
    }

    @IsTest static void masksCallHistoryWhenProcessMaskingIsOn() {
        insert new Process__c(
            Name = 'MaskHist',
            convox_Process_Name__c = 'MaskHist',
            Process_Type__c = 'manual',
            Process_Description__c = 'Masking test',
            List_Selection__c = 'Serial',
            Number_Masking__c = true
        );
        insert new Task(
            Subject = 'Outbound call',
            Status = 'Completed',
            Priority = 'Normal',
            Convox_Call_Reference__c = 'MASK-HIST-1',
            Convox_Process_Name__c = 'MaskHist',
            Convox_Phone_Number__c = '9876543210'
        );
        Test.startTest();
        List<Map<String, Object>> rows = ConvoxCallHistoryController.getCalls(5, null, null);
        Test.stopTest();
        Assert.isTrue(!rows.isEmpty(), 'No calls returned');
        Map<String, Object> masked = null;
        for (Map<String, Object> row : rows) {
            if (row.values().contains('MASK-HIST-1')) masked = row;
        }
        Assert.isNotNull(masked, 'keys=' + String.join(new List<String>(rows[0].keySet()), ','));
        Object phone = masked.get('Convox_Phone_Number__c');
        if (phone == null) phone = masked.get('ConVoxCCS__Convox_Phone_Number__c');
        Assert.areEqual('98XXXX3210', phone);
    }

    @IsTest static void returnsCurrentAgentStatuses() {
        Convox_User__c agent = new Convox_User__c(
            Name='Report Agent', Convox_User_Id__c='REPORT-A1', Convox_Password__c='test-password',
            salesforce_user__c=UserInfo.getUserId()
        );
        insert agent;
        insert new Convox_User_Session__c(
            Name='REPORT-SESSION', Convox_User_name__c=agent.Id,
            Agent_Status__c='ONCALL', Agent_Status_Reason__c='Customer call',
            Convox_Process_Name__c='UAT', Convox_Agent_Number__c='1001',
            Convox_Customer_Number__c='9876543210',
            Convox_Call_Hit_Reference_No__c='STATUS-REPORT-1',
            Convox_Last_Updated_Time__c=System.now(), Is_logged_in__c=true
        );
        Test.startTest();
        List<Map<String, Object>> statuses = ConvoxCallHistoryController.getAgentStatuses();
        Test.stopTest();
        Assert.areEqual(1, statuses.size());
        Assert.areEqual('REPORT-A1', statuses[0].get('ConvoxAgentId'));
    }

    @IsTest static void returnsAgentStatusTimeline() {
        Convox_User__c agent = new Convox_User__c(Name='Timeline Agent', Convox_User_Id__c='TIME-A1',
            Convox_Password__c='test-password', salesforce_user__c=UserInfo.getUserId());
        insert agent;
        insert new Convox_User_Session_History__c(Name='Timeline event', Convox_User_name__c=agent.Id,
            Agent_Status__c='IDLE', Agent_Status_Reason__c='Ready', Convox_Process_Name__c='UAT',
            Convox_Call_Hit_Reference_No__c='TIME-REF-1', Convox_Last_Updated_Time__c=System.now(), Is_logged_in__c=true);
        Test.startTest();
        List<Map<String, Object>> timeline = ConvoxCallHistoryController.getAgentStatusTimeline();
        Test.stopTest();
        Assert.areEqual(1, timeline.size());
        Assert.areEqual('TIME-A1', timeline[0].get('ConvoxAgentId'));
    }
}