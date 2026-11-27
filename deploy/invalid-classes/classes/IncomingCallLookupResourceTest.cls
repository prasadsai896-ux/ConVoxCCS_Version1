@IsTest
private class IncomingCallLookupResourceTest {
    @TestSetup
    static void data() {
        Lead lead = new Lead(LastName = 'Incoming Caller', Company = 'ConVox', Phone = '9876543210');
        insert lead;
        insert new Account(Name = 'Priority Account', Phone = '9876543210');
        insert new Convox_User__c(
            Name = 'Incoming Agent',
            Convox_User_Id__c = 'agent-101',
            Convox_Password__c = 'Unit-Test-Only-Password',
            salesforce_user__c = UserInfo.getUserId(),
            Active__c = true
        );
    }

    @IsTest
    static void honorsConfiguredObjectPriority() {
        IncomingCallLookupResource.testConfiguration = new List<IncomingCallLookupResource.LookupConfig>{
            new IncomingCallLookupResource.LookupConfig('Account', 'Phone'),
            new IncomingCallLookupResource.LookupConfig('Lead', 'Phone,MobilePhone')
        };
        IncomingCallLookupResource.LookupRequest input = new IncomingCallLookupResource.LookupRequest();
        input.phoneNumber = '9876543210';
        input.callId = 'call-priority';
        IncomingCallLookupResource.LookupResponse result = IncomingCallLookupResource.performLookup(input);
        Assert.areEqual('MATCHED', result.status);
        Assert.areEqual('Account', result.objectApiName, 'First enabled configuration must win.');
    }

    @IsTest
    static void returnsMappedLead() {
        insert new Lead(
            LastName = 'Lead Only Caller',
            Company = 'ConVox',
            Phone = '9123456780'
        );
        IncomingCallLookupResource.LookupRequest input = new IncomingCallLookupResource.LookupRequest();
        input.phoneNumber = '+91 91234 56780';
        input.did = '1800123456';
        input.callId = 'call-001';
        Test.startTest();
        IncomingCallLookupResource.LookupResponse result = IncomingCallLookupResource.performLookup(input);
        Test.stopTest();
        Assert.areEqual('MATCHED', result.status);
        Assert.areEqual('Lead', result.objectApiName);
        Assert.areEqual('agent-101', result.convoxAgentId);
    }

    @IsTest
    static void matchesFormattedStoredPhone() {
        insert new Account(Name = 'Formatted Phone', Phone = '+91 86867 90156');
        IncomingCallLookupResource.testConfiguration = new List<IncomingCallLookupResource.LookupConfig>{
            new IncomingCallLookupResource.LookupConfig('Account', 'Phone')
        };
        IncomingCallLookupResource.LookupRequest input = new IncomingCallLookupResource.LookupRequest();
        input.phoneNumber = '8686790156';
        input.callId = 'call-formatted';
        IncomingCallLookupResource.LookupResponse result = IncomingCallLookupResource.performLookup(input);
        Assert.areEqual('MATCHED', result.status);
        Assert.areEqual('Account', result.objectApiName);
    }

    @IsTest
    static void returnsNewCustomer() {
        IncomingCallLookupResource.LookupRequest input = new IncomingCallLookupResource.LookupRequest();
        input.phoneNumber = '9000000000';
        input.callId = 'call-002';
        IncomingCallLookupResource.LookupResponse result = IncomingCallLookupResource.performLookup(input);
        Assert.areEqual('NEW_CUSTOMER', result.status);
    }

    @IsTest
    static void rejectsMissingCallIdThroughRest() {
        RestContext.request = new RestRequest();
        RestContext.request.requestBody = Blob.valueOf('{"phoneNumber":"9876543210"}');
        RestContext.response = new RestResponse();
        Test.startTest();
        IncomingCallLookupResource.lookup();
        Test.stopTest();
        Assert.areEqual(400, RestContext.response.statusCode);
        Assert.isTrue(RestContext.response.responseBody.toString().contains('INVALID_REQUEST'));
    }

    @IsTest
    static void rejectsMalformedJson() {
        RestContext.request = new RestRequest();
        RestContext.request.requestBody = Blob.valueOf('{bad json');
        RestContext.response = new RestResponse();
        IncomingCallLookupResource.lookup();
        Assert.areEqual(400, RestContext.response.statusCode);
    }
}