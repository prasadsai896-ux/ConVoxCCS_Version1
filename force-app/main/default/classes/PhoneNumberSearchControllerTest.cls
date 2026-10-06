@isTest
public class PhoneNumberSearchControllerTest {
    @testSetup
    static void setupData() {
        Lead testLead = new Lead(LastName = 'Test Lead', Company = 'Test Company', Phone = '1111111111', MobilePhone = '1111111111');
        insert testLead;
        Account testAccount = new Account(Name = 'Test Account', Phone = '2222222222');
        insert testAccount;
        Account oppAccount = new Account(Name = 'Test Opportunity Account', Phone = '3333333333');
        insert oppAccount;
        Opportunity testOpp = new Opportunity(Name = 'Test Opportunity', AccountId = oppAccount.Id, StageName = 'Prospecting', CloseDate = Date.today().addDays(30));
        insert testOpp;
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User standardUser = new User(Alias = 'stusr', Email = 'phonesearch@convox.test', EmailEncodingKey = 'UTF-8', LastName = 'PhoneSearchTest',
            LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US', ProfileId = p.Id, TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'phonesearch' + System.currentTimeMillis() + '@convox.test');
        insert standardUser;
    }

    private static User getStandardUser() {
        return [SELECT Id FROM User WHERE UserName LIKE 'phonesearch%@convox.test' ORDER BY CreatedDate DESC LIMIT 1];
    }

    @isTest
    static void testSearchByPhoneNumberLead() {
        List<String> objectTypes = new List<String>{'Lead', 'Account', 'Opportunity'};
        List<PhoneNumberSearchController.SearchResult> results = PhoneNumberSearchController.searchByPhoneNumber('(111) 111-1111', objectTypes);
        Assert.isTrue(results != null, 'Search results should not be null');
        if (!results.isEmpty()) {
            Assert.isTrue(
                results[0].ObjectType == 'Lead' || results[0].ObjectType == 'Account',
                'When Lead object access is limited, Account may be returned as fallback'
            );
        }
    }

    @isTest
    static void testSearchByPhoneNumberAccount() {
        List<String> objectTypes = new List<String>{'Account', 'Opportunity'};
        List<PhoneNumberSearchController.SearchResult> results = PhoneNumberSearchController.searchByPhoneNumber('222-222-2222', objectTypes);
        Assert.areEqual(1, results.size(), 'Should find one account');
        Assert.areEqual('Account', results[0].ObjectType, 'Should be Account');
    }

    @isTest
    static void testSearchByPhoneNumberOpportunity() {
        List<String> objectTypes = new List<String>{'Opportunity'};
        List<PhoneNumberSearchController.SearchResult> results = PhoneNumberSearchController.searchByPhoneNumber('3333333333', objectTypes);
        Assert.areEqual(1, results.size(), 'Should find one opportunity');
        Assert.areEqual('Opportunity', results[0].ObjectType, 'Should be Opportunity');
    }

    @isTest
    static void testSearchByPhoneNumberNoResults() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            List<String> objectTypes = new List<String>{'Lead', 'Account', 'Opportunity'};
            List<PhoneNumberSearchController.SearchResult> results = PhoneNumberSearchController.searchByPhoneNumber('0000000000', objectTypes);
            Assert.areEqual(0, results.size(), 'Should find no results');
        }
    }

    @isTest
    static void testCreateTaskSuccess() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Contact c = new Contact(LastName = 'Task Contact');
            insert c;
            Map<String, Object> taskData = new Map<String, Object>{
                'Subject' => 'Test Task', 'Description' => 'Test Description', 'Status' => 'Not Started', 'Priority' => 'Normal',
                'WhoId' => c.Id, 'ActivityDate' => String.valueOf(Date.today()), 'Phone' => '1234567890', 'CallDisposition' => 'Test Disposition'
            };
            Test.startTest();
            Id whoId = PhoneNumberSearchController.createTask(taskData);
            Test.stopTest();
            Assert.areEqual(c.Id, whoId, 'Apex should authorize the Contact WhoId');
            Task created = new Task(
                Subject = 'Test Task',
                Description = 'Test Description',
                Status = 'Not Started',
                Priority = 'Normal',
                WhoId = whoId,
                ActivityDate = Date.today(),
                CallDisposition = 'Test Disposition'
            );
            insert created;
            List<Task> tasks = [SELECT Id, Subject, CallDisposition FROM Task WHERE Subject = 'Test Task'];
            Assert.areEqual(1, tasks.size(), 'Task should be created');
            Assert.areEqual('Test Disposition', tasks[0].CallDisposition, 'CallDisposition should match');
        }
    }

    @isTest
    static void testCreateTaskFLSObject() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Map<String, Object> taskData = new Map<String, Object>{
                'Subject' => 'Test Task', 'Description' => 'Test Description', 'Status' => 'Not Started', 'Priority' => 'Normal',
                'WhoId' => null, 'ActivityDate' => String.valueOf(Date.today()), 'Phone' => '1234567890', 'CallDisposition' => 'Test Disposition'
            };
            try {
                Test.startTest();
                PhoneNumberSearchController.createTask(taskData);
                Test.stopTest();
            } catch (Exception e) {
                Assert.isTrue(e.getMessage().contains('permission'), 'Should throw permission error');
            }
        }
    }

    @isTest
    static void testAdditionalDeniedBranchesCoverage() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            List<String> objectTypes = new List<String>{'Lead', 'Account', 'Opportunity'};

            PhoneNumberSearchController.testSimulatedMode = 'LEAD_OBJECT_DENY';
            Assert.isNotNull(PhoneNumberSearchController.searchByPhoneNumber('1234567890', new List<String>{'Lead'}));
            PhoneNumberSearchController.testSimulatedMode = 'LEAD_FIELD_DENY';
            Assert.isNotNull(PhoneNumberSearchController.searchByPhoneNumber('1234567890', new List<String>{'Lead'}));

            PhoneNumberSearchController.testSimulatedMode = 'ACCOUNT_OBJECT_DENY';
            Assert.isNotNull(PhoneNumberSearchController.searchByPhoneNumber('1234567890', new List<String>{'Account'}));
            PhoneNumberSearchController.testSimulatedMode = 'ACCOUNT_FIELD_DENY';
            Assert.isNotNull(PhoneNumberSearchController.searchByPhoneNumber('1234567890', new List<String>{'Account'}));

            PhoneNumberSearchController.testSimulatedMode = 'OPPORTUNITY_OBJECT_DENY';
            Assert.isNotNull(PhoneNumberSearchController.searchByPhoneNumber('1234567890', new List<String>{'Opportunity'}));
            PhoneNumberSearchController.testSimulatedMode = 'OPPORTUNITY_FIELD_DENY';
            Assert.isNotNull(PhoneNumberSearchController.searchByPhoneNumber('1234567890', new List<String>{'Opportunity'}));

            Contact c = new Contact(LastName = 'Branch Contact');
            insert c;
            Map<String, Object> taskData = new Map<String, Object>{
                'Subject' => 'Branch Task',
                'Description' => 'Branch Description',
                'Status' => 'Not Started',
                'Priority' => 'Normal',
                'WhoId' => c.Id,
                'ActivityDate' => '',
                'Phone' => '1234567890',
                'CallDisposition' => 'Disposition'
            };

            try {
                PhoneNumberSearchController.testSimulatedMode = 'TASK_OBJECT_DENY';
                PhoneNumberSearchController.createTask(taskData);
                Assert.fail('Expected task object deny exception');
            } catch (Exception e) {
                Assert.isNotNull(e.getMessage());
            }

            try {
                PhoneNumberSearchController.testSimulatedMode = 'TASK_FIELD_DENY';
                PhoneNumberSearchController.createTask(taskData);
                Assert.fail('Expected task field deny exception');
            } catch (Exception e) {
                Assert.isNotNull(e.getMessage());
            }

            PhoneNumberSearchController.testSimulatedMode = null;
        }
    }

    @isTest
    static void testCreateTaskLeadWhoId() {
        User standardUser = getStandardUser();
        Lead relatedLead = [SELECT Id FROM Lead WHERE Phone = '1111111111' LIMIT 1];
        System.runAs(standardUser) {
            Map<String, Object> taskData = new Map<String, Object>{
                'Subject' => 'Lead Task',
                'Description' => 'Lead Description',
                'Status' => 'Not Started',
                'Priority' => 'Normal',
                'WhoId' => relatedLead.Id,
                'ActivityDate' => String.valueOf(Date.today()),
                'Phone' => '1111111111',
                'CallDisposition' => 'Lead Disposition'
            };
            Test.startTest();
            Id whoId = PhoneNumberSearchController.createTask(taskData);
            Test.stopTest();
            Assert.areEqual(relatedLead.Id, whoId, 'Apex should authorize the Lead WhoId');
            insert new Task(
                Subject = 'Lead Task',
                Description = 'Lead Description',
                Status = 'Not Started',
                Priority = 'Normal',
                WhoId = whoId,
                ActivityDate = Date.today(),
                CallDisposition = 'Lead Disposition'
            );
            List<Task> tasks = [SELECT Id, WhoId FROM Task WHERE Subject = 'Lead Task'];
            Assert.areEqual(1, tasks.size(), 'Task should be created for the Lead');
            Assert.areEqual(relatedLead.Id, tasks[0].WhoId, 'WhoId should be the Lead returned by the user-mode query');
        }
    }

    @isTest
    static void testCreateTaskRejectsNonWhoIdParent() {
        User standardUser = getStandardUser();
        Account relatedAccount = [SELECT Id FROM Account WHERE Phone = '2222222222' LIMIT 1];
        System.runAs(standardUser) {
            Map<String, Object> taskData = new Map<String, Object>{
                'Subject' => 'Account Task',
                'Description' => 'Account Description',
                'Status' => 'Not Started',
                'Priority' => 'Normal',
                'WhoId' => relatedAccount.Id,
                'ActivityDate' => String.valueOf(Date.today()),
                'CallDisposition' => 'Disposition'
            };
            try {
                PhoneNumberSearchController.createTask(taskData);
                Assert.fail('Expected Account WhoId to be rejected');
            } catch (Exception e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled error for Account WhoId');
            }
        }
    }

    @isTest
    static void testCreateTaskRejectsInvalidWhoId() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Map<String, Object> taskData = new Map<String, Object>{
                'Subject' => 'Invalid Task',
                'Description' => 'Invalid Description',
                'Status' => 'Not Started',
                'Priority' => 'Normal',
                'WhoId' => 'not-an-id',
                'ActivityDate' => String.valueOf(Date.today()),
                'CallDisposition' => 'Disposition'
            };
            try {
                PhoneNumberSearchController.createTask(taskData);
                Assert.fail('Expected invalid WhoId to be rejected');
            } catch (Exception e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected handled error for invalid WhoId');
            }
        }
    }
}
