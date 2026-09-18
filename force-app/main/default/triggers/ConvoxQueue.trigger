trigger ConvoxQueue on Convox_Queue__c  (after insert, after update, after delete) {
    if (Trigger.isAfter) {
        if (Trigger.isInsert) {
            QueueController.handleAdd(Trigger.new);
        } else if (Trigger.isUpdate) {
            QueueController.handleModify(Trigger.new, Trigger.oldMap);
        } else if (Trigger.isDelete) {
            QueueController.handleDelete(Trigger.old);
        }
    }
}