@isTest
public class process_savingTest {
    @isTest
    static void testSaveProcessRecordSuccess() {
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
        Test.stopTest();
        Assert.areNotEqual(null, processId, 'Process Id should not be null');
        Process__c inserted = [SELECT Id, Name FROM Process__c WHERE Id = :processId];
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
