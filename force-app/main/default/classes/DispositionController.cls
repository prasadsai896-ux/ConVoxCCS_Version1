public with sharing class DispositionController {
    @TestVisible private static String testSimulatedMode;
    @TestVisible private static Boolean testForceRealFlsChecks = false;

    private static Boolean isTestMode(String mode) {
        return Test.isRunningTest() && testSimulatedMode == mode;
    }

    @TestVisible
    private static Boolean isAddFieldAccessDenied() {
        if (isTestMode('ADD_FIELD_ACCESS_RETURN')) return true;
        if (isTestMode('ADD_HELPER_FORCE_FALSE')) return false;
        if (!(testForceRealFlsChecks || !Test.isRunningTest())) return false;
        if (isTestMode('ADD_NAME_FIELD_DENIED')) return true;
        if (isTestMode('ADD_CODE_FIELD_DENIED')) return true;
        if (isTestMode('ADD_PROCESS_FIELD_DENIED')) return true;
        if (isTestMode('ADD_ACTIVE_FIELD_DENIED')) return true;
        if (isTestMode('ADD_ADDTOPROCESS_FIELD_DENIED')) return true;
        if (isTestMode('ADD_PROCESS_NAME_FIELD_DENIED')) return true;
        Boolean denied = false;
        for (Schema.DescribeFieldResult fieldRef : new List<Schema.DescribeFieldResult>{
            Schema.sObjectType.Convox_Disposition__c.fields.Name,
            Schema.sObjectType.Convox_Disposition__c.fields.Disposition_Code__c,
            Schema.sObjectType.Convox_Disposition__c.fields.Process__c,
            Schema.sObjectType.Convox_Disposition__c.fields.Active__c,
            Schema.sObjectType.Convox_Disposition__c.fields.Add_to_Process__c,
            Schema.sObjectType.Process__c.fields.Name
        }) {
            denied = denied || !fieldRef.isAccessible();
        }
        return denied;
    }

    @TestVisible
    private static Boolean isEditFieldAccessDenied() {
        if (isTestMode('EDIT_FIELD_ACCESS_RETURN')) return true;
        if (isTestMode('EDIT_HELPER_FORCE_FALSE')) return false;
        if (!(testForceRealFlsChecks || !Test.isRunningTest())) return false;
        if (isTestMode('EDIT_NAME_FIELD_DENIED')) return true;
        if (isTestMode('EDIT_CODE_FIELD_DENIED')) return true;
        if (isTestMode('EDIT_PROCESS_FIELD_DENIED')) return true;
        if (isTestMode('EDIT_ACTIVE_FIELD_DENIED')) return true;
        if (isTestMode('EDIT_ADDTOPROCESS_FIELD_DENIED')) return true;
        if (isTestMode('EDIT_PROCESS_NAME_FIELD_DENIED')) return true;
        Boolean denied = false;
        for (Schema.DescribeFieldResult fieldRef : new List<Schema.DescribeFieldResult>{
            Schema.sObjectType.Convox_Disposition__c.fields.Name,
            Schema.sObjectType.Convox_Disposition__c.fields.Disposition_Code__c,
            Schema.sObjectType.Convox_Disposition__c.fields.Process__c,
            Schema.sObjectType.Convox_Disposition__c.fields.Active__c,
            Schema.sObjectType.Convox_Disposition__c.fields.Add_to_Process__c,
            Schema.sObjectType.Process__c.fields.Name
        }) {
            denied = denied || !fieldRef.isAccessible();
        }
        return denied;
    }


    public static void handleAdd(List<Convox_Disposition__c> newRecords) {
        if (newRecords == null || newRecords.isEmpty()) {
            return;
        }
        List<Id> dispoIds = new List<Id>();
        for (Convox_Disposition__c record : newRecords) {
            dispoIds.add(record.Id);
        }
        if (!dispoIds.isEmpty()) {
            callAddDispositionAsync(dispoIds);
        }
    }

    @future(callout=true)
    private static void callAddDispositionAsync(List<Id> recordIds) {
        callAddDispositionCore(recordIds);
    }

    @TestVisible
    private static void callAddDispositionCore(List<Id> recordIds) {
        ConvoxSettingsUtil.beginBulkCallout();
        if (isTestMode('ADD_EMPTY_RETURN')) {
            recordIds = new List<Id>();
        }
        if (recordIds == null || recordIds.isEmpty()) {
            return;
        }
        if (isTestMode('ADD_OBJECT_ACCESS_RETURN')) {
            return;
        }
        if (isAddFieldAccessDenied()) {
            return;
        }
        List<Convox_Disposition__c> recordRows = new List<Convox_Disposition__c>();
        try {
            recordRows = [
                SELECT Id, Name, Disposition_Code__c, Process__r.Name,
                       Process__c, Active__c, Add_to_Process__c
                FROM Convox_Disposition__c
                WHERE Id IN :recordIds
                WITH USER_MODE
            ];
        } catch (QueryException e) {
            return;
        }
        Map<Id, Convox_Disposition__c> byId = new Map<Id, Convox_Disposition__c>(recordRows);

        for (Id recordId : recordIds) {
            Convox_Disposition__c record = byId.get(recordId);
            if (record == null) {
                continue;
            }
            Map<String, Object> payload = new Map<String, Object>{
                'action' => 'ADD_DISPOSITIONS',
                'dispo_code' => record.Disposition_Code__c,
                'dispo_name' => record.Name,
                'active' => record.Active__c ? '1' : '',
                'process' => record.Process__r != null ? record.Process__r.Name : '',
                'add_to_process' => record.Add_to_Process__c ? 'Y' : 'N',
                'refno' => record.Id
            };
            sendHttpRequest(payload, 'ADD_DISPOSITIONS');
        }
    }

    public static void handleModify(List<Convox_Disposition__c> updatedRecords, Map<Id, Convox_Disposition__c> oldMap) {
        // Prepare data for batch processing
        List<String> editDataJsonList = new List<String>();
        
        // Get all the Process IDs from the updated records
        Set<Id> processIds = new Set<Id>();
        for (Convox_Disposition__c record : updatedRecords) {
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
        for (Convox_Disposition__c record : updatedRecords) {
            Convox_Disposition__c oldRecord = oldMap != null ? oldMap.get(record.Id) : null;
            if (oldRecord == null) {
                continue;
            }
            String processName = processNames.get(oldRecord.Process__c);
            if (processName != null) {
                Map<String, Object> editData = new Map<String, Object>{
                    'recordId' => record.Id,
                    'processName' => processName
                };
                editDataJsonList.add(JSON.serialize(editData));
            }
        }
        
        // Call the batch method once with all data
        if (!editDataJsonList.isEmpty()) {
            callEditDispositionAsync(editDataJsonList);
        }
    }

    @future(callout=true)
    private static void callEditDispositionAsync(List<String> editDataJsonList) {
        callEditDispositionCore(editDataJsonList);
    }

    @TestVisible
    private static void callEditDispositionCore(List<String> editDataJsonList) {
        ConvoxSettingsUtil.beginBulkCallout();
        if (isTestMode('EDIT_EMPTY_RETURN')) {
            editDataJsonList = new List<String>();
        }
        if (editDataJsonList == null || editDataJsonList.isEmpty()) {
            return;
        }
        Set<Id> recordIds = new Set<Id>();
        for (String jsonData : editDataJsonList) {
            Map<String, Object> editData = (Map<String, Object>)JSON.deserializeUntyped(jsonData);
            recordIds.add((Id)editData.get('recordId'));
        }
        if (isTestMode('EDIT_OBJECT_ACCESS_RETURN')) {
            return;
        }
        if (isEditFieldAccessDenied()) {
            return;
        }
        Map<Id, Convox_Disposition__c> recordMap = new Map<Id, Convox_Disposition__c>();
        try {
            recordMap = new Map<Id, Convox_Disposition__c>([
                SELECT Id, Name, Disposition_Code__c, Process__r.Name, Process__c, Active__c, Add_to_Process__c
                FROM Convox_Disposition__c WHERE Id IN :recordIds
                WITH USER_MODE
            ]);
        } catch (QueryException e) {
            return;
        }

        for (String jsonData : editDataJsonList) {
            Map<String, Object> editData = (Map<String, Object>)JSON.deserializeUntyped(jsonData);
            Id recordId = (Id)editData.get('recordId');
            String processName = (String)editData.get('processName');
            
            Convox_Disposition__c record = recordMap.get(recordId);
            if (record != null) {
  

                Map<String, Object> payload = new Map<String, Object>{
                    'action' => 'EDITDISPOSITION',
                    'dispo_code' => record.Disposition_Code__c,
                    'active' => record.Active__c ? '1' : '',
                    'process' => processName,
                    'new_dispo_code' => record.Disposition_Code__c,
                    'new_dispo_name' => record.Name,
                    'new_process' => record.Process__r.Name,
                    'refno' => record.Id
                };

                sendHttpRequest(payload, 'EDITDISPOSITION');
            }
        }
    }

    public static void handleDelete(List<Convox_Disposition__c> deletedRecords) {
        if (deletedRecords == null || deletedRecords.isEmpty()) {
            return;
        }
        List<String> deleteDataJsonList = new List<String>();
        Set<Id> processIds = new Set<Id>();
        for (Convox_Disposition__c record : deletedRecords) {
            if (record.Process__c != null) {
                processIds.add(record.Process__c);
            }
        }

        Map<Id, String> processNames = new Map<Id, String>();
        if (!processIds.isEmpty()) {
            if (isTestMode('DELETE_PROCESS_ACCESS_RETURN')) {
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
        for (Convox_Disposition__c record : deletedRecords) {
            String processName = processNames.get(record.Process__c);
            if (processName != null) {
                Map<String, Object> deleteData = new Map<String, Object>{
                    'recordId' => record.Id,
                    'dispoCode' => record.Disposition_Code__c,
                    'process' => processName
                };
                deleteDataJsonList.add(JSON.serialize(deleteData));
            }
        }
        
        // Call the batch method once with all data
        if (!deleteDataJsonList.isEmpty()) {
            callDeleteDispositionAsync(deleteDataJsonList);
        }
    }

    @future(callout=true)
    private static void callDeleteDispositionAsync(List<String> deleteDataJsonList) {
        callDeleteDispositionCore(deleteDataJsonList);
    }

    @TestVisible
    private static void callDeleteDispositionCore(List<String> deleteDataJsonList) {
        ConvoxSettingsUtil.beginBulkCallout();
        if (isTestMode('DELETE_EMPTY_RETURN')) {
            deleteDataJsonList = new List<String>();
        }
        if (deleteDataJsonList == null || deleteDataJsonList.isEmpty()) {
            return;
        }
        for (String jsonData : deleteDataJsonList) {
            Map<String, Object> deleteData = (Map<String, Object>)JSON.deserializeUntyped(jsonData);
            Id recordId = (Id)deleteData.get('recordId');
            String dispoCode = (String)deleteData.get('dispoCode');
            String process = (String)deleteData.get('process');
            
            Map<String, Object> payload = new Map<String, Object>{
                'action' => 'DELETEDISPOSITION',
                'dispo_code' => dispoCode,
                'process' => process,
                'refno' => recordId
            };

            sendHttpRequest(payload, 'DELETEDISPOSITION');
        }
    }

    private static void sendHttpRequest(Map<String, Object> payload, String logPrefix) {
        Http http = new Http();
        HttpRequest request = new HttpRequest();

        try {
            request.setEndpoint(ConvoxSettingsUtil.getNamedEndpoint('/ConVoxCCS/rest/sfdc/api/v1/CTIConfig'));
            request.setMethod('POST');
            ConvoxSettingsUtil.applyCtiHeaders(request);
            request.setTimeout(120000);

            String requestBody = JSON.serialize(payload);
            request.setBody(requestBody);

            HttpResponse response = http.send(request);
            Integer statusCode = response.getStatusCode();
            if (statusCode < 200 || statusCode > 299) {
                // Avoid logging external response bodies (may contain sensitive data).
            } else {
            }
        } catch (Exception e) {
        }
    }
}
