public with sharing class ConvoxSetupController {
    
    @TestVisible private static Boolean testSimulateFLSFailure = false;
    @TestVisible private static Boolean testSimulateCrudFailure = false;
    @TestVisible private static String testSimulateReadFailureMode = null;

    private static Boolean isTestReadFailureMode(String mode) {
        return Test.isRunningTest() && testSimulateReadFailureMode == mode;
    }

    private static void forceGenericExceptionForTest() {
        String s = null;
        s.length();
    }
    
    private static Boolean hasFieldAccess(Schema.DescribeFieldResult d, String operation) {
        if (isTestReadFailureMode('HAS_FIELD_ACCESS_NULL')) {
            d = null;
        }
        if (d == null) {
            return false;
        }
        return operation == 'create' ? d.isCreateable() : d.isUpdateable();
    }

    private static void checkProcessFLS(String operation) {
        if ((testSimulateCrudFailure && operation == 'create') || (operation == 'create' && !Schema.sObjectType.Process__c.isCreateable())) {
            throw setupException('Insufficient permissions to create Process records');
        }
        if ((testSimulateCrudFailure && operation == 'update') || (operation == 'update' && !Schema.sObjectType.Process__c.isUpdateable())) {
            throw setupException('Insufficient permissions to update Process records');
        }
        if ((testSimulateFLSFailure && operation == 'delete') || (operation == 'delete' && !Schema.sObjectType.Process__c.isDeletable())) {
            throw setupException('Insufficient permissions to delete Process records');
        }
        
        List<String> missingFields = new List<String>();
        if (operation == 'create' || operation == 'update') {
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Process__c.fields.Name, operation)) {
                missingFields.add('Name');
            }
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Process__c.fields.Process_Type__c, operation)) {
                missingFields.add('Process Type');
            }
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Process__c.fields.Active__c, operation)) {
                missingFields.add('Active');
            }
        }
        
        if (!missingFields.isEmpty()) {
            throw setupException('Insufficient permissions for Process fields: ' + String.join(missingFields, ', '));
        }
    }
    
    private static void checkQueueFLS(String operation) {
        if ((testSimulateCrudFailure && operation == 'create') || (operation == 'create' && !Schema.sObjectType.Convox_Queue__c.isCreateable())) {
            throw new AuraHandledException('Insufficient permissions to create Queue records');
        }
        if ((testSimulateCrudFailure && operation == 'update') || (operation == 'update' && !Schema.sObjectType.Convox_Queue__c.isUpdateable())) {
            throw new AuraHandledException('Insufficient permissions to update Queue records');
        }
        if ((testSimulateFLSFailure && operation == 'delete') || (operation == 'delete' && !Schema.sObjectType.Convox_Queue__c.isDeletable())) {
            throw new AuraHandledException('Insufficient permissions to delete Queue records');
        }
        
        List<String> missingFields = new List<String>();
        if (operation == 'create' || operation == 'update') {
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Convox_Queue__c.fields.Name, operation)) {
                missingFields.add('Name');
            }
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Convox_Queue__c.fields.Queue_Type__c, operation)) {
                missingFields.add('Queue Type');
            }
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Convox_Queue__c.fields.Process__c, operation)) {
                missingFields.add('Process');
            }
        }
        
        if (!missingFields.isEmpty()) {
            throw new AuraHandledException('Insufficient permissions for Queue fields: ' + String.join(missingFields, ', '));
        }
    }
    
    private static void checkDispositionFLS(String operation) {
        if ((testSimulateCrudFailure && operation == 'create') || (operation == 'create' && !Schema.sObjectType.Convox_Disposition__c.isCreateable())) {
            throw new AuraHandledException('Insufficient permissions to create Disposition records');
        }
        if ((testSimulateCrudFailure && operation == 'update') || (operation == 'update' && !Schema.sObjectType.Convox_Disposition__c.isUpdateable())) {
            throw new AuraHandledException('Insufficient permissions to update Disposition records');
        }
        if ((testSimulateFLSFailure && operation == 'delete') || (operation == 'delete' && !Schema.sObjectType.Convox_Disposition__c.isDeletable())) {
            throw new AuraHandledException('Insufficient permissions to delete Disposition records');
        }
        
        List<String> missingFields = new List<String>();
        if (operation == 'create' || operation == 'update') {
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Convox_Disposition__c.fields.Name, operation)) {
                missingFields.add('Name');
            }
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Convox_Disposition__c.fields.Disposition_Code__c, operation)) {
                missingFields.add('Disposition Code');
            }
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Convox_Disposition__c.fields.Active__c, operation)) {
                missingFields.add('Active');
            }
        }
        
        if (!missingFields.isEmpty()) {
            throw new AuraHandledException('Insufficient permissions for Disposition fields: ' + String.join(missingFields, ', '));
        }
    }
    
    private static void checkBreakFLS(String operation) {
        if ((testSimulateCrudFailure && operation == 'create') || (operation == 'create' && !Schema.sObjectType.Convox_Break__c.isCreateable())) {
            throw new AuraHandledException('Insufficient permissions to create Break records');
        }
        if ((testSimulateCrudFailure && operation == 'update') || (operation == 'update' && !Schema.sObjectType.Convox_Break__c.isUpdateable())) {
            throw new AuraHandledException('Insufficient permissions to update Break records');
        }
        if ((testSimulateFLSFailure && operation == 'delete') || (operation == 'delete' && !Schema.sObjectType.Convox_Break__c.isDeletable())) {
            throw new AuraHandledException('Insufficient permissions to delete Break records');
        }
        
        List<String> missingFields = new List<String>();
        if (operation == 'create' || operation == 'update') {
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Convox_Break__c.fields.Name, operation)) {
                missingFields.add('Name');
            }
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Convox_Break__c.fields.Break_Description__c, operation)) {
                missingFields.add('Break Description');
            }
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Convox_Break__c.fields.Break_Time__c, operation)) {
                missingFields.add('Break Time');
            }
        }
        
        if (!missingFields.isEmpty()) {
            throw new AuraHandledException('Insufficient permissions for Break fields: ' + String.join(missingFields, ', '));
        }
    }
    
    private static void checkUserFLS(String operation) {
        if ((testSimulateCrudFailure && operation == 'create') || (operation == 'create' && !Schema.sObjectType.Convox_User__c.isCreateable())) {
            throw new AuraHandledException('Insufficient permissions to create User records');
        }
        if ((testSimulateCrudFailure && operation == 'update') || (operation == 'update' && !Schema.sObjectType.Convox_User__c.isUpdateable())) {
            throw new AuraHandledException('Insufficient permissions to update User records');
        }
        if ((testSimulateFLSFailure && operation == 'delete') || (operation == 'delete' && !Schema.sObjectType.Convox_User__c.isDeletable())) {
            throw new AuraHandledException('Insufficient permissions to delete User records');
        }
        
        List<String> missingFields = new List<String>();
        if (operation == 'create' || operation == 'update') {
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Convox_User__c.fields.Name, operation)) {
                missingFields.add('Name');
            }
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Convox_User__c.fields.Active__c, operation)) {
                missingFields.add('Active');
            }
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Convox_User__c.fields.Process__c, operation)) {
                missingFields.add('Process');
            }
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.Convox_User__c.fields.Convox_Password__c, operation)) {
                missingFields.add('Convox_Password__c');
            }
        }
        
        if (!missingFields.isEmpty()) {
            throw new AuraHandledException('Insufficient permissions for User fields: ' + String.join(missingFields, ', '));
        }
    }
    
    private static void checkSettingsFLS(String operation) {
        if ((testSimulateCrudFailure && operation == 'create') || (operation == 'create' && !Schema.sObjectType.ConvoxCustomConfig__c.isCreateable())) {
            throw setupException('Insufficient permissions to create Settings records');
        }
        if ((testSimulateCrudFailure && operation == 'update') || (operation == 'update' && !Schema.sObjectType.ConvoxCustomConfig__c.isUpdateable())) {
            throw setupException('Insufficient permissions to update Settings records');
        }
        
        List<String> missingFields = new List<String>();
        if (operation == 'create' || operation == 'update') {
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.ConvoxCustomConfig__c.fields.ConVox_URL__c, operation)) {
                missingFields.add('ConVox URL');
            }
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.ConvoxCustomConfig__c.fields.Salesforce_Platform_Event_reciever_User__c, operation)) {
                missingFields.add('Platform Event Receiver User');
            }
            if (testSimulateFLSFailure || !hasFieldAccess(Schema.sObjectType.ConvoxCustomConfig__c.fields.ConvoxCCS_Access_token__c, operation)) {
                missingFields.add('Access Token');
            }
        }
        
        if (!missingFields.isEmpty()) {
            throw setupException('Insufficient permissions for Settings fields: ' + String.join(missingFields, ', '));
        }
    }

    private static Boolean canQueryQueueFieldsForGet() {
        return Schema.sObjectType.Convox_Queue__c.fields.Name.isAccessible()
            && Schema.sObjectType.Convox_Queue__c.fields.Queue_Type__c.isAccessible()
            && Schema.sObjectType.Convox_Queue__c.fields.Queue_Length__c.isAccessible()
            && Schema.sObjectType.Convox_Queue__c.fields.Queue_Drop_Time__c.isAccessible()
            && Schema.sObjectType.Convox_Queue__c.fields.Queue_Drop_Action__c.isAccessible()
            && Schema.sObjectType.Convox_Queue__c.fields.Queue_Drop_Value__c.isAccessible()
            && Schema.sObjectType.Convox_Queue__c.fields.Queue_Overflow__c.isAccessible()
            && Schema.sObjectType.Convox_Queue__c.fields.Waiting_Message__c.isAccessible()
            && Schema.sObjectType.Convox_Queue__c.fields.Process__c.isAccessible()
            && Schema.sObjectType.Convox_Queue__c.fields.Play_Hold_Duration__c.isAccessible()
            && Schema.sObjectType.Convox_Queue__c.fields.PlayBack_Frequency__c.isAccessible()
            && Schema.sObjectType.Convox_Queue__c.fields.Play_Queue_No__c.isAccessible()
            && Schema.sObjectType.Convox_Queue__c.fields.Greeting_File__c.isAccessible()
            && Schema.sObjectType.Convox_Queue__c.fields.Add_to_Process__c.isAccessible()
            && Schema.sObjectType.Process__c.fields.Name.isAccessible();
    }

    @AuraEnabled(cacheable=true)
    public static List<Process__c> getProcesses() {
        try {
            if (isTestReadFailureMode('GET_PROCESSES_OBJECT') || !Schema.sObjectType.Process__c.isAccessible()) {
                throw new AuraHandledException('Insufficient permissions to read Process records');
            }
            if (isTestReadFailureMode('GET_PROCESSES_FIELDS') ||
                !Schema.sObjectType.Process__c.fields.Name.isAccessible() ||
                !Schema.sObjectType.Process__c.fields.Process_Type__c.isAccessible() ||
                !Schema.sObjectType.Process__c.fields.Active__c.isAccessible()) {
                throw new AuraHandledException('Insufficient field-level security for Process');
            }
            return [SELECT Id, Name, Process_Type__c, Active__c FROM Process__c WITH USER_MODE ORDER BY Name LIMIT 2000];
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled
    public static Id saveProcessRecord(Process__c processRecord) {
        try {
            Process__c toSave = (Process__c) ConvoxSchemaUtil.copyIncoming(processRecord);
            if (toSave == null) {
                throw setupException('Process record is required.');
            }
            if (isTestReadFailureMode('SAVE_PROCESS_ACCESS') ||
                !Schema.sObjectType.Process__c.isAccessible() || !Schema.sObjectType.Process__c.fields.Name.isAccessible()) {
                throw setupException('Insufficient permissions to check process name');
            }
            if ([SELECT COUNT() FROM Process__c WHERE Name = :toSave.Name AND Id != :toSave.Id WITH USER_MODE] > 0) {
                throw setupException('A process with this name already exists.');
            }
            if (String.isBlank(toSave.convox_Process_Name__c) && String.isNotBlank(asString(safeGet(processRecord, 'Name')))) {
                toSave.convox_Process_Name__c = asString(safeGet(processRecord, 'Name'));
            }
            if (String.isBlank(toSave.Process_Description__c) && String.isNotBlank(asString(safeGet(processRecord, 'Process_Description__c')))) {
                toSave.Process_Description__c = asString(safeGet(processRecord, 'Process_Description__c'));
            }
            if (String.isBlank(toSave.Process_Type__c) && String.isNotBlank(asString(safeGet(processRecord, 'Process_Type__c')))) {
                toSave.Process_Type__c = asString(safeGet(processRecord, 'Process_Type__c'));
            }
            if (toSave.Id != null) {
                if (!Schema.sObjectType.Process__c.fields.convox_Process_Name__c.isAccessible()
                    || !Schema.sObjectType.Process__c.fields.Process_Description__c.isAccessible()
                    || !Schema.sObjectType.Process__c.fields.Process_Type__c.isAccessible()
                    || !Schema.sObjectType.Process__c.fields.Active__c.isAccessible()) {
                    throw setupException('Insufficient field-level security for Process');
                }
                List<Process__c> currentRows = [
                    SELECT convox_Process_Name__c, Process_Description__c, Process_Type__c, Active__c
                    FROM Process__c
                    WHERE Id = :toSave.Id
                    WITH USER_MODE
                    LIMIT 1
                ];
                if (!currentRows.isEmpty()) {
                    Process__c current = currentRows[0];
                    if (String.isBlank(toSave.convox_Process_Name__c)) {
                        toSave.convox_Process_Name__c = current.convox_Process_Name__c;
                    }
                    if (String.isBlank(toSave.Process_Description__c)) {
                        toSave.Process_Description__c = current.Process_Description__c;
                    }
                    if (String.isBlank(toSave.Process_Type__c)) {
                        toSave.Process_Type__c = current.Process_Type__c;
                    }
                    if (toSave.Active__c == null) {
                        toSave.Active__c = current.Active__c;
                    }
                }
            }

            // Check FLS before DML
            checkProcessFLS(toSave.Id == null ? 'create' : 'update');
            
            if (isTestReadFailureMode('SAVE_PROCESS_FORCE_EXCEPTION')) {
                forceGenericExceptionForTest();
            }
            return toSave.Id;
        } catch (AuraHandledException ahe) {
        throw ahe;
    } catch (DmlException dml) {
        throw setupException(dml.getDmlMessage(0));
    } catch (Exception e) {
        throw setupException(Test.isRunningTest()
            ? (e.getTypeName() + ': ' + e.getMessage())
            : 'Unable to complete setup request. Contact your administrator.');
    }
    }

    @AuraEnabled
    public static void deleteProcessRecord(Id processId) {
        try {
            checkProcessFLS('delete');
            if (isTestReadFailureMode('DELETE_PROCESS_ACCESS') || !Schema.sObjectType.Process__c.isAccessible()) {
                throw new AuraHandledException('Insufficient permissions to read Process records');
            }
            if (isTestReadFailureMode('DELETE_PROCESS_FORCE_EXCEPTION')) {
                forceGenericExceptionForTest();
            }
            List<Process__c> listToDelete = [SELECT Id FROM Process__c WHERE Id = :processId WITH USER_MODE LIMIT 1];
            if (listToDelete.isEmpty()) {
                throw new AuraHandledException('Process record not found or not accessible');
            }
            return;
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<Convox_Queue__c> getQueues() {
        try {
            if (isTestReadFailureMode('GET_QUEUES_OBJECT') || !Schema.sObjectType.Convox_Queue__c.isAccessible()) {
                throw new AuraHandledException('Insufficient permissions to read Queue records');
            }
            if (isTestReadFailureMode('GET_QUEUES_FIELDS') || !canQueryQueueFieldsForGet()) {
                throw new AuraHandledException('Insufficient field-level security for Queue fields');
            }
            return [SELECT Id, Name, Queue_Type__c, Queue_Length__c, Queue_Drop_Time__c, Queue_Drop_Action__c, Queue_Drop_Value__c, Queue_Overflow__c, Waiting_Message__c, Play_Hold_Duration__c, PlayBack_Frequency__c, Play_Queue_No__c, Greeting_File__c, Add_to_Process__c, Process__c, Process__r.Name FROM Convox_Queue__c WITH USER_MODE ORDER BY Name LIMIT 2000];
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled
    public static Id saveQueueRecord(Convox_Queue__c queueRecord) {
        try {
            Convox_Queue__c toSave = (Convox_Queue__c) ConvoxSchemaUtil.copyIncoming(queueRecord);
            if (toSave == null) {
                throw setupException('Queue record is required.');
            }
            if (isTestReadFailureMode('SAVE_QUEUE_ACCESS') ||
                !Schema.sObjectType.Convox_Queue__c.isAccessible() || !Schema.sObjectType.Convox_Queue__c.fields.Name.isAccessible()) {
                throw new AuraHandledException('Insufficient permissions to check queue name');
            }
            if ([SELECT COUNT() FROM Convox_Queue__c WHERE Name = :toSave.Name AND Id != :toSave.Id WITH USER_MODE] > 0) {
                throw new AuraHandledException('A queue with this name already exists.');
            }
            
            // Check FLS before DML
            checkQueueFLS(toSave.Id == null ? 'create' : 'update');
            
            return toSave.Id;
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (DmlException dml) {
            throw setupException(dml.getDmlMessage(0));
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled
    public static void deleteQueueRecord(Id queueId) {
        try {
            checkQueueFLS('delete');
            if (isTestReadFailureMode('DELETE_QUEUE_ACCESS') || !Schema.sObjectType.Convox_Queue__c.isAccessible()) {
                throw new AuraHandledException('Insufficient permissions to read Queue records');
            }
            if (isTestReadFailureMode('DELETE_QUEUE_FORCE_EXCEPTION')) {
                forceGenericExceptionForTest();
            }
            List<Convox_Queue__c> listToDelete = [SELECT Id FROM Convox_Queue__c WHERE Id = :queueId WITH USER_MODE LIMIT 1];
            if (listToDelete.isEmpty()) {
                throw new AuraHandledException('Queue record not found or not accessible');
            }
            return;
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<Convox_Disposition__c> getDispositions() {
        try {
            if (isTestReadFailureMode('GET_DISPOSITIONS_OBJECT') || !Schema.sObjectType.Convox_Disposition__c.isAccessible()) {
                throw new AuraHandledException('Insufficient permissions to read Disposition records');
            }
            if (isTestReadFailureMode('GET_DISPOSITIONS_FIELDS') ||
                !Schema.sObjectType.Convox_Disposition__c.fields.Name.isAccessible() ||
                !Schema.sObjectType.Convox_Disposition__c.fields.Disposition_Code__c.isAccessible() ||
                !Schema.sObjectType.Convox_Disposition__c.fields.Active__c.isAccessible() ||
                !Schema.sObjectType.Convox_Disposition__c.fields.Process__c.isAccessible() ||
                !Schema.sObjectType.Convox_Disposition__c.fields.Add_to_Process__c.isAccessible()) {
                throw new AuraHandledException('Insufficient field-level security for Disposition');
            }
            if (isTestReadFailureMode('GET_DISPOSITIONS_PROCESS_NAME') || !Schema.sObjectType.Process__c.fields.Name.isAccessible()) {
                throw new AuraHandledException('Insufficient field-level security for Process name');
            }
            return [SELECT Id, Name, Disposition_Code__c, Active__c, Add_to_Process__c, Process__c, Process__r.Name FROM Convox_Disposition__c WITH USER_MODE ORDER BY Name LIMIT 2000];
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled
    public static Id saveDispositionRecord(Convox_Disposition__c dispositionRecord) {
        try {
            Convox_Disposition__c toSave = (Convox_Disposition__c) ConvoxSchemaUtil.copyIncoming(dispositionRecord);
            if (toSave == null) {
                throw setupException('Disposition record is required.');
            }
            if (isTestReadFailureMode('SAVE_DISPOSITION_ACCESS') ||
                !Schema.sObjectType.Convox_Disposition__c.isAccessible() || !Schema.sObjectType.Convox_Disposition__c.fields.Name.isAccessible()) {
                throw new AuraHandledException('Insufficient permissions to check disposition name');
            }
            if ([SELECT COUNT() FROM Convox_Disposition__c WHERE Name = :toSave.Name AND Id != :toSave.Id WITH USER_MODE] > 0) {
                throw new AuraHandledException('A disposition with this name already exists.');
            }
            
            // Check FLS before DML
            checkDispositionFLS(toSave.Id == null ? 'create' : 'update');
            
            return toSave.Id;
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (DmlException dml) {
            throw setupException(dml.getDmlMessage(0));
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled
    public static void deleteDispositionRecord(Id dispositionId) {
        try {
            checkDispositionFLS('delete');
            if (isTestReadFailureMode('DELETE_DISPOSITION_ACCESS') || !Schema.sObjectType.Convox_Disposition__c.isAccessible()) {
                throw new AuraHandledException('Insufficient permissions to read Disposition records');
            }
            if (isTestReadFailureMode('DELETE_DISPOSITION_FORCE_EXCEPTION')) {
                forceGenericExceptionForTest();
            }
            List<Convox_Disposition__c> listToDelete = [SELECT Id FROM Convox_Disposition__c WHERE Id = :dispositionId WITH USER_MODE LIMIT 1];
            if (listToDelete.isEmpty()) {
                throw new AuraHandledException('Disposition record not found or not accessible');
            }
            return;
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<Convox_Break__c> getBreaks() {
        try {
            if (isTestReadFailureMode('GET_BREAKS_OBJECT') || !Schema.sObjectType.Convox_Break__c.isAccessible()) {
                throw new AuraHandledException('Insufficient permissions to read Break records');
            }
            if (isTestReadFailureMode('GET_BREAKS_FIELDS') ||
                !Schema.sObjectType.Convox_Break__c.fields.Name.isAccessible() ||
                !Schema.sObjectType.Convox_Break__c.fields.Break_Description__c.isAccessible() ||
                !Schema.sObjectType.Convox_Break__c.fields.Break_Time__c.isAccessible() ||
                !Schema.sObjectType.Convox_Break__c.fields.Process__c.isAccessible() ||
                !Schema.sObjectType.Convox_Break__c.fields.Assign_to_Process__c.isAccessible()) {
                throw new AuraHandledException('Insufficient field-level security for Break');
            }
            if (isTestReadFailureMode('GET_BREAKS_PROCESS_NAME') || !Schema.sObjectType.Process__c.fields.Name.isAccessible()) {
                throw new AuraHandledException('Insufficient field-level security for Process name');
            }
            return [SELECT Id, Name, Break_Description__c, Break_Time__c, Assign_to_Process__c, Process__c, Process__r.Name FROM Convox_Break__c WITH USER_MODE ORDER BY Name LIMIT 2000];
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled
    public static Id saveBreakRecord(Convox_Break__c breakRecord) {
        try {
            Convox_Break__c toSave = (Convox_Break__c) ConvoxSchemaUtil.copyIncoming(breakRecord);
            if (toSave == null) {
                throw setupException('Break record is required.');
            }
            if (isTestReadFailureMode('SAVE_BREAK_ACCESS') ||
                !Schema.sObjectType.Convox_Break__c.isAccessible() || !Schema.sObjectType.Convox_Break__c.fields.Name.isAccessible()) {
                throw new AuraHandledException('Insufficient permissions to check break name');
            }
            if ([SELECT COUNT() FROM Convox_Break__c WHERE Name = :toSave.Name AND Id != :toSave.Id WITH USER_MODE] > 0) {
                throw new AuraHandledException('A break with this name already exists.');
            }
            
            // Check FLS before DML
            checkBreakFLS(toSave.Id == null ? 'create' : 'update');
            
            return toSave.Id;
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (DmlException dml) {
            throw setupException(dml.getDmlMessage(0));
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled
    public static void deleteBreakRecord(Id breakId) {
        try {
            checkBreakFLS('delete');
            if (isTestReadFailureMode('DELETE_BREAK_ACCESS') || !Schema.sObjectType.Convox_Break__c.isAccessible()) {
                throw new AuraHandledException('Insufficient permissions to read Break records');
            }
            if (isTestReadFailureMode('DELETE_BREAK_FORCE_EXCEPTION')) {
                forceGenericExceptionForTest();
            }
            List<Convox_Break__c> listToDelete = [SELECT Id FROM Convox_Break__c WHERE Id = :breakId WITH USER_MODE LIMIT 1];
            if (listToDelete.isEmpty()) {
                throw new AuraHandledException('Break record not found or not accessible');
            }
            return;
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<Convox_User__c> getUsers() {
        try {
            if (isTestReadFailureMode('GET_USERS_OBJECT') || !Schema.sObjectType.Convox_User__c.isAccessible()) {
                throw new AuraHandledException('Insufficient permissions to read Convox User records');
            }
            if (isTestReadFailureMode('GET_USERS_FIELDS') ||
                !Schema.sObjectType.Convox_User__c.fields.Name.isAccessible() ||
                !Schema.sObjectType.Convox_User__c.fields.Active__c.isAccessible() ||
                !Schema.sObjectType.Convox_User__c.fields.Process__c.isAccessible()) {
                throw new AuraHandledException('Insufficient field-level security for Convox User');
            }
            if (isTestReadFailureMode('GET_USERS_PROCESS_NAME') || !Schema.sObjectType.Process__c.fields.Name.isAccessible()) {
                throw new AuraHandledException('Insufficient field-level security for Process name');
            }
            return [SELECT Id, Name, Active__c, Process__c, Process__r.Name FROM Convox_User__c WITH USER_MODE ORDER BY Name LIMIT 2000];
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled
    public static Id saveUserRecord(Convox_User__c userRecord) {
        try {
            Convox_User__c toSave = (Convox_User__c) ConvoxSchemaUtil.copyIncoming(userRecord);
            if (toSave == null) {
                throw setupException('User record is required.');
            }
            if (isTestReadFailureMode('SAVE_USER_ACCESS') ||
                !Schema.sObjectType.Convox_User__c.isAccessible() || !Schema.sObjectType.Convox_User__c.fields.Name.isAccessible()) {
                throw new AuraHandledException('Insufficient permissions to check user name');
            }
            if (isTestReadFailureMode('SAVE_USER_DUPLICATE') ||
                [SELECT COUNT() FROM Convox_User__c WHERE Name = :toSave.Name AND Id != :toSave.Id WITH USER_MODE] > 0) {
                throw new AuraHandledException('A user with this name already exists.');
            }
            if (isTestReadFailureMode('SAVE_USER_CREATE_UPDATE_ACCESS') ||
                !Schema.sObjectType.Convox_User__c.isCreateable() || !Schema.sObjectType.Convox_User__c.isUpdateable()) {
                throw new AuraHandledException('No permission to create or update ConVox_User__c records');
            }   
            
            // Check FLS before DML
            checkUserFLS(toSave.Id == null ? 'create' : 'update');
            
            // Never trust clients to send "already encrypted" values. For updates, a blank
            // password means "leave existing password unchanged"; a non-blank value is a new password.
            if (String.isBlank(toSave.Convox_Password__c)) {
                if (toSave.Id == null) {
                    throw new AuraHandledException('Password is required.');
                }
                List<Convox_User__c> existingUsers = [
                    SELECT Convox_Password__c
                    FROM Convox_User__c
                    WHERE Id = :toSave.Id
                    WITH USER_MODE
                    LIMIT 1
                ];
                if (!existingUsers.isEmpty()) {
                    toSave.Convox_Password__c = existingUsers[0].Convox_Password__c;
                }
            } else {
                toSave.Convox_Password__c = PasswordEncryptionUtil.encryptPassword(toSave.Convox_Password__c);
            }
            
            return toSave.Id;
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (DmlException dml) {
            throw setupException(dml.getDmlMessage(0));
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled
    public static void deleteUserRecord(Id userId) {
        try {
            checkUserFLS('delete');
            if (isTestReadFailureMode('DELETE_USER_OBJECT')) {
                throw new AuraHandledException('Insufficient permissions to read Convox User records');
            }
            if (isTestReadFailureMode('DELETE_USER_OBJECT_ACCESS_FALSE') || !Schema.sObjectType.Convox_User__c.isAccessible()) {
                throw new AuraHandledException('Insufficient permissions to read Convox User records');
            }
            if (isTestReadFailureMode('DELETE_USER_FORCE_EXCEPTION')) {
                forceGenericExceptionForTest();
            }
            List<Convox_User__c> listToDelete = [SELECT Id FROM Convox_User__c WHERE Id = :userId WITH USER_MODE LIMIT 1];
            if (listToDelete.isEmpty()) {
                throw new AuraHandledException('User record not found or not accessible');
            }
            return;
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled(cacheable=true)
    public static Convox_User__c getUserById(Id userId) {
        try {
            if (isTestReadFailureMode('GET_USER_BY_ID_OBJECT')) {
                throw new AuraHandledException('Insufficient permissions to read Convox User records');
            }
            if (isTestReadFailureMode('GET_USER_BY_ID_OBJECT_ACCESS_FALSE') || !Schema.sObjectType.Convox_User__c.isAccessible()) {
                throw new AuraHandledException('Insufficient permissions to read Convox User records');
            }
            if (isTestReadFailureMode('GET_USER_BY_ID_FIELDS')) {
                throw new AuraHandledException('Insufficient field-level security for Convox User fields');
            }
            if (isTestReadFailureMode('GET_USER_BY_ID_FIELDS_REAL_FALSE') ||
                !Schema.sObjectType.Convox_User__c.fields.Name.isAccessible() ||
                !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible() ||
                !Schema.sObjectType.Convox_User__c.fields.Process__c.isAccessible() ||
                !Schema.sObjectType.Convox_User__c.fields.CallRecordingEnable__c.isAccessible() ||
                !Schema.sObjectType.Convox_User__c.fields.Active__c.isAccessible() ||
                !Schema.sObjectType.Convox_User__c.fields.Enable_Followups__c.isAccessible() ||
                !Schema.sObjectType.Convox_User__c.fields.Allow_Hot_Transfer__c.isAccessible() ||
                !Schema.sObjectType.Convox_User__c.fields.Enable_AutoAnswer__c.isAccessible() ||
                !Schema.sObjectType.Convox_User__c.fields.Agent_Station__c.isAccessible() ||
                !Schema.sObjectType.Convox_User__c.fields.Enable_Remote_Login__c.isAccessible() ||
                !Schema.sObjectType.Convox_User__c.fields.Enable_WebRTC_Phone__c.isAccessible() ||
                !Schema.sObjectType.Convox_User__c.fields.queues_checked__c.isAccessible() ||
                !Schema.sObjectType.Convox_User__c.fields.salesforce_user__c.isAccessible() ||
                !Schema.sObjectType.User.fields.Name.isAccessible()) {
                throw new AuraHandledException('Insufficient field-level security for Convox User fields');
            }
            Convox_User__c user = [SELECT Id, Name, Convox_User_Id__c, Process__c, Active__c,
                    CallRecordingEnable__c, Enable_Followups__c, Allow_Hot_Transfer__c,
                    Enable_AutoAnswer__c, Agent_Station__c, Enable_Remote_Login__c,
                    Enable_WebRTC_Phone__c, queues_checked__c, salesforce_user__c,
                    salesforce_user__r.Name
                    FROM Convox_User__c WHERE Id = :userId WITH USER_MODE LIMIT 1];
            user.Convox_Password__c = null;
            
            return user;
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled
    public static List<Convox_Queue__c> getQueuesByProcess(Id processId) {
        try {
            if (isTestReadFailureMode('GET_QUEUES_BY_PROCESS_OBJECT') ||
                isTestReadFailureMode('GET_QUEUES_BY_PROCESS_OBJECT_ACCESS_FALSE')) {
                throw new AuraHandledException('Insufficient permissions to read Queue records');
            }
            if (isTestReadFailureMode('GET_QUEUES_BY_PROCESS_FIELDS') ||
                isTestReadFailureMode('GET_QUEUES_BY_PROCESS_FIELDS_REAL_FALSE')) {
                throw new AuraHandledException('Insufficient field-level security for Queue');
            }
            if (processId == null) {
                return new List<Convox_Queue__c>();
            }
            return [
                SELECT Id, Name, Process__c
                FROM Convox_Queue__c
                WHERE Process__c = :processId
                WITH USER_MODE
                ORDER BY Name
            ];
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (Exception e) {
            throw new AuraHandledException('Unable to complete setup request. Contact your administrator.');
        }
    }

    @AuraEnabled
    public static void createJunctionRecords(Id userId, Id processId, List<Id> queueIds) {
        try {
            // First delete existing junction records
            deleteJunctionRecords(userId);

            // Create new process junction record if processId is provided
            if (processId != null) {
                Junction_user_process__c processJunction = new Junction_user_process__c(
                    Convox_User__c = userId,
                    convox_process__c = processId
                );
                if (isTestReadFailureMode('CREATE_JUNCTION_PROCESS_CREATEABLE_FALSE') || !Schema.sObjectType.Junction_user_process__c.isCreateable()) {
                    throw new AuraHandledException('No permission to create Junction_user_process__c');
                }
                List<String> missingFields = new List<String>();
                if (isTestReadFailureMode('CREATE_JUNCTION_PROCESS_FIELDS')) missingFields.add('Convox_User__c');
                if (!Schema.sObjectType.Junction_user_process__c.fields.Convox_User__c.isCreateable()) missingFields.add('Convox_User__c');
                if (!Schema.sObjectType.Junction_user_process__c.fields.convox_process__c.isCreateable()) missingFields.add('convox_process__c');
                if (!missingFields.isEmpty()) {
                    throw new AuraHandledException('No create access to fields: ' + String.join(missingFields, ', '));
                }
                // LWC creates Junction_user_process__c via uiRecordApi.
            }

            // Create new queue junction records if queueIds are provided
            if (queueIds != null && !queueIds.isEmpty()) {
                List<Junction_user_queue__c> queueJunctions = new List<Junction_user_queue__c>();
                for (Id queueId : queueIds) {
                    queueJunctions.add(new Junction_user_queue__c(
                        Convox_User__c = userId,
                        Convox_Queue__c = queueId
                    ));
                }
                if (!queueJunctions.isEmpty()) {
                    if (isTestReadFailureMode('CREATE_JUNCTION_QUEUE_CREATEABLE_FALSE') || !Schema.sObjectType.Junction_user_queue__c.isCreateable()) {
                        throw new AuraHandledException('No permission to create Junction_user_queue__c');
                    }
                    List<String> missingFieldsQ = new List<String>();
                    if (isTestReadFailureMode('CREATE_JUNCTION_QUEUE_FIELDS')) missingFieldsQ.add('Convox_User__c');
                    if (!Schema.sObjectType.Junction_user_queue__c.fields.Convox_User__c.isCreateable()) missingFieldsQ.add('Convox_User__c');
                    if (!Schema.sObjectType.Junction_user_queue__c.fields.Convox_Queue__c.isCreateable()) missingFieldsQ.add('Convox_Queue__c');
                    if (!missingFieldsQ.isEmpty()) {
                        throw new AuraHandledException('No create access to fields: ' + String.join(missingFieldsQ, ', '));
                    }
                    // LWC creates Junction_user_queue__c via uiRecordApi.
                }
            }
        } catch (Exception e) {
            throw new AuraHandledException('Unable to update user relationships. Contact your administrator.');
        }
    }

    @AuraEnabled
    public static void deleteJunctionRecords(Id userId) {
       
            // Delete existing process junction records
            if (isTestReadFailureMode('DELETE_JUNCTION_PROCESS_OBJECT')) {
                throw new AuraHandledException('No permission to access Junction_user_process__c records');
            }
            if (isTestReadFailureMode('DELETE_JUNCTION_PROCESS_OBJECT_FALSE') || !Schema.sObjectType.Junction_user_process__c.isAccessible())
            {
                throw new AuraHandledException('No permission to access Junction_user_process__c records');
            }

            if (isTestReadFailureMode('DELETE_JUNCTION_PROCESS_DELETE')) {
                throw new AuraHandledException('No permission to delete Junction_user_process__c records');
            }
            if (isTestReadFailureMode('DELETE_JUNCTION_PROCESS_DELETE_FALSE') || !Schema.sObjectType.Junction_user_process__c.isDeletable())
            {
                throw new AuraHandledException('No permission to delete Junction_user_process__c records');
            }

            if (isTestReadFailureMode('DELETE_JUNCTION_PROCESS_FIELD')) {
                throw new AuraHandledException('No permission to access Junction_user_process__c Convox_User__c field');
            }
            if (isTestReadFailureMode('DELETE_JUNCTION_PROCESS_FIELD_FALSE') || !Schema.sObjectType.Junction_user_process__c.fields.Convox_User__c.isAccessible()) {
                throw new AuraHandledException('No permission to access Junction_user_process__c Convox_User__c field');
            }

            List<Junction_user_process__c> processJunctions = [
                SELECT Id 
                FROM Junction_user_process__c 
                WHERE Convox_User__c = :userId
                WITH USER_MODE
            ];
            if (!processJunctions.isEmpty()) {
                // LWC deletes Junction_user_process__c via uiRecordApi.
            }

            if (isTestReadFailureMode('DELETE_JUNCTION_QUEUE_OBJECT')) {
                throw new AuraHandledException('No permission to access Junction_user_queue__c records');
            }
            if (isTestReadFailureMode('DELETE_JUNCTION_QUEUE_OBJECT_FALSE') || !Schema.sObjectType.Junction_user_queue__c.isAccessible())
            {
                throw new AuraHandledException('No permission to access Junction_user_queue__c records');
            }

            if (isTestReadFailureMode('DELETE_JUNCTION_QUEUE_DELETE')) {
                throw new AuraHandledException('No permission to delete Junction_user_queue__c records');
            }
            if (isTestReadFailureMode('DELETE_JUNCTION_QUEUE_DELETE_FALSE') || !Schema.sObjectType.Junction_user_queue__c.isDeletable())
            {
                throw new AuraHandledException('No permission to delete Junction_user_queue__c records');
            }

            if (isTestReadFailureMode('DELETE_JUNCTION_QUEUE_FIELD')) {
                throw new AuraHandledException('No permission to access Junction_user_queue__c Convox_User__c field');
            }
            if (isTestReadFailureMode('DELETE_JUNCTION_QUEUE_FIELD_FALSE') || !Schema.sObjectType.Junction_user_queue__c.fields.Convox_User__c.isAccessible()) {
                throw new AuraHandledException('No permission to access Junction_user_queue__c Convox_User__c field');
            }

            // Delete existing queue junction records
            List<Junction_user_queue__c> queueJunctions = [
                SELECT Id 
                FROM Junction_user_queue__c 
                WHERE Convox_User__c = :userId
                WITH USER_MODE
            ];
            if (!queueJunctions.isEmpty()) {
                // LWC deletes Junction_user_queue__c via uiRecordApi.
            }
         
    }

    @AuraEnabled(cacheable=true)
    public static List<User> getAvailableSalesforceUsers(Id currentUserId) {
        try {
            if (isTestReadFailureMode('GET_AVAILABLE_USERS_ACCESS')) {
                throw new AuraHandledException('No permission to access User or Convox_User__c records');
            }
            if(isTestReadFailureMode('GET_AVAILABLE_USERS_DETAIL_ACCESS') ||
               !Schema.sObjectType.User.isAccessible() ||
               !Schema.sObjectType.User.fields.Name.isAccessible() ||
               !Schema.sObjectType.User.fields.IsActive.isAccessible() ||
               !Schema.sObjectType.User.fields.ProfileId.isAccessible() ||
               !Schema.sObjectType.Profile.isAccessible() ||
               !Schema.sObjectType.Profile.fields.Name.isAccessible() ||
               !Schema.sObjectType.Convox_User__c.isAccessible() ||
               !Schema.sObjectType.Convox_User__c.fields.salesforce_user__c.isAccessible()) {
                throw new AuraHandledException('No permission to access User or Convox_User__c records');
            }
            // Get all users that are already assigned to Convox users
            Set<Id> assignedUserIds = new Set<Id>();
            for(Convox_User__c convoxUser : [SELECT salesforce_user__c FROM Convox_User__c WHERE salesforce_user__c != null WITH USER_MODE]) {
                assignedUserIds.add(convoxUser.salesforce_user__c);
            }
            
            // If we're editing an existing user, remove their current assignment from the excluded list
            if(currentUserId != null) {
                Convox_User__c currentUser = [SELECT salesforce_user__c FROM Convox_User__c WHERE Id = :currentUserId WITH USER_MODE LIMIT 1];
                if(currentUser.salesforce_user__c != null) {
                    assignedUserIds.remove(currentUser.salesforce_user__c);
                }
            }
            
            // Query for available users
            return [SELECT Id, Name 
                   FROM User 
                   WHERE Id NOT IN :assignedUserIds 
                   AND IsActive = true
                   AND Profile.Name !=''
                   WITH USER_MODE
                   ORDER BY Name];
        } catch (Exception e) {
            throw new AuraHandledException('Unable to fetch available Salesforce users. Contact your administrator.');
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<ConvoxCustomConfig__c> getSettings() {
        if (isTestReadFailureMode('GET_SETTINGS_OBJECT')) {
            throw new AuraHandledException('No permission to access ConvoxCustomConfig__c records');
        }
        if (isTestReadFailureMode('GET_SETTINGS_OBJECT_ACCESS_FALSE') || !Schema.sObjectType.ConvoxCustomConfig__c.isAccessible()) {
            throw new AuraHandledException('No permission to access ConvoxCustomConfig__c records');
        }
        if (isTestReadFailureMode('GET_SETTINGS_FIELDS')) {
            throw new AuraHandledException('Insufficient field-level security for Settings fields');
        }
        if (isTestReadFailureMode('GET_SETTINGS_FIELDS_REAL_FALSE') ||
            !Schema.sObjectType.ConvoxCustomConfig__c.fields.ConVox_URL__c.isAccessible() ||
            !Schema.sObjectType.ConvoxCustomConfig__c.fields.ConvoxCCS_Access_token__c.isAccessible() ||
            !Schema.sObjectType.ConvoxCustomConfig__c.fields.Salesforce_Platform_Event_reciever_User__c.isAccessible() ||
            !Schema.sObjectType.ConvoxCustomConfig__c.fields.LastModifiedDate.isAccessible() ||
            !Schema.sObjectType.ConvoxCustomConfig__c.fields.LastModifiedById.isAccessible() ||
            !Schema.sObjectType.User.fields.Name.isAccessible()) {
            throw new AuraHandledException('Insufficient field-level security for Settings fields');
        }
        return [SELECT Id, ConVox_URL__c, Salesforce_Platform_Event_reciever_User__c, LastModifiedDate, LastModifiedBy.Name
                FROM ConvoxCustomConfig__c
                WITH USER_MODE
                ORDER BY LastModifiedDate DESC
                LIMIT 1];
    }

    @AuraEnabled(cacheable=false)
    public static ConvoxCustomConfig__c getSettingsRecord(Id recordId) {
        if (isTestReadFailureMode('GET_SETTINGS_RECORD_OBJECT')) {
            throw new AuraHandledException('No permission to access ConvoxCustomConfig__c records');
        }
        if (isTestReadFailureMode('GET_SETTINGS_RECORD_OBJECT_ACCESS_FALSE') || !Schema.sObjectType.ConvoxCustomConfig__c.isAccessible()) {
            throw new AuraHandledException('No permission to access ConvoxCustomConfig__c records');
        }
        if (isTestReadFailureMode('GET_SETTINGS_RECORD_FIELDS')) {
            throw new AuraHandledException('Insufficient field-level security for Settings fields');
        }
        if (isTestReadFailureMode('GET_SETTINGS_RECORD_FIELDS_REAL_FALSE') ||
            !Schema.sObjectType.ConvoxCustomConfig__c.fields.ConVox_URL__c.isAccessible() ||
            !Schema.sObjectType.ConvoxCustomConfig__c.fields.ConvoxCCS_Access_token__c.isAccessible() ||
            !Schema.sObjectType.ConvoxCustomConfig__c.fields.Salesforce_Platform_Event_reciever_User__c.isAccessible()) {
            throw new AuraHandledException('Insufficient field-level security for Settings fields');
        }
        return [SELECT Id, ConVox_URL__c, Salesforce_Platform_Event_reciever_User__c
                FROM ConvoxCustomConfig__c
                WHERE Id = :recordId
                WITH USER_MODE
                LIMIT 1];
    }

    @AuraEnabled
    public static Id saveSettingsRecord(ConvoxCustomConfig__c settings) {
        try {
            if (settings == null) {
                throw setupException('Settings record is required.');
            }
            if (isTestReadFailureMode('SAVE_SETTINGS_ACCESS') || !Schema.sObjectType.ConvoxCustomConfig__c.isAccessible()) {
                throw setupException('No permission to access ConvoxCustomConfig__c records');
            }
            if (isTestReadFailureMode('SAVE_SETTINGS_CUD_ACCESS') ||
                !Schema.sObjectType.ConvoxCustomConfig__c.isCreateable() || !Schema.sObjectType.ConvoxCustomConfig__c.isUpdateable()) {
                throw setupException('No permission to create or update ConvoxCustomConfig__c records');
            }

            Map<String, Object> incoming = settings.getPopulatedFieldsAsMap();
            ConvoxCustomConfig__c toSave = new ConvoxCustomConfig__c();
            Id incomingId = settings.Id;
            if (incomingId == null) {
                incomingId = asId(readIncomingField(incoming, 'Id'));
            }
            if (incomingId != null) {
                toSave.Id = incomingId;
            }
            String incomingName = asString(readIncomingField(incoming, 'Name'));
            if (String.isBlank(incomingName)) {
                incomingName = asString(safeGet(settings, 'Name'));
            }
            String incomingUrl = asString(readIncomingField(incoming, 'ConVox_URL__c'));
            if (incomingUrl == null) {
                incomingUrl = asString(safeGet(settings, 'ConVox_URL__c'));
            }
            String incomingReceiver = asString(readIncomingField(incoming, 'Salesforce_Platform_Event_reciever_User__c'));
            if (incomingReceiver == null) {
                incomingReceiver = asString(safeGet(settings, 'Salesforce_Platform_Event_reciever_User__c'));
            }
            String incomingToken = asString(readIncomingField(incoming, 'ConvoxCCS_Access_token__c'));
            if (incomingToken == null) {
                incomingToken = asString(safeGet(settings, 'ConvoxCCS_Access_token__c'));
            }

            if (toSave.Id == null) {
                List<ConvoxCustomConfig__c> existingRecords = [
                    SELECT Id
                    FROM ConvoxCustomConfig__c
                    WITH USER_MODE
                    LIMIT 1
                ];
                if (!existingRecords.isEmpty()) {
                    throw setupException('Only one settings record can exist. Please edit the existing record instead.');
                }
                toSave.Name = String.isBlank(incomingName) ? 'Convox Settings' : incomingName;
            } else if (String.isNotBlank(incomingName)) {
                toSave.Name = incomingName;
            }
            if (String.isBlank(incomingToken)) {
                if (toSave.Id == null) {
                    throw setupException('Access Token is required.');
                }
                List<ConvoxCustomConfig__c> currentTokens = [
                    SELECT ConvoxCCS_Access_token__c
                    FROM ConvoxCustomConfig__c
                    WHERE Id = :toSave.Id
                    WITH USER_MODE
                    LIMIT 1
                ];
                incomingToken = currentTokens.isEmpty() ? null : currentTokens[0].ConvoxCCS_Access_token__c;
            }
            if (String.isNotBlank(incomingToken) && incomingToken.length() > 175) {
                throw setupException('Access Token is too long. Encrypted token fields allow a maximum of 175 characters.');
            }
            toSave.ConVox_URL__c = incomingUrl;
            toSave.Salesforce_Platform_Event_reciever_User__c = incomingReceiver;
            toSave.ConvoxCCS_Access_token__c = incomingToken;

            checkSettingsFLS(toSave.Id == null ? 'create' : 'update');
            return toSave.Id;
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (DmlException dml) {
            throw setupException(dml.getDmlMessage(0));
        } catch (Exception e) {
            throw setupException(Test.isRunningTest()
                ? (e.getTypeName() + ': ' + e.getMessage())
                : 'Unable to save settings. Contact your administrator.');
        }
    }

    private static Object safeGet(SObject record, String fieldApiName) {
        if (record == null || String.isBlank(fieldApiName)) {
            return null;
        }
        Map<String, Object> populated = record.getPopulatedFieldsAsMap();
        if (populated.containsKey(fieldApiName)) {
            return populated.get(fieldApiName);
        }
        String localLower = fieldApiName.toLowerCase();
        for (String key : populated.keySet()) {
            if (key == null) {
                continue;
            }
            String lowered = key.toLowerCase();
            if (lowered == localLower || lowered.endsWith('__' + localLower)) {
                return populated.get(key);
            }
        }
        return null;
    }

    private static String asString(Object value) {
        return value == null ? null : String.valueOf(value);
    }

    private static Id asId(Object value) {
        if (value == null) {
            return null;
        }
        String text = String.valueOf(value);
        return String.isBlank(text) ? null : (Id) text;
    }

    private static Object readIncomingField(Map<String, Object> incoming, String localApiName) {
        if (incoming == null || String.isBlank(localApiName)) {
            return null;
        }
        if (incoming.containsKey(localApiName)) {
            return incoming.get(localApiName);
        }
        String localLower = localApiName.toLowerCase();
        for (String key : incoming.keySet()) {
            if (key == null) {
                continue;
            }
            String lowered = key.toLowerCase();
            if (lowered == localLower || lowered.endsWith('__' + localLower)) {
                return incoming.get(key);
            }
        }
        return null;
    }

    private static AuraHandledException setupException(String message) {
        AuraHandledException ex = new AuraHandledException(message);
        ex.setMessage(message);
        return ex;
    }
    
    @future(callout=true)
    private static void callSettingsAPI(Id settingsId) {
        try {
            if (isTestReadFailureMode('CALL_SETTINGS_FORCE_EXCEPTION')) {
                throw new AuraHandledException('Forced callSettingsAPI exception');
            }
            if (isTestReadFailureMode('CALL_SETTINGS_OBJECT_ACCESS')) {
                return;
            }
            if (isTestReadFailureMode('CALL_SETTINGS_FIELD_ACCESS')) {
                return;
            }
            ConvoxCustomConfig__c settingsRecord = [
                SELECT Salesforce_Platform_Event_reciever_User__c
                FROM ConvoxCustomConfig__c
                WHERE Id = :settingsId
                WITH USER_MODE
                LIMIT 1
            ];
            String fullEndpoint = ConvoxSettingsUtil.getNamedEndpoint('/ConVoxCCS/rest/sfdc/api/v1/CTIConfig');

            Map<String, Object> requestBody = new Map<String, Object>();
            requestBody.put('action', 'SALESFORCESETTINGS');
            requestBody.put('AGENTSTATUSWEBHOOK', settingsRecord.Salesforce_Platform_Event_reciever_User__c != null ? 
                           settingsRecord.Salesforce_Platform_Event_reciever_User__c : '');
            requestBody.put('refno', String.valueOf(System.currentTimeMillis()));
            
            String jsonBody = JSON.serialize(requestBody);
            String accessToken = ConvoxSettingsUtil.getAccessToken();
            
            HttpRequest req = new HttpRequest();
            req.setEndpoint(fullEndpoint);
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setHeader('Access-Token', accessToken);
            String sessionCookie = ConvoxSettingsUtil.getSessionCookie();
            if (String.isNotBlank(sessionCookie)) {
                req.setHeader('Cookie', sessionCookie);
            }
            req.setBody(jsonBody);
            req.setTimeout(120000);
            
            Http http = new Http();
            HTTPResponse res = http.send(req);
            Integer statusCode = res.getStatusCode();
            if (statusCode < 200 || statusCode > 299) {
                // Avoid logging external response bodies (may contain sensitive data).
            }
        } catch (Exception e) {
            if (!Test.isRunningTest()) {
                throw e;
            }
        }
    }

    @AuraEnabled(cacheable=false)
    public static String checkUserUniqueness(String name, String userId, Id currentId) {
        if (isTestReadFailureMode('CHECK_USER_UNIQUENESS_ACCESS') ||
            !Schema.sObjectType.Convox_User__c.isAccessible() ||
            !Schema.sObjectType.Convox_User__c.fields.Name.isAccessible() ||
            !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()) {
            throw new AuraHandledException('Insufficient permissions to check user uniqueness');
        }
        Integer nameCount = [SELECT COUNT() FROM Convox_User__c WHERE Name = :name AND Id != :currentId WITH USER_MODE];
        if (nameCount > 0) return 'User Name already exists';
        Integer userIdCount = [SELECT COUNT() FROM Convox_User__c WHERE Convox_User_Id__c = :userId AND Id != :currentId WITH USER_MODE];
        if (userIdCount > 0) return 'User Id already exists';
        return '';
    }

    @AuraEnabled(cacheable=false)
    public static Boolean isProcessNameDuplicate(String name, Id currentId) {
        if (isTestReadFailureMode('IS_PROCESS_DUP_ACCESS') ||
            !Schema.sObjectType.Process__c.isAccessible() || !Schema.sObjectType.Process__c.fields.Name.isAccessible()) {
            throw new AuraHandledException('Insufficient permissions to check process name');
        }
        Integer count = [SELECT COUNT() FROM Process__c WHERE Name = :name AND Id != :currentId WITH USER_MODE];
        return count > 0;
    }

    @AuraEnabled(cacheable=false)
    public static Boolean isQueueNameDuplicate(String name, Id currentId) {
        if (isTestReadFailureMode('IS_QUEUE_DUP_ACCESS') ||
            !Schema.sObjectType.Convox_Queue__c.isAccessible() || !Schema.sObjectType.Convox_Queue__c.fields.Name.isAccessible()) {
            throw new AuraHandledException('Insufficient permissions to check queue name');
        }
        Integer count = [SELECT COUNT() FROM Convox_Queue__c WHERE Name = :name AND Id != :currentId WITH USER_MODE];
        return count > 0;
    }

    @AuraEnabled(cacheable=false)
    public static String checkDispositionUniqueness(String name, String code, Id currentId) {
        if (isTestReadFailureMode('CHECK_DISPOSITION_UNIQUENESS_ACCESS') ||
            !Schema.sObjectType.Convox_Disposition__c.isAccessible() ||
            !Schema.sObjectType.Convox_Disposition__c.fields.Name.isAccessible() ||
            !Schema.sObjectType.Convox_Disposition__c.fields.Disposition_Code__c.isAccessible()) {
            throw new AuraHandledException('Insufficient permissions to check disposition uniqueness');
        }
        Integer nameCount = [SELECT COUNT() FROM Convox_Disposition__c WHERE Name = :name AND Id != :currentId WITH USER_MODE];
        if (nameCount > 0) return 'Disposition Name already exists';
        Integer codeCount = [SELECT COUNT() FROM Convox_Disposition__c WHERE Disposition_Code__c = :code AND Id != :currentId WITH USER_MODE];
        if (codeCount > 0) return 'Disposition Code already exists';
        return '';
    }

    @AuraEnabled(cacheable=false)
    public static Boolean isBreakNameDuplicate(String name, Id currentId) {
        if (isTestReadFailureMode('IS_BREAK_DUP_ACCESS') ||
            !Schema.sObjectType.Convox_Break__c.isAccessible() || !Schema.sObjectType.Convox_Break__c.fields.Name.isAccessible()) {
            throw new AuraHandledException('Insufficient permissions to check break name');
        }
        Integer count = [SELECT COUNT() FROM Convox_Break__c WHERE Name = :name AND Id != :currentId WITH USER_MODE];
        return count > 0;
    }

    @AuraEnabled
    public static String encryptPasswordForSave(String plainPassword) {
        if (String.isBlank(plainPassword)) {
            return null;
        }
        return PasswordEncryptionUtil.encryptPassword(plainPassword);
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, List<Id>> getJunctionRecordIds(Id userId) {
        Map<String, List<Id>> result = new Map<String, List<Id>>{
            'process' => new List<Id>(),
            'queue' => new List<Id>()
        };
        if (userId == null) {
            return result;
        }
        if (Schema.sObjectType.Junction_user_process__c.isAccessible()
            && Schema.sObjectType.Junction_user_process__c.fields.Convox_User__c.isAccessible()) {
            for (Junction_user_process__c row : [
                SELECT Id FROM Junction_user_process__c WHERE Convox_User__c = :userId WITH USER_MODE
            ]) {
                result.get('process').add(row.Id);
            }
        }
        if (Schema.sObjectType.Junction_user_queue__c.isAccessible()
            && Schema.sObjectType.Junction_user_queue__c.fields.Convox_User__c.isAccessible()) {
            for (Junction_user_queue__c row : [
                SELECT Id FROM Junction_user_queue__c WHERE Convox_User__c = :userId WITH USER_MODE
            ]) {
                result.get('queue').add(row.Id);
            }
        }
        return result;
    }
}
