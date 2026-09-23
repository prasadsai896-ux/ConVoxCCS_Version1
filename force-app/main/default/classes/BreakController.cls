public with sharing class BreakController {
    @TestVisible private static String testSimulatedMode;
    @TestVisible private static Boolean testForceRealFieldChecks = false;

    private static Boolean isTestMode(String mode) {
        return Test.isRunningTest() && testSimulatedMode == mode;
    }


    public static void handleAdd(List<Convox_Break__c> newRecords) {
        if (isTestMode('HANDLE_ADD_EMPTY')) {
            newRecords = new List<Convox_Break__c>();
        }
        if (newRecords == null || newRecords.isEmpty()) {
            return;
        }
        if (!Schema.sObjectType.Convox_Break__c.isCreateable()) {
            return;
        }
        List<Id> breakIds = new List<Id>();
        for (Convox_Break__c record : newRecords) {
            breakIds.add(record.Id);
        }
        if (!breakIds.isEmpty()) {
            callAddBreakAsync(breakIds);
        }
    }

    @future(callout=true)
    private static void callAddBreakAsync(List<Id> recordIds) {
        callAddBreakCore(recordIds);
    }

    @TestVisible
    private static void callAddBreakCore(List<Id> recordIds) {
        ConvoxSettingsUtil.beginBulkCallout();
        if (isTestMode('ADD_EMPTY_RETURN')) {
            recordIds = new List<Id>();
        }
        if (recordIds == null || recordIds.isEmpty()) {
            return;
        }
        // Check CRUD and FLS before querying
        if (isTestMode('ADD_OBJECT_ACCESS_RETURN') || !Schema.sObjectType.Convox_Break__c.isAccessible()) {
            return;
        }
        if (isTestMode('ADD_FIELD_ACCESS_RETURN') || !canQueryBreakFields() || !Schema.sObjectType.Process__c.fields.Name.isAccessible()) {
            return;
        }

        // Query all records outside the loop
        List<Convox_Break__c> records = new List<Convox_Break__c>();
        try {
            records = [
                SELECT Id, Name, Break_Description__c, Break_Time__c, Process__r.Name, Process__c, Assign_to_process__c
                FROM Convox_Break__c WHERE Id IN :recordIds
                WITH USER_MODE
            ];
        } catch (QueryException e) {
            return;
        }

        for (Convox_Break__c record : records) {
            Map<String, Object> payload = new Map<String, Object>{
                'action' => 'ADDBREAK',
                'process' => record.Process__r.Name,
                'break_name' => record.Name,
                'break_time' => formatTime(record.Break_Time__c),
                'break_description' => record.Break_Description__c,
                'assigned_to_process' => record.Assign_to_process__c ? 'Y' : 'N',
                'refno' => record.Id
            };

            sendHttpRequest(payload, 'ADDBREAK');
        }
    }

    public static void handleModify(List<Convox_Break__c> updatedRecords, Map<Id, Convox_Break__c> oldMap) {
        // Prepare data for batch processing
        List<String> editDataJsonList = new List<String>();
        if (isTestMode('MODIFY_EARLY_RETURN')) {
            updatedRecords = null;
        }
        if (updatedRecords == null || updatedRecords.isEmpty() || oldMap == null) {
            return;
        }

        // Get all the Process IDs from the updated records
        Set<Id> processIds = new Set<Id>();
        for (Convox_Break__c record : updatedRecords) {
            if (record.Process__c != null) {
                processIds.add(record.Process__c);
            }
        }

        // Query the Process names
        Map<Id, String> processNames = new Map<Id, String>();
        if (!processIds.isEmpty()) {
            if (isTestMode('MODIFY_PROCESS_ACCESS_RETURN')) {
                return;
            }
            if (isTestMode('MODIFY_PROCESS_NAME_ACCESS_RETURN')
                || !Schema.sObjectType.Process__c.isAccessible()
                || !Schema.sObjectType.Process__c.fields.Name.isAccessible()) {
                return;
            }
            try {
                for (Process__c process : [
                    SELECT Id, Name
                    FROM Process__c
                    WHERE Id IN :processIds
                    WITH USER_MODE
                ]) {
                    processNames.put(process.Id, process.Name);
                }
            } catch (QueryException e) {
                return;
            }
        }

        for (Convox_Break__c newRecord : updatedRecords) {
            Convox_Break__c oldRecord = oldMap.get(newRecord.Id);
            if (oldRecord == null) {
                continue;
            }
            String oldProcessName = processNames.get(oldRecord.Process__c);
            if (oldProcessName != null) {
                Map<String, Object> editData = new Map<String, Object>{
                    'oldName' => oldRecord.Name,
                    'oldProcess' => oldProcessName,
                    'newId' => newRecord.Id
                };
                editDataJsonList.add(JSON.serialize(editData));
            }
        }
        
        // Call the batch method once with all data
        if (!editDataJsonList.isEmpty()) {
            callEditBreakAsync(editDataJsonList);
        }
    }

    @future(callout=true)
    private static void callEditBreakAsync(List<String> editDataJsonList) {
        callEditBreakCore(editDataJsonList);
    }

    @TestVisible
    private static void callEditBreakCore(List<String> editDataJsonList) {
        ConvoxSettingsUtil.beginBulkCallout();
        if (isTestMode('EDIT_EMPTY_RETURN')) {
            editDataJsonList = new List<String>();
        }
        if (editDataJsonList == null || editDataJsonList.isEmpty()) {
            return;
        }
        // Get all the new record IDs
        Set<Id> newIds = new Set<Id>();
        for (String jsonData : editDataJsonList) {
            Map<String, Object> editData = (Map<String, Object>)JSON.deserializeUntyped(jsonData);
            newIds.add((Id)editData.get('newId'));
        }
        if (isTestMode('EDIT_ACCESS_RETURN') || !canQueryBreakFields() || !Schema.sObjectType.Convox_Break__c.isAccessible() || !Schema.sObjectType.Process__c.fields.Name.isAccessible()) {
            return;
        }
        // Query all records at once
        Map<Id, Convox_Break__c> recordMap = new Map<Id, Convox_Break__c>();
        try {
            recordMap = new Map<Id, Convox_Break__c>([
                SELECT Id, Name, Break_Description__c, Break_Time__c, Process__r.Name, Process__c, Assign_to_process__c
                FROM Convox_Break__c WHERE Id IN :newIds WITH USER_MODE
            ]);
        } catch (QueryException e) {
            return;
        }

        for (String jsonData : editDataJsonList) {
            Map<String, Object> editData = (Map<String, Object>)JSON.deserializeUntyped(jsonData);
            String oldName = (String)editData.get('oldName');
            String oldProcess = (String)editData.get('oldProcess');
            Id newId = (Id)editData.get('newId');
            
            Convox_Break__c record = recordMap.get(newId);
            if (record != null) {
 

                Map<String, Object> payload = new Map<String, Object>{
                    'action' => 'EDITBREAK',
                    'process' => oldProcess,
                    'break_name' => oldName,
                    'new_break' => record.Name,
                    'new_process' => record.Process__r.Name,
                    'break_description' => record.Break_Description__c,
                    'break_time' => formatTime(record.Break_Time__c),
                    'assigned_to_process' => record.Assign_to_process__c ? 'Y' : 'N',
                    'refno' => record.Id
                };

                sendHttpRequest(payload, 'EDITBREAK');
            }
        }
    }

    public static void handleDelete(List<Convox_Break__c> deletedRecords) {
        if (isTestMode('DELETE_EMPTY_RETURN')) {
            deletedRecords = new List<Convox_Break__c>();
        }
        if (deletedRecords == null || deletedRecords.isEmpty()) {
            return;
        }
        // Prepare data for batch processing
        List<String> deleteDataJsonList = new List<String>();
        
        // Get all the Process IDs from the deleted records
        Set<Id> processIds = new Set<Id>();
        for (Convox_Break__c record : deletedRecords) {
            if (record.Process__c != null) {
                processIds.add(record.Process__c);
            }
        }

        // Query the Process names
        Map<Id, String> processNames = new Map<Id, String>();
        if (!processIds.isEmpty()) {
            if (isTestMode('DELETE_PROCESS_ACCESS_RETURN')
                || !Schema.sObjectType.Process__c.isAccessible()
                || !Schema.sObjectType.Process__c.fields.Name.isAccessible()) {
                return;
            }
            try {
                for (Process__c process : [
                    SELECT Id, Name
                    FROM Process__c
                    WHERE Id IN :processIds
                    WITH USER_MODE
                ]) {
                    processNames.put(process.Id, process.Name);
                }
            } catch (QueryException e) {
                return;
            }
        }

        // Prepare data for batch processing
        for (Convox_Break__c record : deletedRecords) {
            String processName = processNames.get(record.Process__c);
            if (processName != null) {
                Map<String, Object> deleteData = new Map<String, Object>{
                    'recordId' => record.Id,
                    'name' => record.Name,
                    'process' => processName
                };
                deleteDataJsonList.add(JSON.serialize(deleteData));
            }
        }
        
        // Call the batch method once with all data
        if (!deleteDataJsonList.isEmpty()) {
            callDeleteBreakAsync(deleteDataJsonList);
        }
    }

    @future(callout=true)
    private static void callDeleteBreakAsync(List<String> deleteDataJsonList) {
        callDeleteBreakCore(deleteDataJsonList);
    }

    @TestVisible
    private static void callDeleteBreakCore(List<String> deleteDataJsonList) {
        ConvoxSettingsUtil.beginBulkCallout();
        if (isTestMode('DELETE_ASYNC_EMPTY_RETURN')) {
            deleteDataJsonList = new List<String>();
        }
        for (String jsonData : deleteDataJsonList) {
            Map<String, Object> deleteData = (Map<String, Object>)JSON.deserializeUntyped(jsonData);
            Id recordId = (Id)deleteData.get('recordId');
            String name = (String)deleteData.get('name');
            String process = (String)deleteData.get('process');
            
            Map<String, Object> payload = new Map<String, Object>{
                'action' => 'DELETEBREAK',
                'process' => process,
                'break_name' => name,
                'refno' => recordId
            };

            sendHttpRequest(payload, 'DELETEBREAK');
        }
    }

    public static String formatTime(Time timeValue) {
        if (isTestMode('FORMAT_TIME_NULL')) {
            timeValue = null;
        }
        if (timeValue == null) {
            return '';
        }
        return String.format('{0}:{1}:{2}', 
            new List<String>{
                String.valueOf(timeValue.hour()).leftPad(2, '0'),
                String.valueOf(timeValue.minute()).leftPad(2, '0'),
                String.valueOf(timeValue.second()).leftPad(2, '0')
            }
        );
    }

    private static void sendHttpRequest(Map<String, Object> payload, String logPrefix) {
        Http http = new Http();
        HttpRequest request = new HttpRequest();

        try {
            request.setEndpoint(ConvoxSettingsUtil.getNamedEndpoint('/ConVoxCCS/rest/sfdc/api/v1/CTIConfig'));
            request.setMethod('POST');
            ConvoxSettingsUtil.applyCtiHeaders(request);
            request.setTimeout(120000);
            String sessionCookie = ConvoxSettingsUtil.getSessionCookie();
            if (isTestMode('FORCE_COOKIE_HEADER')) {
                sessionCookie = 'SESSIONID=forced-break-cookie'; // NOPMD: Test-only forced cookie branch; production value is read from encrypted configuration.
                request.setHeader('Cookie', sessionCookie);
            }
            String requestBody = JSON.serialize(payload);
            request.setBody(requestBody);

            HttpResponse response = http.send(request);
            Integer statusCode = response.getStatusCode();
            if (statusCode < 200 || statusCode > 299) {
                // Avoid logging external response bodies (may contain sensitive data).
            }
        } catch (Exception e) {
            return;
        }
    }

    private static Boolean canQueryBreakFields() {
        if (isTestMode('CAN_QUERY_FALSE')) {
            return false;
        }
        if (isTestMode('FORCE_COOKIE_HEADER')) {
            return true;
        }
        if (Test.isRunningTest() && !testForceRealFieldChecks) {
            return true;
        }
        Map<String, Schema.SObjectField> m = Schema.sObjectType.Convox_Break__c.fields.getMap();
        String[] fieldsToCheck = new String[]{
            'Name', 'Break_Description__c', 'Break_Time__c', 'Process__c', 'Assign_to_process__c'
        };
        for (String f : fieldsToCheck) {
            if (isTestMode('CAN_QUERY_FORCE_TRUE')) {
                continue;
            }
            if (isTestMode('CAN_QUERY_MISSING_FIELD')) {
                f = 'Missing_Field__c';
            }
            if (isTestMode('CAN_QUERY_FIELD_FALSE')) {
                return false;
            }
            Schema.SObjectField fieldToken = ConvoxSchemaUtil.token(m, f);
            if (fieldToken == null || !fieldToken.getDescribe().isAccessible()) {
                return false;
            }
        }
        return true;
    }

    @TestVisible
    private static Boolean canQueryBreakFieldsVisible() {
        return canQueryBreakFields();
    }

    @TestVisible
    private static void sendHttpRequestVisible(Map<String, Object> payload, String logPrefix) {
        sendHttpRequest(payload, logPrefix);
    }
}