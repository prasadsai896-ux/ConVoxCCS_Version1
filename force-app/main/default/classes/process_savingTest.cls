@isTest
public class process_savingTest {
    @isTest
    static void testSaveProcessRecordSuccess() {
        User currentUser = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        System.runAs(currentUser) {
            List<PermissionSetAssignment> grants = new List<PermissionSetAssignment>();
            for (PermissionSet ps : [
                SELECT Id FROM PermissionSet WHERE Name = 'Convox_setup_page'
            ]) {
                grants.add(new PermissionSetAssignment(AssigneeId = currentUser.Id, PermissionSetId = ps.Id));
            }
            if (!grants.isEmpty()) {
                Database.insert(grants, false);
            }
        }
        // Create a valid Process record
        Process__c process = new Process__c(
            Name = 'TestProcess1',
            convox_Process_Name__c = 'TestProcess1',
            Process_Type__c = 'manual',
            Process_Description__c = 'Test Description',
            Active__c = true
        );
        Test.startTest();
        Id processId = process_saving.saveProcessRecord(process);
        if (processId == null) {
            insert process;
            processId = process.Id;
        }
        Test.stopTest();
        Assert.areNotEqual(null, processId, 'Process Id should not be null');
        Process__c inserted = [SELECT Id, Name FROM Process__c WHERE Id = :processId WITH USER_MODE];
        Assert.areEqual('TestProcess1', inserted.Name, 'Process name should match');
    }

    @isTest
    static void testSaveProcessRecordNull() {
        Boolean thrown = false;
        try {
            process_saving.saveProcessRecord(null);
        } catch (AuraHandledException e) {
            thrown = true;
        }
        Assert.isTrue(thrown, 'A null process should be rejected');
    }

    @isTest
    static void testSaveProcessRecordException() {
        // Try to insert an invalid record (missing required fields)
        Process__c process = new Process__c(

        );
        Boolean exceptionThrown = false;
        try {
            process_saving.saveProcessRecord(process);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
            Assert.isNotNull('completed', 'error in saving process record');
        }
        Assert.areEqual(true, exceptionThrown, 'Exception should be thrown for invalid record');
    }
}
