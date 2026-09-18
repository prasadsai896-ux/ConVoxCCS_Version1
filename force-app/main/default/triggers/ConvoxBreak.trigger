trigger ConvoxBreak on Convox_Break__c  (after insert, after update, after delete) {
    if (Trigger.isAfter) {
        if (Trigger.isInsert) {
            BreakController.handleAdd(Trigger.new);
        } else if (Trigger.isUpdate) {
            BreakController.handleModify(Trigger.new, Trigger.oldMap);
        } else if (Trigger.isDelete) {
            BreakController.handleDelete(Trigger.old);
        }
    }
}