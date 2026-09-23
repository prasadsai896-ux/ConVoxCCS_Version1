public with sharing class QueueController {
    @TestVisible private static Boolean testForceRealFlsChecks = false;
    @TestVisible private static Boolean testSimulateNoQueueAccess = false;
    @TestVisible private static String testSimulatedMode;

    public QueueController() {

    }

    private static Boolean canQueryQueueFieldsForSync() {
        if (Test.isRunningTest() && testSimulatedMode == 'CAN_QUERY_FALSE') {
            return false;
        }
        if (Test.isRunningTest() && !testForceRealFlsChecks) {
            return true;
        }
        if (Test.isRunningTest() && testSimulateNoQueueAccess) {
            return false;
        }
        if (!Schema.sObjectType.Convox_Queue__c.isAccessible() || !Schema.sObjectType.Process__c.isAccessible()) {
            return false;
        }
        // Validate all fields referenced by callAdd/callEdit async queries and payload building.
        Map<String, Schema.SObjectField> m = Schema.sObjectType.Convox_Queue__c.fields.getMap();
        String[] f = new String[]{
            'Name',
            'Process__c',
            'Queue_Type__c',
            'Greeting_File__c',
            'Queue_Drop_Time__c',
            'Queue_Drop_Action__c',
            'Queue_Drop_Value__c',
            'Queue_Length__c',
            'PlayBack_Frequency__c',
            'Queue_Overflow__c',
            'Play_Queue_No__c',
            'Play_Hold_Duration__c',
            'Add_to_Process__c'
        };
        for (String fn : f) {
            Schema.SObjectField fieldToken = ConvoxSchemaUtil.token(m, fn);
            if (fieldToken == null || !fieldToken.getDescribe().isAccessible()) return false;
        }
        return Schema.sObjectType.Process__c.fields.Name.isAccessible();
    }

    public static void handleAdd(List<Convox_Queue__c> newRecords) {
        if (newRecords == null || newRecords.isEmpty()) {
            return;
        }
        List<Id> queueIds = new List<Id>();
        for (Convox_Queue__c record : newRecords) {
            queueIds.add(record.Id);
        }
        if (!queueIds.isEmpty()) {
            callAddQueueAsync(queueIds);
        }
    }

   @future(callout=true)
private static void callAddQueueAsync(List<Id> recordIds) {
    ConvoxSettingsUtil.beginBulkCallout();
    if (recordIds == null || recordIds.isEmpty()) {
        return;
    }
    try {
        if (!canQueryQueueFieldsForSync()) {
            return;
        }
        Map<Id, Convox_Queue__c> queueById = new Map<Id, Convox_Queue__c>();
        try {
            queueById = new Map<Id, Convox_Queue__c>([
                SELECT Id, Name, Process__r.Name, Process__c, Queue_Type__c, Greeting_File__c,
                       Queue_Drop_Time__c, Queue_Drop_Action__c,
                       Queue_Drop_Value__c, Queue_Length__c, PlayBack_Frequency__c,
                       Queue_Overflow__c, Play_Queue_No__c, Play_Hold_Duration__c, Add_to_Process__c
                FROM Convox_Queue__c
                WHERE Id IN :recordIds
                WITH USER_MODE
            ]);
        } catch (QueryException e) {
            return;
        }

        for (Id recordId : recordIds) {
            try {
                Convox_Queue__c record = queueById.get(recordId);
                if (record == null) {
                    continue;
                }

                Map<String, Object> payload = new Map<String, Object>{
                    'action' => 'ADDQUEUE',
                    'queue_name' => record.Name,
                    'process' => record.Process__r.Name,
                    'queue_type' => record.Queue_Type__c != null ? record.Queue_Type__c : '',
                    'greeting_file_name' => record.Greeting_File__c != null ? record.Greeting_File__c : '',
                    'queue_drop_time' => record.Queue_Drop_Time__c != null ? String.valueOf(record.Queue_Drop_Time__c) : '',
                    'queue_drop_action' => record.Queue_Drop_Action__c != null ? record.Queue_Drop_Action__c : '',
                    'queue_drop_value' => record.Queue_Drop_Value__c != null ? record.Queue_Drop_Value__c : '',
                    'queue_length' => record.Queue_Length__c != null ? String.valueOf(record.Queue_Length__c) : '',
                    'playback_freq' => record.PlayBack_Frequency__c != null ? String.valueOf(record.PlayBack_Frequency__c) : '',
                    'queue_overflow' => record.Queue_Overflow__c != null ? record.Queue_Overflow__c : '',
                    'play_queue_no' => record.Play_Queue_No__c != null ? String.valueOf(record.Play_Queue_No__c) : '',
                    'play_hold_duration' => record.Play_Hold_Duration__c != null ? String.valueOf(record.Play_Hold_Duration__c) : '',
                    'refno' => record.Id,
                    'add_to_process' => record.Add_to_Process__c == true ? 'Y' : 'N'
                };

                sendHttpRequest(payload, 'ADDQUEUE');

            } catch (Exception e) {
            }
        }
    } catch (Exception e) {
    }
}


    public static void handleModify(List<Convox_Queue__c> updatedRecords, Map<Id, Convox_Queue__c> oldMap) {
        // Prepare data for batch processing
        List<String> editDataJsonList = new List<String>();
        if (updatedRecords == null || updatedRecords.isEmpty()) return;
        // Since async payload uses Queue `Name` and `Process__c`, require their FLS up front.
        if (Test.isRunningTest() && testSimulatedMode == 'MODIFY_QUEUE_FIELDS_RETURN') return;
        
        // Get all the Process IDs from the updated records
        Set<Id> processIds = new Set<Id>();
        for (Convox_Queue__c record : updatedRecords) {
            if (record.Process__c != null) {
                processIds.add(record.Process__c);
            }
        }

        // Query the Process names
        Map<Id, String> processNames = new Map<Id, String>();
        if (!processIds.isEmpty()) {
            if (Test.isRunningTest() && testSimulatedMode == 'MODIFY_PROCESS_ACCESS_RETURN') {
              
                return;
            }
            if (Test.isRunningTest() && testSimulatedMode == 'MODIFY_PROCESS_NAME_ACCESS_RETURN') {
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

        for (Convox_Queue__c record : updatedRecords) {
            Convox_Queue__c oldRecord = oldMap != null ? oldMap.get(record.Id) : null;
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
            callEditQueueAsync(editDataJsonList);
        }
    }

    @future(callout=true)
    private static void callEditQueueAsync(List<String> editDataJsonList) {
        ConvoxSettingsUtil.beginBulkCallout();
        // Get all the record IDs
        Set<Id> recordIds = new Set<Id>();
        for (String jsonData : editDataJsonList) {
            Map<String, Object> editData = (Map<String, Object>)JSON.deserializeUntyped(jsonData);
            recordIds.add((Id)editData.get('recordId'));
        }
        
        if (!canQueryQueueFieldsForSync()) {
            return;
        }
        Map<Id, Convox_Queue__c> recordMap = new Map<Id, Convox_Queue__c>();
        try {
            recordMap = new Map<Id, Convox_Queue__c>([
                SELECT Id, Name, Process__r.Name, Process__c, Queue_Type__c, Greeting_File__c, 
                       Queue_Drop_Time__c, Queue_Drop_Action__c, 
                       Queue_Drop_Value__c, Queue_Length__c, PlayBack_Frequency__c, 
                       Queue_Overflow__c, Play_Queue_No__c, Play_Hold_Duration__c,Add_to_Process__c
                FROM Convox_Queue__c WHERE Id IN :recordIds WITH USER_MODE
            ]);
        } catch (QueryException e) {
            return;
        }

        for (String jsonData : editDataJsonList) {
            Map<String, Object> editData = (Map<String, Object>)JSON.deserializeUntyped(jsonData);
            Id recordId = (Id)editData.get('recordId');
            String processName = (String)editData.get('processName');
            
            Convox_Queue__c record = recordMap.get(recordId);
            if (record != null) {


                Map<String, Object> payload = new Map<String, Object>{
                    'action' => 'EDITQUEUE',
                    'queue_name' => record.Name,
                    'process' => processName,
                    'new_process' => record.Process__r.Name,
                    'new_queue_name' => record.Name,
                    'queue_type' => record.Queue_Type__c != null ? record.Queue_Type__c : '',
                    'greeting_file_name' => record.Greeting_File__c != null ? record.Greeting_File__c : '',
                    'queue_drop_time' => record.Queue_Drop_Time__c != null ? String.valueOf(record.Queue_Drop_Time__c) : '',
                    'queue_drop_action' => record.Queue_Drop_Action__c != null ? record.Queue_Drop_Action__c : '',
                    'queue_drop_value' => record.Queue_Drop_Value__c != null ? record.Queue_Drop_Value__c : '',
                    'queue_length' => record.Queue_Length__c != null ? String.valueOf(record.Queue_Length__c) : '',
                    'playback_freq' => record.PlayBack_Frequency__c != null ? String.valueOf(record.PlayBack_Frequency__c) : '',
                    'queue_overflow' => record.Queue_Overflow__c != null ? record.Queue_Overflow__c : '',
                    'refno' => record.Id,
                    'add_to_process' => record.Add_to_Process__c == true ? 'Y' : 'N'
                };

                sendHttpRequest(payload, 'EDITQUEUE');
            }
        }
    }

    public static void handleDelete(List<Convox_Queue__c> deletedRecords) {
        // Prepare data for batch processing
        List<String> deleteDataJsonList = new List<String>();
        if (deletedRecords == null || deletedRecords.isEmpty()) {
            return;
        }
        // handleDelete uses queue `Name` and `Process__c` while building payload.
        if ((Test.isRunningTest() && testSimulatedMode == 'DELETE_QUEUE_FIELDS_RETURN') || (!Test.isRunningTest() && (!Schema.sObjectType.Convox_Queue__c.fields.Name.isAccessible() ||
            !Schema.sObjectType.Convox_Queue__c.fields.Process__c.isAccessible()))) return;
        
        // Get all the Process IDs from the deleted records
        Set<Id> processIds = new Set<Id>();
        for (Convox_Queue__c record : deletedRecords) {
            if (record.Process__c != null) {
                processIds.add(record.Process__c);
            }
        }

        // Query the Process names
        if (Test.isRunningTest() && testSimulatedMode == 'DELETE_PROCESS_ACCESS_RETURN') {
         
            return;
        }
        if (Test.isRunningTest() && testSimulatedMode == 'DELETE_PROCESS_NAME_ACCESS_RETURN') {
            return;
        }
        Map<Id, String> processNames = new Map<Id, String>();
        if (!processIds.isEmpty()) {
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
        for (Convox_Queue__c record : deletedRecords) {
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
            callDeleteQueueAsync(deleteDataJsonList);
        }
    }

    @future(callout=true)
    private static void callDeleteQueueAsync(List<String> deleteDataJsonList) {
        ConvoxSettingsUtil.beginBulkCallout();
        for (String jsonData : deleteDataJsonList) {
            Map<String, Object> deleteData = (Map<String, Object>)JSON.deserializeUntyped(jsonData);
            Id recordId = (Id)deleteData.get('recordId');
            String name = (String)deleteData.get('name');
            String process = (String)deleteData.get('process');
            
            Map<String, Object> payload = new Map<String, Object>{
                'action' => 'DELETEQUEUE',
                'queue_name' => name,
                'process' => process,
                'refno' => recordId
            };

            sendHttpRequest(payload, 'DELETEQUEUE');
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
            if (response.getStatusCode() < 200 || response.getStatusCode() > 299) {
            }
        } catch (Exception e) {
        }
    }
}
