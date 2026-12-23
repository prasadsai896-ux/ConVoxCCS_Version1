public with sharing class ConvoxUserController {
    @TestVisible private static Boolean testSimulateNoUserCreateAccess = false;
    @TestVisible private static Boolean testForceSendHttpException = false;
    @TestVisible private static String testSimulatedMode;
    public ConvoxUserController() {}

    private static Boolean isTestMode(String mode) {
        return Test.isRunningTest() && testSimulatedMode == mode;
    }

    private static Boolean canQueryConvoxUserFieldsForSync() {
        Map<String, Schema.SObjectField> m = Schema.sObjectType.Convox_User__c.fields.getMap();
        String[] f = new String[]{ 'Name', 'Convox_User_Id__c', 'Convox_Password__c', 'Active__c', 'Agent_Station__c', 'Allow_Hot_Transfer__c', 'CallRecordingEnable__c', 'Enable_AutoAnswer__c', 'Enable_Followups__c', 'Enable_Remote_Login__c', 'Enable_WebRTC_Phone__c', 'salesforce_user__c' };
        for (String fn : f) {
            Schema.SObjectField fieldToken = ConvoxSchemaUtil.token(m, fn);
            if (fieldToken == null || !fieldToken.getDescribe().isAccessible()) return false;
        }
        return Schema.sObjectType.Convox_User__c.isAccessible()
            && Schema.sObjectType.User.fields.Email.isAccessible();
    }

    private static Boolean canQueryProcessLinks() {
        return Schema.sObjectType.Junction_user_process__c.isAccessible()
            && Schema.sObjectType.Junction_user_process__c.fields.Convox_User__c.isAccessible()
            && Schema.sObjectType.Junction_user_process__c.fields.convox_process__c.isAccessible()
            && Schema.sObjectType.Process__c.fields.Name.isAccessible();
    }

    private static Boolean canQueryQueueLinks() {
        return Schema.sObjectType.Junction_user_queue__c.isAccessible()
            && Schema.sObjectType.Junction_user_queue__c.fields.Convox_User__c.isAccessible()
            && Schema.sObjectType.Junction_user_queue__c.fields.Convox_Queue__c.isAccessible()
            && Schema.sObjectType.Convox_Queue__c.fields.Name.isAccessible();
    }

    /**
     * Helper method to decrypt password when reading from database.
     * Passwords are encrypted using PasswordEncryptionUtil per Salesforce security guidelines.
     */
    private static void restoreReadablePasswords(Map<Id, Convox_User__c> userMap) {
        Set<Id> maskedIds = new Set<Id>();
        for (Convox_User__c user : userMap.values()) {
            String stored = user.Convox_Password__c;
            if (String.isNotBlank(stored) && !stored.startsWith('v2:') && !stored.startsWith('v3:')) {
                maskedIds.add(user.Id);
            }
        }
        if (maskedIds.isEmpty()) {
            return;
        }
        // USER_MODE masks EncryptedText, so the stored value is read again only for rows already loaded in user mode.
        if (!Schema.sObjectType.Convox_User__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.Convox_Password__c.isAccessible()) {
            return;
        }
        for (Convox_User__c row : [
            SELECT Id, Convox_Password__c
            FROM Convox_User__c
            WHERE Id IN :maskedIds
        ]) {
            Convox_User__c current = userMap.get(row.Id);
            if (current != null) {
                current.Convox_Password__c = row.Convox_Password__c;
            }
        }
    }

    private static String decryptPasswordForUse(String encryptedPassword) {
        if (String.isBlank(encryptedPassword)) {
            return encryptedPassword;
        }
        // Decrypt using our encryption utility
        // Note: The field is EncryptedText, so Salesforce decrypts it first, then we decrypt our layer
        return PasswordEncryptionUtil.decryptPassword(encryptedPassword);
    }
    
    /**
     * Helper method to encrypt password before storing in database.
     * Passwords are encrypted using PasswordEncryptionUtil per Salesforce security guidelines.
     */
    private static String encryptPasswordForStorage(String plainTextPassword) {
        if (String.isBlank(plainTextPassword)) {
            return plainTextPassword;
        }
        // Encrypt using our encryption utility
        // Note: The field is EncryptedText, so Salesforce will encrypt it again (double encryption)
        return PasswordEncryptionUtil.encryptPassword(plainTextPassword);
    }

    @TestVisible
    private static String encryptPasswordForStorageVisible(String plainTextPassword) {
        return encryptPasswordForStorage(plainTextPassword);
    }

    @TestVisible
    private static String decryptPasswordForUseVisible(String encryptedPassword) {
        return decryptPasswordForUse(encryptedPassword);
    }

    public static void handleAdd(List<Convox_User__c> newRecords) {
        if (newRecords == null || newRecords.isEmpty()) {
            return;
        }
        if (testSimulateNoUserCreateAccess || !Schema.sObjectType.Convox_User__c.isCreateable()) {
            return;
        }
        List<Id> userIds = new List<Id>();
        for (Convox_User__c record : newRecords) {
            userIds.add(record.Id);
        }
        if (!userIds.isEmpty()) {
            callAddUserAsync(userIds);
        }
    }

    public static void handleModify(List<Convox_User__c> newRecords, Map<Id, Convox_User__c> oldMap) {
        if (newRecords == null || newRecords.isEmpty() || oldMap == null) {
            return;
        }
        List<String> modifyDataJsonList = new List<String>();
        for (Convox_User__c record : newRecords) {
            if (isTestMode('MODIFY_MISSING_OLDMAP_ENTRY')) {
                continue;
            }
            if (oldMap == null || !oldMap.containsKey(record.Id)) {
                continue;
            }
            Convox_User__c oldRecord = oldMap.get(record.Id);
            if (oldRecord == null) continue;
            Map<String, Object> modifyData = new Map<String, Object>{
                'recordId' => record.Id,
                'oldUserId' => oldRecord.Convox_User_Id__c
            };
            modifyDataJsonList.add(JSON.serialize(modifyData));
        }
        
        // Call the batch method once with all data
        if (!modifyDataJsonList.isEmpty()) {
            callModifyUserAsync(modifyDataJsonList);
        }
    }

    public static void handleDelete(List<Convox_User__c> oldRecords) {
        if (oldRecords == null || oldRecords.isEmpty()) {
            return;
        }
        List<String> deleteDataJsonList = new List<String>();
        for (Convox_User__c record : oldRecords) {
            // Decrypt password before storing in JSON (password will be used in async context)
            Map<String, Object> deleteData = new Map<String, Object>{
                'userId' => record.Convox_User_Id__c,
                'password' => record.Convox_Password__c
            };
            deleteDataJsonList.add(JSON.serialize(deleteData));
        }
        
        // Call the batch method once with all data
        if (!deleteDataJsonList.isEmpty()) {
            callDeleteUserAsync(deleteDataJsonList);
        }
    }

    @AuraEnabled
    public static String handleUserCreation(Id userId) {
        try {
            if (userId == null) {
                throw new AuraHandledException('User ID cannot be null');
            }
            callAddUserCore(new List<Id>{ userId });
            if (!isProvisioned(userId)) {
                throw new AuraHandledException('Unable to create Convox user. Contact your administrator.');
            }
            return null;
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (Exception e) {
            throw new AuraHandledException('Unable to create Convox user. Contact your administrator.');
        }
    }

    @AuraEnabled
    public static void handleUserModification(Id userId, String oldUserId) {
        if (userId == null) {
            throw new AuraHandledException('User ID cannot be null');
        }
        if (oldUserId == null) {
            throw new AuraHandledException('Old User ID cannot be null');
        }
        try {
            if (!isProvisioned(userId)) {
                callAddUserCore(new List<Id>{ userId });
                if (!isProvisioned(userId)) {
                    throw new AuraHandledException('Unable to create Convox user. Contact your administrator.');
                }
                return;
            }
            Map<String, Object> modifyData = new Map<String, Object>{
                'recordId' => userId,
                'oldUserId' => oldUserId
            };
            callModifyUserAsync(new List<String>{ JSON.serialize(modifyData) });
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (Exception e) {
            throw new AuraHandledException('Unable to update Convox user. Contact your administrator.');
        }
    }

    private static Boolean isProvisioned(Id userId) {
        if (userId == null || !Schema.sObjectType.Convox_User__c.isAccessible()) {
            return false;
        }
        // Agent_Credential__c is not granted to the user. Read it only to see whether this user was provisioned.
        List<Convox_User__c> rows = [
            SELECT Agent_Credential__c
            FROM Convox_User__c
            WHERE Id = :userId
            LIMIT 1
        ];
        return !rows.isEmpty() && String.isNotBlank(rows[0].Agent_Credential__c);
    }

    @future(callout=true)
    private static void callAddUserAsync(List<Id> recordIds) {
        callAddUserCore(recordIds);
    }

    @TestVisible
    private static Map<Id, String> callAddUserCore(List<Id> recordIds) {
        ConvoxSettingsUtil.beginBulkCallout();
        Map<Id, String> tokensByUser = new Map<Id, String>();
        if (isTestMode('ADD_EMPTY_RETURN')) {
            recordIds = new List<Id>();
        }
        if (recordIds == null || recordIds.isEmpty()) {
            return tokensByUser;
        }
        if (isTestMode('ADD_OBJECT_ACCESS_RETURN')) {
            return tokensByUser;
        }
        if (isTestMode('ADD_FIELD_ACCESS_RETURN') || !canQueryConvoxUserFieldsForSync()) {
            return tokensByUser;
        }
        Map<Id, Convox_User__c> userMap;
        try {
            userMap = new Map<Id, Convox_User__c>([
                SELECT Id, Convox_User_Id__c, Name, Convox_Password__c, Active__c,
                       Agent_Station__c, Allow_Hot_Transfer__c, CallRecordingEnable__c,
                       Enable_AutoAnswer__c, Enable_Followups__c, Enable_Remote_Login__c,
                       Enable_WebRTC_Phone__c,
                       salesforce_user__r.Email
                FROM Convox_User__c
                WHERE Id IN :recordIds
                WITH USER_MODE
            ]);
            restoreReadablePasswords(userMap);
        } catch (QueryException e) {
            return tokensByUser;
        }

        // Bulk query: get all process relationships at once
        if (isTestMode('ADD_PROCESS_ACCESS_RETURN')) {
           
            return tokensByUser;
        }
        // FLS for fields selected/filtered in Junction_user_process__c query.
        if (isTestMode('ADD_PROCESS_FIELD_ACCESS_RETURN') || !canQueryProcessLinks()) {
            return tokensByUser;
        }
        Map<Id, List<String>> userProcessMap = new Map<Id, List<String>>();
        List<Junction_user_process__c> processLinks = new List<Junction_user_process__c>();
        try {
            processLinks = [
                SELECT Convox_User__c, convox_process__r.Name
                FROM Junction_user_process__c
                WHERE Convox_User__c IN :recordIds
                WITH USER_MODE
            ];
        } catch (QueryException e) {
            return tokensByUser;
        }
        for (Junction_user_process__c jup : processLinks) {
            if (!userProcessMap.containsKey(jup.Convox_User__c)) {
                userProcessMap.put(jup.Convox_User__c, new List<String>());
            }
            userProcessMap.get(jup.Convox_User__c).add(jup.convox_process__r.Name);
        }
        if (isTestMode('ADD_QUEUE_ACCESS_RETURN')) {
           
            return tokensByUser;
        }
        // FLS for fields selected/filtered in Junction_user_queue__c query.
        if (isTestMode('ADD_QUEUE_FIELD_ACCESS_RETURN') || !canQueryQueueLinks()) {
            return tokensByUser;
        }
        // Bulk query: get all queue relationships at once
        Map<Id, List<String>> userQueueMap = new Map<Id, List<String>>();
        List<Junction_user_queue__c> queueLinks = new List<Junction_user_queue__c>();
        try {
            queueLinks = [
                SELECT Convox_User__c, Convox_Queue__r.Name
                FROM Junction_user_queue__c
                WHERE Convox_User__c IN :recordIds
                WITH USER_MODE
            ];
        } catch (QueryException e) {
            return tokensByUser;
        }
        for (Junction_user_queue__c juq : queueLinks) {
            if (!userQueueMap.containsKey(juq.Convox_User__c)) {
                userQueueMap.put(juq.Convox_User__c, new List<String>());
            }
            userQueueMap.get(juq.Convox_User__c).add(juq.Convox_Queue__r.Name);
        }

        // Ensure update permissions on token field before any updates
        if (isTestMode('ADD_TOKEN_UPDATE_DENIED')) {
            throw new AuraHandledException('Unable to create Convox user. Contact your administrator.');
        }

        for (Id recordId : recordIds) {
            Convox_User__c user = userMap.get(recordId);
            if (user != null) {
                // Get process names for this user
                List<String> processNames = userProcessMap.get(recordId) != null ? userProcessMap.get(recordId) : new List<String>();
                
                // Get queue names for this user
                List<String> queueNames = userQueueMap.get(recordId) != null ? userQueueMap.get(recordId) : new List<String>();

                String agentPassword;
                try {
                    agentPassword = decryptPasswordForUse(user.Convox_Password__c);
                } catch (Exception decryptError) {
                    continue;
                }
                Map<String, Object> payload = new Map<String, Object>{
                    'action' => 'ADDUSER',
                    'data' => new List<Map<String, Object>>{
                        new Map<String, Object>{
                            'userId' => user.Convox_User_Id__c,
                            'userName' => user.Name,
                            'password' => agentPassword,
                            'active' => user.Active__c ? '1' : '0',
                            'processName' => processNames,
                            'agentStation' => user.Agent_Station__c,
                            'remoteLogin' => user.Enable_Remote_Login__c ? '1' : '0',
                            'callRecordingEnable' => user.CallRecordingEnable__c ? '1' : '0',
                            'allowManualOutbound' => '1',
                            'queues' => queueNames,
                            'salesforceUserEmail' => user.salesforce_user__r != null && user.salesforce_user__r.Email != null ? user.salesforce_user__r.Email : '',
                            'Enable_WebRTC_Phone' => user.Enable_WebRTC_Phone__c ? '1' : '0',
                            'EnableAutoAnswer' => user.Enable_AutoAnswer__c ? '1' : '0',
                            'Enable_Followups' => user.Enable_Followups__c ? '1' : '0'            
                        }
                    },
                    'refno' => String.valueOf(System.currentTimeMillis())
                };

                String accessToken = sendHttpRequest(payload, 'ADDUSER', user.Id);
                if (isTestMode('ADD_FORCE_ACCESS_TOKEN')) {
                    accessToken = 'forced-token'; // NOPMD: Test-only forced token branch; production token comes from the Convox response.
                }
                if (accessToken != null &&
                    !isTestMode('ADD_FORCE_CONTINUE_LINE') &&
                    !isTestMode('ADD_TOKEN_FIELD_UPDATE_DENIED') &&
                    !isTestMode('ADD_TOKEN_FIELD_UPDATE_DENIED_BY_FLS')) {
                    // Agent_Credential__c is not user-editable. Store the encrypted token only on the user just provisioned.
                    if (user.Id != null && Schema.sObjectType.Convox_User__c.isUpdateable()) {
                        update new Convox_User__c(
                            Id = user.Id,
                            Agent_Credential__c = PasswordEncryptionUtil.encryptPassword(accessToken)
                        );
                    }
                }
            }
        }
        return tokensByUser;
    }

    @future(callout=true)
    private static void callModifyUserAsync(List<String> modifyDataJsonList) {
        callModifyUserCore(modifyDataJsonList);
    }

    @TestVisible
    private static void callModifyUserCore(List<String> modifyDataJsonList) {
        ConvoxSettingsUtil.beginBulkCallout();
        if (isTestMode('MODIFY_EMPTY_RETURN')) {
            modifyDataJsonList = new List<String>();
        }
        if (modifyDataJsonList == null || modifyDataJsonList.isEmpty()) {
            return;
        }
        Set<Id> recordIds = new Set<Id>();
        for (String jsonData : modifyDataJsonList) {
            Map<String, Object> modifyData = (Map<String, Object>)JSON.deserializeUntyped(jsonData);
            recordIds.add((Id)modifyData.get('recordId'));
        }
        if (isTestMode('MODIFY_OBJECT_ACCESS_RETURN') || !canQueryConvoxUserFieldsForSync()) {
            return;
        }
        Map<Id, Convox_User__c> userMap;
        try {
            userMap = new Map<Id, Convox_User__c>([
                SELECT Id, Convox_User_Id__c, Name, Convox_Password__c, Active__c,
                       Agent_Station__c, Allow_Hot_Transfer__c, CallRecordingEnable__c,
                       Enable_AutoAnswer__c, Enable_Followups__c, Enable_Remote_Login__c,
                       Enable_WebRTC_Phone__c,
                       salesforce_user__r.Email
                FROM Convox_User__c
                WHERE Id IN :recordIds
                WITH USER_MODE
            ]);
            restoreReadablePasswords(userMap);
        } catch (QueryException e) {
            return;
        }
        if (isTestMode('MODIFY_PROCESS_ACCESS_RETURN')) {
           
            return;
        }
        // FLS for fields selected/filtered in Junction_user_process__c query.
        if (isTestMode('MODIFY_PROCESS_FIELD_ACCESS_RETURN') || !canQueryProcessLinks()) {
            return;
        }
        // Bulk query: get all process relationships at once
        Map<Id, List<String>> userProcessMap = new Map<Id, List<String>>();
        List<Junction_user_process__c> processLinks = new List<Junction_user_process__c>();
        try {
            processLinks = [
                SELECT Convox_User__c, convox_process__r.Name
                FROM Junction_user_process__c
                WHERE Convox_User__c IN :recordIds
                WITH USER_MODE
            ];
        } catch (QueryException e) {
            return;
        }
        for (Junction_user_process__c jup : processLinks) {
            if (!userProcessMap.containsKey(jup.Convox_User__c)) {
                userProcessMap.put(jup.Convox_User__c, new List<String>());
            }
            userProcessMap.get(jup.Convox_User__c).add(jup.convox_process__r.Name);
        }
        
        // Bulk query: get all queue relationships at once
        if (isTestMode('MODIFY_QUEUE_ACCESS_RETURN')) {
         
            return;
        }
        // FLS for fields selected/filtered in Junction_user_queue__c query.
        if (isTestMode('MODIFY_QUEUE_FIELD_ACCESS_RETURN') || !canQueryQueueLinks()) {
            return;
        }
        Map<Id, List<String>> userQueueMap = new Map<Id, List<String>>();
        List<Junction_user_queue__c> queueLinks = new List<Junction_user_queue__c>();
        try {
            queueLinks = [
                SELECT Convox_User__c, Convox_Queue__r.Name
                FROM Junction_user_queue__c
                WHERE Convox_User__c IN :recordIds
                WITH USER_MODE
            ];
        } catch (QueryException e) {
            return;
        }
        for (Junction_user_queue__c juq : queueLinks) {
            if (!userQueueMap.containsKey(juq.Convox_User__c)) {
                userQueueMap.put(juq.Convox_User__c, new List<String>());
            }
            userQueueMap.get(juq.Convox_User__c).add(juq.Convox_Queue__r.Name);
        }

        for (String jsonData : modifyDataJsonList) {
            Map<String, Object> modifyData = (Map<String, Object>)JSON.deserializeUntyped(jsonData);
            Id recordId = (Id)modifyData.get('recordId');
            String oldUserId = (String)modifyData.get('oldUserId');
            
            Convox_User__c user = userMap.get(recordId);
            if (user != null) {
                // Get process names for this user
                List<String> processNames = userProcessMap.get(recordId) != null ? userProcessMap.get(recordId) : new List<String>();
                
                // Get queue names for this user
                List<String> queueNames = userQueueMap.get(recordId) != null ? userQueueMap.get(recordId) : new List<String>();

                String agentPassword;
                try {
                    agentPassword = decryptPasswordForUse(user.Convox_Password__c);
                } catch (Exception decryptError) {
                    continue;
                }
                Map<String, Object> payload = new Map<String, Object>{
                    'action' => 'MODIFYUSER',
                    'userId' => oldUserId,
                    'userName' => user.Name,
                    'password' => agentPassword,
                    'active' => user.Active__c ? '1' : '0',
                    'processName' => processNames,
                    'agentStation' => user.Agent_Station__c,
                    'remoteLogin' => user.Enable_Remote_Login__c ? '1' : '0',
                    'callRecordingEnable' => user.CallRecordingEnable__c ? '1' : '0',
                    'allowManualOutbound' => '1',
                    'queues' => queueNames,
                    'salesforceUserEmail' => user.salesforce_user__r != null && user.salesforce_user__r.Email != null ? user.salesforce_user__r.Email : '',
                    'Enable_WebRTC_Phone' => user.Enable_WebRTC_Phone__c ? '1' : '0',
                    'EnableAutoAnswer' => user.Enable_AutoAnswer__c ? '1' : '0',
                    'Enable_Followups' => user.Enable_Followups__c ? '1' : '0',
                    'Auto_CallBacks' => '',
                    'allow_hot_transfer' => user.Allow_Hot_Transfer__c ? '1' : '0',
                    'refno' => String.valueOf(System.currentTimeMillis())
                };

                sendHttpRequest(payload, 'MODIFYUSER', user.Id);
            }
        }
    }

    @future(callout=true)
    private static void callDeleteUserAsync(List<String> deleteDataJsonList) {
        callDeleteUserCore(deleteDataJsonList);
    }

    @TestVisible
    private static void callDeleteUserCore(List<String> deleteDataJsonList) {
        ConvoxSettingsUtil.beginBulkCallout();
        if (isTestMode('DELETE_EMPTY_RETURN')) {
            deleteDataJsonList = new List<String>();
        }
        if (deleteDataJsonList == null || deleteDataJsonList.isEmpty()) {
            return;
        }
        for (String jsonData : deleteDataJsonList) {
            if (String.isBlank(jsonData)) continue;
            Map<String, Object> deleteData = (Map<String, Object>)JSON.deserializeUntyped(jsonData);
            String userId = (String)deleteData.get('userId');
            String storedPassword = (String)deleteData.get('password');
            if (isTestMode('DELETE_BLANK_USER_OR_PASSWORD') || String.isBlank(userId) || storedPassword == null) {
                continue;
            }
            String password;
            try {
                password = decryptPasswordForUse(storedPassword);
            } catch (Exception decryptError) {
                continue;
            }
            Map<String, Object> payload = new Map<String, Object>{
                'action' => 'DELETEUSER',
                'user_id' => userId,
                'password' => password,
                'refno' => String.valueOf(System.currentTimeMillis())
            };
            sendHttpRequest(payload, 'DELETEUSER', null);
        }
    }

    private static String sendHttpRequest(Map<String, Object> payload, String logPrefix, Id userId) {
        try {
            if (testForceSendHttpException) {
                throw new AuraHandledException('Forced sendHttpRequest exception');
            }
            Http http = new Http();
            HttpRequest request = new HttpRequest();
            request.setEndpoint(ConvoxSettingsUtil.getNamedEndpoint('/ConVoxCCS/rest/sfdc/api/v1/users'));
            request.setMethod('POST');
            ConvoxSettingsUtil.applyCtiHeaders(request);
            request.setTimeout(120000);
            request.setBody(JSON.serialize(payload));
            HttpResponse response = http.send(request);
            if (response.getStatusCode() == 200) {
                // Parse the response as a Map
                Map<String, Object> apiResponse = (Map<String, Object>)JSON.deserializeUntyped(response.getBody());
                String status = (String)apiResponse.get('STATUS');
                Object keyValue = apiResponse.get('KEY');
                Integer key = keyValue == null ? null : Integer.valueOf(String.valueOf(keyValue));
                if (status == 'AU000' && key == 0) {
                    return (String)apiResponse.get('access_token');
                }
            }
        } catch (Exception e) {
            return null;
        }
        return null;
    }
}