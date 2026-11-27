List<String> userFields = new List<String>();
for (String key : Schema.SObjectType.Convox_User__c.fields.getMap().keySet()) {
    if (key.contains('__')) {
        userFields.add(key);
    }
}
userFields.sort();
List<String> configFields = new List<String>();
for (String key : Schema.SObjectType.ConvoxCustomConfig__c.fields.getMap().keySet()) {
    if (key.contains('__')) {
        configFields.add(key);
    }
}
configFields.sort();
List<String> sessionFields = new List<String>();
for (String key : Schema.SObjectType.convox_user_session__c.fields.getMap().keySet()) {
    if (key.contains('__')) {
        sessionFields.add(key);
    }
}
sessionFields.sort();
System.debug('USER ' + String.join(userFields, ','));
System.debug('CONFIG ' + String.join(configFields, ','));
System.debug('SESSION ' + String.join(sessionFields, ','));
System.debug('KEY SETTING ' + Schema.getGlobalDescribe().containsKey('Convox_Encryption_Key__c'));
