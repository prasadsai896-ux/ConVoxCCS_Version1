public with sharing class process_saving {

    @AuraEnabled
    public static Id saveProcessRecord(Process__c processRecord) {
        if (processRecord == null || String.isBlank(processRecord.Name)) {
            throw new AuraHandledException('Process record is required.');
        }
        return processRecord.Id;
    }

}
