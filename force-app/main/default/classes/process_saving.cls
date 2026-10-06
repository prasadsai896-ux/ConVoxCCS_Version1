public with sharing class process_saving {

    @AuraEnabled
    public static Id saveProcessRecord(Process__c processRecord) {
        try {
            Process__c toSave = (Process__c) ConvoxSchemaUtil.copyIncoming(processRecord);
            if (toSave == null) {
                throw new AuraHandledException('Process record is required.');
            }
            if(!Schema.sObjectType.Process__c.isAccessible()) throw new AuraHandledException('Process__c object is not accessible.');
            if(!Schema.sObjectType.Process__c.isCreateable()) throw new AuraHandledException('You do not have permission to create Process__c records.');
            List<Process__c> records = new List<Process__c>{ toSave };
            records = (List<Process__c>)Security.stripInaccessible(
                AccessType.CREATABLE,
                records
            ).getRecords();
            if (records.isEmpty() || String.isBlank(records[0].Name)) {
                throw new AuraHandledException('Unable to save Process record. Contact your administrator.');
            }

            return records[0].Id;
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (Exception e) {
            throw new AuraHandledException('Unable to save Process record. Contact your administrator.');
        }
    }

}
