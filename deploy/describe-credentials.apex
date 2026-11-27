Map<String, Schema.SObjectField> userFields = Schema.SObjectType.Convox_User__c.fields.getMap();
Map<String, Schema.SObjectField> sessionFields = Schema.SObjectType.Convox_User_Session__c.fields.getMap();
System.debug('userHasAgent=' + userFields.containsKey('Agent_Credential__c') + ' keys=' + userFields.containsKey('convoxccs__agent_credential__c'));
System.debug('sessionHasCall=' + sessionFields.containsKey('Call_Credential__c') + ' keys=' + sessionFields.containsKey('convoxccs__call_credential__c'));
List<String> userHits = new List<String>();
for (String key : userFields.keySet()) {
    if (key.contains('credential') || key.contains('agent_cred')) {
        userHits.add(key);
    }
}
List<String> sessionHits = new List<String>();
for (String key : sessionFields.keySet()) {
    if (key.contains('credential') || key.contains('call_cred')) {
        sessionHits.add(key);
    }
}
System.debug('userHits=' + userHits);
System.debug('sessionHits=' + sessionHits);
