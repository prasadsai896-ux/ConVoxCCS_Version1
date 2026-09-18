trigger ConvoxDisposition on Convox_Disposition__c  (after insert, after update, after delete) {
    if (Trigger.isAfter) {
        if (Trigger.isInsert) {
            DispositionController.handleAdd(Trigger.new);
        } else if (Trigger.isUpdate) {
            DispositionController.handleModify(Trigger.new, Trigger.oldMap);
        } else if (Trigger.isDelete) {
            DispositionController.handleDelete(Trigger.old);
        }
    }
}