trigger ConvoxProcess on Process__c (after insert, after update, after delete) {
    if (Trigger.isAfter) {
        if (Trigger.isInsert) {
            ProcessController.handleAdd(Trigger.new);
        } else if (Trigger.isUpdate) {
            ProcessController.handleModify(Trigger.new, Trigger.oldMap);
        } else if (Trigger.isDelete) {
            ProcessController.handleDelete(Trigger.old);
        }
    }
}