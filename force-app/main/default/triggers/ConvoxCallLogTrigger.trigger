trigger ConvoxCallLogTrigger on Convox_Call_Log__c (before insert, before update) {
    for (Convox_Call_Log__c row : Trigger.new) {
        if (Trigger.isInsert) {
            if (row.Call_Status__c != 'DIALING') {
                row.Call_Status__c.addError('Call status must start as DIALING.');
            }
            continue;
        }
        Convox_Call_Log__c oldRow = Trigger.oldMap.get(row.Id);
        if (row.Call_Status__c == oldRow.Call_Status__c) {
            continue;
        }
        if (!CallControlHandler.isAllowedTransition(oldRow.Call_Status__c, row.Call_Status__c)) {
            row.Call_Status__c.addError('Call status cannot move from ' + oldRow.Call_Status__c + ' to ' + row.Call_Status__c + '.');
        }
    }
}
