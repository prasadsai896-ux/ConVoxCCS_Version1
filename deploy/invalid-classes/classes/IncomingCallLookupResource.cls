/**
 * Authenticated endpoint used by ConVox before routing an incoming call.
 * OAuth is handled by Salesforce before Apex runs; ConVox owns tenant token refresh.
 */
@RestResource(urlMapping='/convox/v1/incoming-call/lookup')
// Customer-record queries explicitly run in USER_MODE, so Site sharing, CRUD and
// FLS remain enforced. Package-owned owner/agent mapping must run in system context;
// otherwise a guest request can match a shared customer but cannot resolve its owner.
global without sharing class IncomingCallLookupResource {
    @TestVisible private static List<LookupConfig> testConfiguration;
    @HttpPost
    global static void lookup() {
        Long started = System.currentTimeMillis();
        RestResponse response = RestContext.response;
        response.addHeader('Content-Type', 'application/json');
        try {
            LookupRequest input = (LookupRequest) JSON.deserialize(
                RestContext.request.requestBody == null ? null : RestContext.request.requestBody.toString(),
                LookupRequest.class
            );
            LookupResponse result = performLookup(input);
            response.statusCode = result.status == 'INVALID_REQUEST' ? 400 : 200;
            response.responseBody = Blob.valueOf(JSON.serialize(result));
        } catch (JSONException ex) {
            response.statusCode = 400;
            response.responseBody = Blob.valueOf(JSON.serialize(error('INVALID_REQUEST', 'Request body must be valid JSON.')));
        } catch (Exception ex) {
            response.statusCode = 500;
            response.responseBody = Blob.valueOf(JSON.serialize(error('SERVER_ERROR', 'Incoming-call lookup failed.')));
        }
        ConvoxApiLog.recordInbound(RestContext.request, response,
            response.responseBody == null ? '' : response.responseBody.toString(), 'Incoming Lookup', started);
    }

    @TestVisible
    private static LookupResponse performLookup(LookupRequest input) {
        if (input == null || String.isBlank(input.phoneNumber) || String.isBlank(input.callId)) {
            return error('INVALID_REQUEST', 'phoneNumber and callId are required.');
        }
        String phone = normalizePhone(input.phoneNumber);
        if (phone.length() < 7) return error('INVALID_REQUEST', 'phoneNumber is invalid.');

        Match found;
        for (LookupConfig config : getConfiguration()) {
            found = findConfiguredRecord(config, phone);
            if (found != null) break;
        }
        if (found == null) {
            LookupResponse noMatch = baseResponse(input, 'NEW_CUSTOMER');
            noMatch.message = 'No configured Salesforce record matched the caller.';
            return noMatch;
        }

        LookupResponse result = baseResponse(input, 'MATCHED');
        result.recordId = found.recordId;
        result.recordName = found.recordName;
        result.objectApiName = found.objectApiName;
        result.salesforceOwnerId = found.ownerId;

        List<Convox_User__c> mappings = [
            SELECT Convox_User_Id__c
            FROM Convox_User__c
            WHERE salesforce_user__c = :found.ownerId AND Active__c = true
            ORDER BY LastModifiedDate DESC
            LIMIT 1
        ];
        if (mappings.isEmpty()) {
            result.status = 'OWNER_NOT_MAPPED';
            result.message = 'Record matched, but its Salesforce owner has no active ConVox mapping.';
        } else {
            result.convoxAgentId = mappings[0].Convox_User_Id__c;
            result.message = 'Record and active owner mapping found.';
        }
        return result;
    }

    private static List<LookupConfig> getConfiguration() {
        if (Test.isRunningTest() && testConfiguration != null) return testConfiguration;
        List<LookupConfig> result = new List<LookupConfig>();
        for (Incoming_Lookup_Object__mdt row : [
            SELECT Object_API_Name__c, Phone_Fields__c, Priority__c
            FROM Incoming_Lookup_Object__mdt
            WHERE Active__c = true
            ORDER BY Priority__c ASC, DeveloperName ASC
        ]) {
            result.add(new LookupConfig(row.Object_API_Name__c, row.Phone_Fields__c));
        }
        return result;
    }

    private static Match findConfiguredRecord(LookupConfig config, String phone) {
        Map<String, Schema.SObjectType> objects = Schema.getGlobalDescribe();
        Schema.SObjectType objectType = objects.get(config.objectApiName);
        if (objectType == null || !objectType.getDescribe().isAccessible()) return null;

        Map<String, Schema.SObjectField> fields = objectType.getDescribe().fields.getMap();
        if (!fields.containsKey('Id') || !fields.containsKey('Name') || !fields.containsKey('OwnerId') ||
            !fields.get('Name').getDescribe().isAccessible() || !fields.get('OwnerId').getDescribe().isAccessible()) return null;

        List<String> conditions = new List<String>();
        List<String> readablePhoneFields = new List<String>();
        for (String requestedField : config.phoneFields.split(',')) {
            String fieldName = requestedField.trim();
            Schema.SObjectField fieldToken = fields.get(fieldName);
            if (fieldToken != null && fieldToken.getDescribe().isAccessible() &&
                fieldToken.getDescribe().getType() == Schema.DisplayType.PHONE) {
                readablePhoneFields.add(fieldName);
                conditions.add(fieldName + ' LIKE :phoneSuffix');
            }
        }
        if (conditions.isEmpty()) return null;

        // Use a narrow last-four candidate query, then compare normalized values
        // in Apex. This supports stored values such as +91 86867 90156 without
        // accepting a partial-number match.
        String phoneSuffix = '%' + phone.right(Math.min(4, phone.length()));
        String query = 'SELECT Id, Name, OwnerId,' + String.join(readablePhoneFields, ',') +
            ' FROM ' + config.objectApiName + ' WHERE (' + String.join(conditions, ' OR ') +
            ') ORDER BY LastModifiedDate DESC LIMIT 200';
        List<SObject> rows = Database.query(query, AccessLevel.USER_MODE);
        for (SObject row : rows) {
            for (String fieldName : readablePhoneFields) {
                if (normalizePhone(String.valueOf(row.get(fieldName))) == phone) {
                    return new Match(
                        (Id) row.get('Id'), String.valueOf(row.get('Name')), config.objectApiName, (Id) row.get('OwnerId')
                    );
                }
            }
        }
        return null;
    }

    private static String normalizePhone(String value) {
        String digits = value == null ? '' : value.replaceAll('[^0-9]', '');
        return digits.length() > 10 ? digits.right(10) : digits;
    }

    private static LookupResponse baseResponse(LookupRequest input, String status) {
        LookupResponse result = new LookupResponse();
        result.status = status;
        result.callId = input.callId;
        result.phoneNumber = normalizePhone(input.phoneNumber);
        result.did = input.did;
        return result;
    }

    private static LookupResponse error(String status, String message) {
        LookupResponse result = new LookupResponse();
        result.status = status;
        result.message = message;
        return result;
    }

    global class LookupRequest {
        global String phoneNumber;
        global String did;
        global String callId;
    }
    global class LookupResponse {
        global String status;
        global String message;
        global String callId;
        global String phoneNumber;
        global String did;
        global String objectApiName;
        global String recordId;
        global String recordName;
        global String salesforceOwnerId;
        global String convoxAgentId;
    }
    private class Match {
        private String recordId;
        private String recordName;
        private String objectApiName;
        private Id ownerId;
        private Match(Id recordId, String recordName, String objectApiName, Id ownerId) {
            this.recordId = recordId;
            this.recordName = recordName;
            this.objectApiName = objectApiName;
            this.ownerId = ownerId;
        }
    }
    @TestVisible
    private class LookupConfig {
        private String objectApiName;
        private String phoneFields;
        @TestVisible
        private LookupConfig(String objectApiName, String phoneFields) {
            this.objectApiName = objectApiName;
            this.phoneFields = phoneFields;
        }
    }
}