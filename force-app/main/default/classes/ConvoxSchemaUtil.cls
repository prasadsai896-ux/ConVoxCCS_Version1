/**
 * Namespace-safe Schema helpers for 2GP (ConVoxCCS).
 * LWC often sends unprefixed field names; describe maps in a namespaced org use prefixed keys.
 */
public with sharing class ConvoxSchemaUtil {
    public static Schema.SObjectField token(Map<String, Schema.SObjectField> fieldMap, String apiName) {
        if (fieldMap == null || String.isBlank(apiName)) {
            return null;
        }
        Schema.SObjectField fieldToken = fieldMap.get(apiName);
        if (fieldToken != null) {
            return fieldToken;
        }
        String local = apiName.toLowerCase();
        fieldToken = fieldMap.get(local);
        if (fieldToken != null) {
            return fieldToken;
        }
        for (String key : fieldMap.keySet()) {
            String lowered = key == null ? '' : key.toLowerCase();
            if (lowered == local || lowered.endsWith('__' + local)) {
                return fieldMap.get(key);
            }
        }
        return null;
    }

    public static SObject copyIncoming(SObject incoming) {
        if (incoming == null) {
            return null;
        }
        Schema.SObjectType sobjectType = incoming.getSObjectType();
        SObject toSave = sobjectType.newSObject();
        Map<String, Object> populated = incoming.getPopulatedFieldsAsMap();
        Map<String, Schema.SObjectField> fields = sobjectType.getDescribe().fields.getMap();
        for (Schema.SObjectField fieldToken : fields.values()) {
            Schema.DescribeFieldResult describeResult = fieldToken.getDescribe();
            Object value;
            try {
                value = incoming.get(fieldToken);
            } catch (Exception e) {
                value = null;
            }
            if (value == null) {
                value = populated.get(describeResult.getName());
            }
            if (value == null) {
                value = populated.get(describeResult.getLocalName());
            }
            putIfPossible(toSave, fieldToken, value);
        }
        for (String key : populated.keySet()) {
            if (key == 'attributes' || key == 'sobjectType' || key.endsWith('__r')) {
                continue;
            }
            putIfPossible(toSave, token(fields, key), populated.get(key));
        }
        return toSave;
    }

    private static void putIfPossible(SObject toSave, Schema.SObjectField fieldToken, Object value) {
        if (toSave == null || fieldToken == null || value == null) {
            return;
        }
        if (value instanceof SObject || value instanceof List<SObject>) {
            return;
        }
        try {
            toSave.put(fieldToken, value);
        } catch (Exception ignore) {
        }
    }
}
