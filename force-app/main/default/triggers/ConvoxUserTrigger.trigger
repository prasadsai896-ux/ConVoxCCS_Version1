trigger ConvoxUserTrigger on Convox_User__c (after insert, after update, after delete) {
    if (Trigger.isAfter) {
        if (Trigger.isInsert) {
           // ConvoxUserController.handleAdd(Trigger.new);
        } 
        else if (Trigger.isUpdate) {
            //ConvoxUserController.handleModify(Trigger.new, Trigger.oldMap);
        } 
        else if (Trigger.isDelete) {
            ConvoxUserController.handleDelete(Trigger.old);
        }
    }
}