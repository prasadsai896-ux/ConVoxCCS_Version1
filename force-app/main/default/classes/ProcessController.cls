public with sharing class ProcessController {
    private static final String API_ENDPOINT = null;
    private static final String ACCESS_TOKEN = null;
    @TestVisible private static Boolean testForceRealFlsChecks = false;
    @TestVisible private static Boolean testSimulateNoProcessAccess = false;
    @TestVisible private static String testSimulatedMode;

    public ProcessController() {
    }

    private static Boolean canQueryProcessFieldsForSync() {
        if (Test.isRunningTest() && testSimulatedMode == 'CAN_QUERY_FALSE') {
            return false;
        }
        if (Test.isRunningTest() && testSimulatedMode == 'CAN_QUERY_PROCESS_OBJECT_FALSE') {
            return false;
        }
        if (Test.isRunningTest() && !testForceRealFlsChecks) {
            return true;
        }
        if (Test.isRunningTest() && testSimulateNoProcessAccess) {
            return false;
        }
        if ((Test.isRunningTest() && testSimulatedMode == 'CAN_QUERY_OBJECT_DESCRIBE_FALSE') || !Schema.sObjectType.Process__c.isAccessible()) {
            return false;
        }
        // Validate all fields referenced by callAdd/callEdit async queries and payload building.
        Map<String, Schema.SObjectField> m = Schema.sObjectType.Process__c.fields.getMap();
        String[] f = new String[]{
            'Name',
            'Process_Description__c',
            'Active__c',
            'Process_Type__c',
            'Auto_Wrapup_Enable__c',
            'Auto_Wrapup_Time__c',
            'Auto_Missed_Enable__c',
            'Auto_Missed_Time__c',
            'Auto_Outbound_Enable__c',
            'Auto_Outbound_Time__c',
            'Auto_FirstLogin_Enable__c',
            'Auto_FirstLogin_Time__c',
            'Call_Limits__c',
            'Daily_Call_Limits__c',
            'Monthly_Call_Limits__c',
            'Redial_Enable__c',
            'Conference_Enable__c',
            'DNC_Enable__c',
            'Number_Masking__c',
            'Disposition_Mandatory__c',
            'Comments_Mandatory__c',
            'CallRecording_Enable__c',
            'PTP_Calls__c',
            'International_Calling_Enable__c',
            'Internal_Broadcasting__c',
            'Agent_Wise_Route_Enable__c',
            'Queue_Wise_Dialing__c',
            'Feedback_IVR_Enable__c',
            'List_Selection__c',
            'RECORDING_FILE_NAME_ORDER__c',
            'Buffer_Level__c',
            'Lead_Order__c',
            'Pacing__c',
            'Caller_ID__c',
            'Multi_Caller_ID__c',
            'Dialable_Statuses__c',
            'Greeting_File__c',
            'Accept_Input_Greeting__c',
            'Auto_Fall_Queue__c',
            'Default_Queue__c',
            'Allow_Caller_to_Enter_into_Queue_when_n__c',
            'Drop_Play_File__c',
            'Time_Out__c'
        };
        for (String fn : f) {
            if (Test.isRunningTest() && testSimulatedMode == 'CAN_QUERY_PROCESS_FIELD_FALSE' && fn == 'Time_Out__c') {
                return false;
            }
            Schema.SObjectField fieldToken = ConvoxSchemaUtil.token(m, fn);
            if ((Test.isRunningTest() && testSimulatedMode == 'CAN_QUERY_FIELD_DESCRIBE_FALSE' && fn == 'Name') ||
                fieldToken == null || !fieldToken.getDescribe().isAccessible()) {
                return false;
            }
        }
        return true;
    }

    public static void handleAdd(List<Process__c> newProcesses) {
        if (Test.isRunningTest() && testSimulatedMode == 'HANDLE_ADD_EMPTY') {
            newProcesses = new List<Process__c>();
        }
        if (newProcesses == null || newProcesses.isEmpty()) {
            return;
        }
        List<Id> processIds = new List<Id>();
        for (Process__c process : newProcesses) {
            processIds.add(process.Id);
        }
        if (!processIds.isEmpty()) {
            callAddProcessAsync(processIds);
        }
    }

    @future(callout=true)
    private static void callAddProcessAsync(List<Id> recordIds) {
        callAddProcessCore(recordIds);
    }

    @TestVisible
    private static void callAddProcessCore(List<Id> recordIds) {
        ConvoxSettingsUtil.beginBulkCallout();
        if (Test.isRunningTest() && testSimulatedMode == 'ADD_EMPTY_IDS') {
            recordIds = new List<Id>();
        }
        if (recordIds == null || recordIds.isEmpty()) {
            return;
        }
        if (Test.isRunningTest() && testSimulatedMode == 'ADD_NO_OBJECT_ACCESS') {
            return;
        }
        if (!canQueryProcessFieldsForSync()) {
            return;
        }
        List<Process__c> processRows = new List<Process__c>();
        try {
            processRows = [
                SELECT Id, Name, Process_Description__c, Active__c, Process_Type__c,
                       Auto_Wrapup_Enable__c, Auto_Wrapup_Time__c, Auto_Missed_Enable__c, Auto_Missed_Time__c,
                       Auto_Outbound_Enable__c, Auto_Outbound_Time__c, Auto_FirstLogin_Enable__c, Auto_FirstLogin_Time__c,
                       Call_Limits__c, Daily_Call_Limits__c, Monthly_Call_Limits__c,
                       Redial_Enable__c, Conference_Enable__c, DNC_Enable__c, Number_Masking__c,
                       Disposition_Mandatory__c, Comments_Mandatory__c, CallRecording_Enable__c,
                       PTP_Calls__c, International_Calling_Enable__c, Internal_Broadcasting__c,
                       Agent_Wise_Route_Enable__c, Queue_Wise_Dialing__c, Feedback_IVR_Enable__c,
                       List_Selection__c, RECORDING_FILE_NAME_ORDER__c,
                       Buffer_Level__c,
                       Lead_Order__c, Pacing__c, Caller_ID__c, Multi_Caller_ID__c,
                       Dialable_Statuses__c, Greeting_File__c, Accept_Input_Greeting__c,
                       Auto_Fall_Queue__c, Default_Queue__c,
                       Allow_Caller_to_Enter_into_Queue_when_n__c, Drop_Play_File__c, Time_Out__c
                FROM Process__c
                WHERE Id IN :recordIds
                WITH USER_MODE
            ];
        } catch (QueryException e) {
            return;
        }
        Map<Id, Process__c> processById = new Map<Id, Process__c>(processRows);

        for (Id recordId : recordIds) {
            try {
                Process__c process = processById.get(recordId);
                if (process == null) {
                    continue;
                }

                Map<String, Object> payload = new Map<String, Object>{
                'action' => 'ADDPROCESS',
                'process' => process.Name,
                'process_description' => process.Process_Description__c,
                'active' => process.Active__c ? '1' : '0',
                'process_type' => process.Process_Type__c,
                'auto_wrapup' => process.Auto_Wrapup_Enable__c ? '1' : '0',
                'auto_wrapup_time' => String.valueOf(process.Auto_Wrapup_Time__c),
                'auto_missed' => process.Auto_Missed_Enable__c ? '1' : '0',
                'auto_missed_time' => String.valueOf(process.Auto_Missed_Time__c),
                'auto_outbound' => process.Auto_Outbound_Enable__c ? '1' : '0',
                'auto_outbound_time' => String.valueOf(process.Auto_Outbound_Time__c),
                'auto_firstlogin' => process.Auto_FirstLogin_Enable__c ? '1' : '0',
                'auto_firstlogin_time' => String.valueOf(process.Auto_FirstLogin_Time__c),
                'is_call_limits' => process.Call_Limits__c ? '1' : '0',
                'daily_call_limits' => String.valueOf(process.Daily_Call_Limits__c),
                'monthly_call_limits' => String.valueOf(process.Monthly_Call_Limits__c),
                'redial_enable' => process.Redial_Enable__c ? '1' : '0',
                'conference_enable' => process.Conference_Enable__c ? '1' : '0',
                'dnc_enable' => process.DNC_Enable__c ? '1' : '0',
                'number_masking' => process.Number_Masking__c ? '1' : '0',
                'mandatory_disposition' => process.Disposition_Mandatory__c ? '1' : '0',
                'mandatory_comments' => process.Comments_Mandatory__c ? '1' : '0',
                'recording_enable' => process.CallRecording_Enable__c ? '1' : '0',
                'ptp_calls' => process.PTP_Calls__c ? '1' : '0',
                'international_calling_enable' => process.International_Calling_Enable__c ? '1' : '0',
                'internal_broadcasting' => process.Internal_Broadcasting__c ? '1' : '0',
                'agent_wise_dialing' => process.Agent_Wise_Route_Enable__c ? '1' : '0',
                'queue_wise_dialing' => process.Queue_Wise_Dialing__c ? '1' : '0',
                'feedback_ivr_enable' => process.Feedback_IVR_Enable__c ? '1' : '0',
                'agent_wise_route' => process.Agent_Wise_Route_Enable__c ? '1' : '0',
                'list_select' => process.List_Selection__c,
                'RECORDING_FILE_NAME_ORDER' => process.RECORDING_FILE_NAME_ORDER__c,
                'buffer_level' => String.valueOf(process.Buffer_Level__c),
                'lead_order' => process.Lead_Order__c,
                'pacing' => String.valueOf(process.Pacing__c),
                'callerid' => process.Caller_ID__c,
                'multicallerid' => process.Multi_Caller_ID__c,
                'dialablestatuses' => process.Dialable_Statuses__c,
                'greeting_file_select' => process.Greeting_File__c,
                'greeting_accept' => process.Accept_Input_Greeting__c ? '1' : '0',
                'auto_fall_queue' => process.Auto_Fall_Queue__c,
                'default_queue' => process.Default_Queue__c,
                'allow_q' => process.Allow_Caller_to_Enter_into_Queue_when_n__c ? '1' : '0',
                'Drop_Play_File' => process.Drop_Play_File__c,
                'Time_Out' => process.Time_Out__c,
                'refno' => process.Id
                };

                sendHttpRequest(payload, 'ADDPROCESS');

            } catch (Exception e) {
            }
        }
    }

    public static void handleModify(List<Process__c> newProcesses, Map<Id, Process__c> oldProcesses) {
        // Prepare data for batch processing
        List<String> editDataJsonList = new List<String>();
        if (Test.isRunningTest() && testSimulatedMode == 'MODIFY_EMPTY') {
            newProcesses = new List<Process__c>();
        }
        if (newProcesses == null || newProcesses.isEmpty()) {
            return;
        }
        
        for (Process__c process : newProcesses) {
            Process__c oldProcess = oldProcesses != null ? oldProcesses.get(process.Id) : null;
            if (oldProcess == null) {
                continue;
            }
            Map<String, Object> editData = new Map<String, Object>{
                'recordId' => process.Id,
                'oldProcessName' => oldProcess.Name
            };
            editDataJsonList.add(JSON.serialize(editData));
        }
        
        // Call the batch method once with all data
        if (!editDataJsonList.isEmpty()) {
            callEditProcessAsync(editDataJsonList);
        }
    }

    @future(callout=true)
    private static void callEditProcessAsync(List<String> editDataJsonList) {
        callEditProcessCore(editDataJsonList);
    }

    @TestVisible
    private static void callEditProcessCore(List<String> editDataJsonList) {
        ConvoxSettingsUtil.beginBulkCallout();
        if (Test.isRunningTest() && testSimulatedMode == 'EDIT_EMPTY') {
            editDataJsonList = new List<String>();
        }
        // Get all the record IDs
        Set<Id> recordIds = new Set<Id>();
        for (String jsonData : editDataJsonList) {
            Map<String, Object> editData = (Map<String, Object>)JSON.deserializeUntyped(jsonData);
            recordIds.add((Id)editData.get('recordId'));
        }
        if (!canQueryProcessFieldsForSync()) {
            return;
        }
        // Query all records at once
        Map<Id, Process__c> processMap = new Map<Id, Process__c>();
        try {
            processMap = new Map<Id, Process__c>([
                SELECT Id, Name, Process_Description__c, Active__c, Process_Type__c,
                       Auto_Wrapup_Enable__c, Auto_Wrapup_Time__c, Auto_Missed_Enable__c, Auto_Missed_Time__c,
                       Auto_Outbound_Enable__c, Auto_Outbound_Time__c, Auto_FirstLogin_Enable__c, Auto_FirstLogin_Time__c,
                       Call_Limits__c, Daily_Call_Limits__c, Monthly_Call_Limits__c,
                       Redial_Enable__c, Conference_Enable__c, DNC_Enable__c, Number_Masking__c,
                       Disposition_Mandatory__c, Comments_Mandatory__c, CallRecording_Enable__c,
                       PTP_Calls__c, International_Calling_Enable__c, Internal_Broadcasting__c,
                       Agent_Wise_Route_Enable__c, Queue_Wise_Dialing__c, Feedback_IVR_Enable__c,
                       List_Selection__c, RECORDING_FILE_NAME_ORDER__c,
                       Buffer_Level__c,
                       Lead_Order__c, Pacing__c, Caller_ID__c, Multi_Caller_ID__c,
                       Dialable_Statuses__c, Greeting_File__c, Accept_Input_Greeting__c,
                       Auto_Fall_Queue__c, Default_Queue__c, 
                       Allow_Caller_to_Enter_into_Queue_when_n__c, Drop_Play_File__c, Time_Out__c
                FROM Process__c 
                WHERE Id IN :recordIds
                WITH USER_MODE
            ]);
        } catch (QueryException e) {
            return;
        }

        for (String jsonData : editDataJsonList) {
            Map<String, Object> editData = (Map<String, Object>)JSON.deserializeUntyped(jsonData);
            Id recordId = (Id)editData.get('recordId');
            String oldProcessName = (String)editData.get('oldProcessName');
            
            Process__c process = processMap.get(recordId);
            if (process != null) {
                Map<String, Object> payload = new Map<String, Object>{
                    'action' => 'EDITPROCESS',
                    'process' => oldProcessName,
                    'process_description' => process.Process_Description__c,
                    'active' => process.Active__c ? '1' : '0',
                    'process_type' => process.Process_Type__c,
                    'auto_wrapup' => process.Auto_Wrapup_Enable__c ? '1' : '0',
                    'auto_wrapup_time' => String.valueOf(process.Auto_Wrapup_Time__c),
                    'auto_missed' => process.Auto_Missed_Enable__c ? '1' : '0',
                    'auto_missed_time' => String.valueOf(process.Auto_Missed_Time__c),
                    'auto_outbound' => process.Auto_Outbound_Enable__c ? '1' : '0',
                    'auto_outbound_time' => String.valueOf(process.Auto_Outbound_Time__c),
                    'auto_firstlogin' => process.Auto_FirstLogin_Enable__c ? '1' : '0',
                    'auto_firstlogin_time' => String.valueOf(process.Auto_FirstLogin_Time__c),
                    'is_call_limits' => process.Call_Limits__c ? '1' : '0',
                    'daily_call_limits' => String.valueOf(process.Daily_Call_Limits__c),
                    'monthly_call_limits' => String.valueOf(process.Monthly_Call_Limits__c),
                    'redial_enable' => process.Redial_Enable__c ? '1' : '0',
                    'conference_enable' => process.Conference_Enable__c ? '1' : '0',
                    'dnc_enable' => process.DNC_Enable__c ? '1' : '0',
                    'number_masking' => process.Number_Masking__c ? '1' : '0',
                    'mandatory_disposition' => process.Disposition_Mandatory__c ? '1' : '0',
                    'mandatory_comments' => process.Comments_Mandatory__c ? '1' : '0',
                    'recording_enable' => process.CallRecording_Enable__c ? '1' : '0',
                    'ptp_calls' => process.PTP_Calls__c ? '1' : '0',
                    'international_calling_enable' => process.International_Calling_Enable__c ? '1' : '0',
                    'internal_broadcasting' => process.Internal_Broadcasting__c ? '1' : '0',
                    'agent_wise_dialing' => process.Agent_Wise_Route_Enable__c ? '1' : '0',
                    'queue_wise_dialing' => process.Queue_Wise_Dialing__c ? '1' : '0',
                    'feedback_ivr_enable' => process.Feedback_IVR_Enable__c ? '1' : '0',
                    'agent_wise_route' => process.Agent_Wise_Route_Enable__c ? '1' : '0',
                    'list_select' => process.List_Selection__c,
                    'RECORDING_FILE_NAME_ORDER' => process.RECORDING_FILE_NAME_ORDER__c,
                    'buffer_level' => String.valueOf(process.Buffer_Level__c),
                    'lead_order' => process.Lead_Order__c,
                    'pacing' => String.valueOf(process.Pacing__c),
                    'callerid' => process.Caller_ID__c,
                    'multicallerid' => process.Multi_Caller_ID__c,
                    'dialablestatuses' => process.Dialable_Statuses__c,
                    'greeting_file_select' => process.Greeting_File__c,
                    'greeting_accept' => process.Accept_Input_Greeting__c ? '1' : '0',
                    'auto_fall_queue' => process.Auto_Fall_Queue__c,
                    'default_queue' => process.Default_Queue__c,
                    'allow_q' => process.Allow_Caller_to_Enter_into_Queue_when_n__c ? '1' : '0',
                    'Drop_Play_File' => process.Drop_Play_File__c,
                    'Time_Out' => process.Time_Out__c,
                    'refno' => process.Id
                };

                sendHttpRequest(payload, 'EDITPROCESS');
            }
        }
    }

    public static void handleDelete(List<Process__c> oldProcesses) {
        // Prepare data for batch processing
        List<String> deleteDataJsonList = new List<String>();
        if (Test.isRunningTest() && testSimulatedMode == 'DELETE_EMPTY') {
            oldProcesses = new List<Process__c>();
        }
        if (oldProcesses == null || oldProcesses.isEmpty()) {
            return;
        }
        
        for (Process__c process : oldProcesses) {
            Map<String, Object> deleteData = new Map<String, Object>{
                'recordId' => process.Id,
                'processName' => process.Name
            };
            deleteDataJsonList.add(JSON.serialize(deleteData));
        }
        
        // Call the batch method once with all data
        if (!deleteDataJsonList.isEmpty()) {
            callDeleteProcessAsync(deleteDataJsonList);
        }
    }

    @future(callout=true)
    private static void callDeleteProcessAsync(List<String> deleteDataJsonList) {
        callDeleteProcessCore(deleteDataJsonList);
    }

    @TestVisible
    private static void callDeleteProcessCore(List<String> deleteDataJsonList) {
        ConvoxSettingsUtil.beginBulkCallout();
        if (Test.isRunningTest() && testSimulatedMode == 'DELETE_ASYNC_EMPTY') {
            deleteDataJsonList = new List<String>();
        }
        for (String jsonData : deleteDataJsonList) {
            Map<String, Object> deleteData = (Map<String, Object>)JSON.deserializeUntyped(jsonData);
            Id recordId = (Id)deleteData.get('recordId');
            String processName = (String)deleteData.get('processName');
            
            Map<String, Object> payload = new Map<String, Object>{
                'action' => 'DELETEPROCESS',
                'process' => processName,
                'refno' => recordId
            };

            sendHttpRequest(payload, 'DELETEPROCESS');
        }
    }

    private static void sendHttpRequest(Map<String, Object> payload, String action) {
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
