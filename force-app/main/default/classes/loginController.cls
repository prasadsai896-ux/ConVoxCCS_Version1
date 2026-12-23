public with sharing class loginController {
    @TestVisible private static String testSimulatedFailureMode;

    private static Boolean isTestFailureMode(String mode) {
        return Test.isRunningTest() && testSimulatedFailureMode == mode;
    }

    private static Boolean allFieldsAccessible(List<Schema.DescribeFieldResult> fields) {
        if (isTestFailureMode('ALL_FIELDS_ACCESS_FAIL')) {
            return false;
        }
        if (isTestFailureMode('ALL_FIELDS_NULL_ENTRY')) {
            fields = new List<Schema.DescribeFieldResult>{ null };
        }
        for (Schema.DescribeFieldResult f : fields) {
            if (f == null || !f.isAccessible()) {
                return false;
            }
        }
        return true;
    }

    private static void requireObjectAccessible(Schema.DescribeSObjectResult objDesc, String message) {
        if (isTestFailureMode('REQUIRE_OBJECT_ACCESS_FAIL') || objDesc == null || !objDesc.isAccessible()) {
            throw new AuraHandledException(message);
        }
    }

    private static Integer resolveWebrtcEnabledParam(String webrtcEnabled, Convox_User__c userRecord) {
        if (webrtcEnabled != null && webrtcEnabled.toLowerCase() == 'true') {
            return 1;
        }
        if (webrtcEnabled != null && webrtcEnabled.toLowerCase() == 'false') {
            return 0;
        }
        return userRecord.Enable_WebRTC_Phone__c == true ? 1 : 0;
    }

    private static Map<String, Object> buildLoginRequestBody(
        String username,
        String password,
        String station,
        Convox_User__c userRecord,
        String processName,
        String agentSecret,
        Integer webrtcEnabledParam
    ) {
        Map<String, Object> requestBody = new Map<String, Object>();
        requestBody.put('action', 'LOGINUSER');
        requestBody.put('user_type', 'Agent');
        requestBody.put('username', username);
        requestBody.put('userid', userRecord.Convox_User_Id__c);
        requestBody.put('process', processName);
        requestBody.put('station', station);
        requestBody.put('password', password);
        requestBody.put('access_token', agentSecret);
        requestBody.put('check_webrtc_phone', webrtcEnabledParam);
        requestBody.put('refno', String.valueOf(Crypto.getRandomLong()));
        return requestBody;
    }

    private static HttpRequest buildLoginHttpRequest(String endpoint, String jsonBody) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint(endpoint);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setHeader('Access-Token', ConvoxSettingsUtil.getAccessToken());
        String sessionCookie = ConvoxSettingsUtil.getSessionCookie();
        if (String.isNotBlank(sessionCookie)) {
            req.setHeader('Cookie', sessionCookie);
        }
        req.setTimeout(120000);
        req.setBody(jsonBody);
        return req;
    }

    private static void assertConvoxSessionReadableForLogin() {
        if (isTestFailureMode('LOGIN_SESSION_FIELD_ACCESS_DENIED') ||
            !Schema.sObjectType.Convox_User_Session__c.fields.Name.isAccessible() ||
            !Schema.sObjectType.Convox_User_Session__c.fields.Convox_User_name__c.isAccessible() ||
            !Schema.sObjectType.Convox_User_Session__c.fields.login_time__c.isAccessible() ||
            !Schema.sObjectType.Convox_User_Session__c.fields.Agent_Status__c.isAccessible() ||
            !Schema.sObjectType.Convox_User_Session__c.fields.Agent_Status_Reason__c.isAccessible() ||
            !Schema.sObjectType.Convox_User_Session__c.fields.Is_logged_in__c.isAccessible()) {
            throw new AuraHandledException('Insufficient field-level security for Convox User Session');
        }
    }

    private static void assertConvoxSessionCreatableForLogin() {
        if (isTestFailureMode('LOGIN_SESSION_ACCESS_CREATE_CONFLICT') ||
            (Schema.sObjectType.Convox_User_Session__c.isAccessible() && !Schema.sObjectType.Convox_User_Session__c.isCreateable())) {
            throw new AuraHandledException('You do not have permission to create Convox User Session records.');
        }
    }

    private static void assertMissingCreateableFields(List<String> missingFields) {
        if (!missingFields.isEmpty()) {
            throw new AuraHandledException('No create access to fields: ' + String.join(missingFields, ', '));
        }
    }

    private static List<Convox_User_Session_History__c> buildSessionHistoryRecords(
        List<Convox_User_Session__c> existingSessions
    ) {
        List<Convox_User_Session_History__c> historyRecords = new List<Convox_User_Session_History__c>();
        for (Convox_User_Session__c existingSession : existingSessions) {
            historyRecords.add(new Convox_User_Session_History__c(
                Name = existingSession.Name,
                Convox_User_name__c = existingSession.Convox_User_name__c,
                login_time__c = existingSession.login_time__c,
                logout_time__c = System.now(),
                Is_logged_in__c = false
            ));
        }
        return historyRecords;
    }

    private static void assertSessionHistoryCreatable(List<Convox_User_Session_History__c> historyRecords) {
        if (historyRecords.isEmpty()) {
            return;
        }
        if (isTestFailureMode('LOGIN_HISTORY_CREATE_DENIED') || !Schema.sObjectType.Convox_User_Session_History__c.isCreateable()) {
            throw new AuraHandledException('No permission to create Convox User Session History records');
        }
        List<String> missingFieldsHist = new List<String>();
        if (!Schema.sObjectType.Convox_User_Session_History__c.fields.Name.isCreateable()) {
            missingFieldsHist.add('Name');
        }
        if (!Schema.sObjectType.Convox_User_Session_History__c.fields.Convox_User_name__c.isCreateable()) {
            missingFieldsHist.add('Convox_User_name__c');
        }
        if (!Schema.sObjectType.Convox_User_Session_History__c.fields.login_time__c.isCreateable()) {
            missingFieldsHist.add('login_time__c');
        }
        if (!Schema.sObjectType.Convox_User_Session_History__c.fields.logout_time__c.isCreateable()) {
            missingFieldsHist.add('logout_time__c');
        }
        if (!Schema.sObjectType.Convox_User_Session_History__c.fields.Is_logged_in__c.isCreateable()) {
            missingFieldsHist.add('Is_logged_in__c');
        }
        if (isTestFailureMode('LOGIN_HISTORY_FIELD_CREATE_DENIED')) {
            missingFieldsHist.add('Name');
        }
        assertMissingCreateableFields(missingFieldsHist);
    }

    private static void assertActiveSessionsCanBeArchived(List<Convox_User_Session__c> existingSessions) {
        assertSessionHistoryCreatable(buildSessionHistoryRecords(existingSessions));
        if (isTestFailureMode('LOGIN_SESSION_DELETE_DENIED') || !Schema.sObjectType.Convox_User_Session__c.isDeletable()) {
            throw new AuraHandledException('You do not have permission to delete Convox User Session records.');
        }
    }

    private static Convox_User_Session__c buildNewLoginSession(Id convoxUserId, String authToken, String processName) {
        Convox_User_Session__c session = new Convox_User_Session__c(
            Convox_User_name__c = convoxUserId,
            Name = 'Session_' + System.currentTimeMillis(),
            Is_logged_in__c = true,
            Agent_Status__c = 'BREAK',
            Agent_Status_Reason__c = 'FIRSTLOGIN',
            login_time__c = System.now()
        );
        if (String.isNotBlank(processName)
            && Schema.sObjectType.Convox_User_Session__c.fields.Convox_Process_Name__c.isCreateable()) {
            session.Convox_Process_Name__c = processName;
        }
        return session;
    }

    private static void assertLoginSessionCreatable(Convox_User_Session__c sessionRecord) {
        if (isTestFailureMode('LOGIN_SESSION_CREATE_DENIED_INNER') || !Schema.sObjectType.Convox_User_Session__c.isCreateable()) {
            throw new AuraHandledException('No permission to create Convox_User_Session__c');
        }
        List<String> missingFields = new List<String>();
        if (!Schema.sObjectType.Convox_User_Session__c.fields.Convox_User_name__c.isCreateable()) {
            missingFields.add('Convox_User_name__c');
        }
        if (!Schema.sObjectType.Convox_User_Session__c.fields.Name.isCreateable()) {
            missingFields.add('Name');
        }
        if (!Schema.sObjectType.Convox_User_Session__c.fields.Is_logged_in__c.isCreateable()) {
            missingFields.add('Is_logged_in__c');
        }
        if (!Schema.sObjectType.Convox_User_Session__c.fields.Agent_Status__c.isCreateable()) {
            missingFields.add('Agent_Status__c');
        }
        if (!Schema.sObjectType.Convox_User_Session__c.fields.Agent_Status_Reason__c.isCreateable()) {
            missingFields.add('Agent_Status_Reason__c');
        }
        if (!Schema.sObjectType.Convox_User_Session__c.fields.login_time__c.isCreateable()) {
            missingFields.add('login_time__c');
        }
        if (isTestFailureMode('LOGIN_SESSION_FIELD_CREATE_DENIED')) {
            missingFields.add('Name');
        }
        assertMissingCreateableFields(missingFields);
        if (isTestFailureMode('LOGIN_SESSION_CREATEABLE_FALSE_BRANCH') || !Schema.sObjectType.Convox_User_Session__c.isCreateable()) {
            throw new AuraHandledException('No permission to create Convox_User_Session__c');
        }
        if (isTestFailureMode('LOGIN_FORCE_SESSION_INSERT_EXCEPTION')) {
            throw new AuraHandledException('Forced session insert exception');
        }
    }

    private static String clientSafeBody(String body) {
        Map<String, Object> safe = new Map<String, Object>();
        if (String.isNotBlank(body)) {
            try {
                Object parsed = JSON.deserializeUntyped(body);
                if (parsed instanceof Map<String, Object>) {
                    Map<String, Object> payload = (Map<String, Object>) parsed;
                    if (payload.containsKey('STATUS')) {
                        safe.put('STATUS', payload.get('STATUS'));
                    }
                    if (payload.containsKey('MESSAGE')) {
                        safe.put('MESSAGE', payload.get('MESSAGE'));
                    }
                    if (payload.containsKey('ERRORS')) {
                        safe.put('ERRORS', payload.get('ERRORS'));
                    }
                }
            } catch (Exception ignored) {
                safe.clear();
            }
        }
        if (safe.isEmpty()) {
            safe.put('STATUS', 'LI001');
            safe.put('MESSAGE', 'Request failed. Contact your administrator.');
        }
        return JSON.serialize(safe);
    }

    private static void storeCallCredential(Id sessionId, String cipher) {
        if (sessionId == null || String.isBlank(cipher)) {
            return;
        }
        List<Convox_User_Session__c> owned = [
            SELECT Id
            FROM Convox_User_Session__c
            WHERE Id = :sessionId
            AND Convox_User_name__r.salesforce_user__c = :UserInfo.getUserId()
            WITH USER_MODE
            LIMIT 1
        ];
        if (owned.isEmpty()) {
            return;
        }
        // Call_Credential__c is not user-editable. Write it only on the session just created for this user.
        update new Convox_User_Session__c(
            Id = sessionId,
            Call_Credential__c = cipher
        );
    }

    private static String readOwnAccessToken(Id convoxUserId) {
        if (convoxUserId == null
            || !Schema.sObjectType.Convox_User__c.isAccessible()
            || !Schema.sObjectType.Convox_User__c.fields.salesforce_user__c.isAccessible()) {
            return null;
        }
        // Agent_Credential__c is not granted to the agent. Read it only for the mapped user.
        List<Convox_User__c> owned = [
            SELECT Agent_Credential__c
            FROM Convox_User__c
            WHERE Id = :convoxUserId
            AND salesforce_user__c = :UserInfo.getUserId()
            LIMIT 1
        ];
        if (owned.isEmpty() || String.isBlank(owned[0].Agent_Credential__c)) {
            return null;
        }
        String stored = owned[0].Agent_Credential__c;
        if (stored.startsWith('v2:') || stored.startsWith('v3:')) {
            return PasswordEncryptionUtil.decryptPassword(stored);
        }
        return null;
    }

    private static String handleSuccessfulLogin(
        Convox_User__c userRecord,
        String processName,
        String authToken,
        String station
    ) {
        assertConvoxSessionCreatableForLogin();
        assertConvoxSessionReadableForLogin();
        List<Convox_User_Session__c> existingSessions = [
            SELECT Id, Name, Convox_User_name__c, login_time__c, Agent_Status__c, Agent_Status_Reason__c
            FROM Convox_User_Session__c
            WHERE Convox_User_name__c = :userRecord.Id
            AND Is_logged_in__c = true
            WITH USER_MODE
        ];
        assertActiveSessionsCanBeArchived(existingSessions);
        if (isTestFailureMode('LOGIN_SESSION_CREATE_DENIED_SECOND') || !Schema.sObjectType.Convox_User_Session__c.isCreateable()) {
            throw new AuraHandledException('You do not have permission to create Convox User Session records.');
        }
        Convox_User_Session__c newSession = buildNewLoginSession(userRecord.Id, authToken, processName);
        assertLoginSessionCreatable(newSession);
        List<Convox_User_Session_History__c> historyRecords = buildSessionHistoryRecords(existingSessions);
        if (!historyRecords.isEmpty()) {
            Database.insert(historyRecords, AccessLevel.USER_MODE);
            Database.delete(existingSessions, AccessLevel.USER_MODE);
        }
        Database.insert(newSession, AccessLevel.USER_MODE);
        storeCallCredential(newSession.Id, PasswordEncryptionUtil.encryptPassword(authToken));
        return JSON.serialize(new Map<String, Object>{
            'STATUS' => 'LI000',
            'userId' => userRecord.Convox_User_Id__c,
            'process' => processName,
            'station' => station
        });
    }

    @AuraEnabled(cacheable=true)
    public static Convox_User__c getUserDetails() {
        try {
            requireObjectAccessible(Schema.sObjectType.User, 'Insufficient permissions to access User records');
            User currentUser = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId() WITH USER_MODE LIMIT 1];
            requireObjectAccessible(Schema.sObjectType.Convox_User__c, 'Insufficient permissions to access Convox User records');
            if (!allFieldsAccessible(new List<Schema.DescribeFieldResult>{
                Schema.sObjectType.Convox_User__c.fields.Name,
                Schema.sObjectType.Convox_User__c.fields.Agent_Station__c,
                Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c,
                Schema.sObjectType.Convox_User__c.fields.single_sign_on__c,
                Schema.sObjectType.Convox_User__c.fields.Enable_WebRTC_Phone__c,
                Schema.sObjectType.Convox_User__c.fields.salesforce_user__c
            })) {
                throw new AuraHandledException('Insufficient field-level security for Convox User');
            }
            Convox_User__c userRecord = [
               SELECT Name, Agent_Station__c, Convox_User_Id__c, single_sign_on__c, Enable_WebRTC_Phone__c
               FROM Convox_User__c
               WHERE salesforce_user__c = :currentUser.Id
               WITH USER_MODE
               LIMIT 1
            ];

            return userRecord;
        } catch (Exception e) {
          
            return null;
        }
    }

    @AuraEnabled
    public static String autoLoginUser() {
        try {
            requireObjectAccessible(Schema.sObjectType.User, 'Insufficient permissions to access User records');
            User currentUser = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId() WITH USER_MODE LIMIT 1];
            
            requireObjectAccessible(Schema.sObjectType.Convox_User__c, 'Insufficient permissions to access Convox User records');

            // Field-level checks for the fields selected in the Convox_User__c query.
            if (!allFieldsAccessible(new List<Schema.DescribeFieldResult>{
                Schema.sObjectType.Convox_User__c.fields.Name,
                Schema.sObjectType.Convox_User__c.fields.Agent_Station__c,
                Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c,
                Schema.sObjectType.Convox_User__c.fields.single_sign_on__c,
                Schema.sObjectType.Convox_User__c.fields.Enable_WebRTC_Phone__c,
                Schema.sObjectType.Convox_User__c.fields.salesforce_user__c,
                Schema.sObjectType.User.fields.Email
            })) {
                throw new AuraHandledException('Insufficient field-level security for Convox User');
            }
            
            List<Convox_User__c> visibleUsers = [
               SELECT Id
               FROM Convox_User__c
               WHERE salesforce_user__c = :currentUser.Id
               WITH USER_MODE
               LIMIT 1
            ];
            if (visibleUsers.isEmpty()) {
                throw new AuraHandledException('Convox User record not found');
            }
            if (!Schema.sObjectType.Convox_User__c.isAccessible()
                || !Schema.sObjectType.Convox_User__c.fields.Convox_Password__c.isAccessible()) {
                throw new AuraHandledException('Insufficient field-level security for Convox User');
            }
            Convox_User__c userRecord = [
               SELECT Id, Name, Agent_Station__c, Convox_User_Id__c,
                      Convox_Password__c, single_sign_on__c,
                      Enable_WebRTC_Phone__c,
                      salesforce_user__r.Email
               FROM Convox_User__c
               WHERE Id = :visibleUsers[0].Id
               WITH USER_MODE
               LIMIT 1
            ];
            if (isTestFailureMode('AUTO_LOGIN_USER_NOT_FOUND') || userRecord == null) {
                throw new AuraHandledException('Convox User record not found');
            }
            
            // Check if single sign-on is enabled
            if (!userRecord.single_sign_on__c) {
                throw new AuraHandledException('Single sign-on is not enabled for this user');
            }
            
            // Use the stored password server-side to perform login
            // Use Name field as username (matching loginUser method behavior)
            String username = userRecord.Name;
            // Decrypt password using encryption utility per Salesforce security guidelines
            String password = PasswordEncryptionUtil.decryptPassword(userRecord.Convox_Password__c);
            String webrtcEnabled = userRecord.Enable_WebRTC_Phone__c == true ? 'true' : 'false';
            String station = userRecord.Agent_Station__c != null ? userRecord.Agent_Station__c : '';
            
            // Call loginUser with server-side password (password never exposed to client)
            return loginUser(username, password, webrtcEnabled, station);
            
        } catch (Exception e) {
            return 'Error: Auto login failed. Contact your administrator.';
        }
    }

    @AuraEnabled
    public static String loginUser(String username, String password ,String webrtcEnabled,String station) {
        try {
            requireObjectAccessible(Schema.sObjectType.User, 'Insufficient permissions to access User records');
            User currentUser = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId() WITH USER_MODE LIMIT 1];
            requireObjectAccessible(Schema.sObjectType.Convox_User__c, 'Insufficient permissions to access Convox User records');
            if (!allFieldsAccessible(new List<Schema.DescribeFieldResult>{
                Schema.sObjectType.Convox_User__c.fields.Name,
                Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c,
                Schema.sObjectType.Convox_User__c.fields.Agent_Station__c,
                Schema.sObjectType.Convox_User__c.fields.single_sign_on__c,
                Schema.sObjectType.Convox_User__c.fields.Enable_WebRTC_Phone__c,
                Schema.sObjectType.Convox_User__c.fields.salesforce_user__c
            })) {
                throw new AuraHandledException('Insufficient field-level security for Convox User');
            }
            List<Convox_User__c> visibleUsers = [
               SELECT Id
               FROM Convox_User__c
               WHERE Name = :username
               AND salesforce_user__c = :currentUser.Id
               WITH USER_MODE
               LIMIT 1
            ];
            if (visibleUsers.isEmpty()) {
                throw new AuraHandledException('Sign-in failed.');
            }
            if (!Schema.sObjectType.Convox_User__c.isAccessible()
                || !Schema.sObjectType.Convox_User__c.fields.Convox_Password__c.isAccessible()) {
                throw new AuraHandledException('Insufficient field-level security for Convox User');
            }
            List<Convox_User__c> userList = [
               SELECT Id, Name, Convox_User_Id__c, Agent_Station__c, Convox_Password__c, single_sign_on__c, Enable_WebRTC_Phone__c, salesforce_user__r.Email
               FROM Convox_User__c
               WHERE Id = :visibleUsers[0].Id
               WITH USER_MODE
               LIMIT 1
            ];
            Convox_User__c userRecord = userList[0];
            String agentSecret = readOwnAccessToken(userRecord.Id);
            if (isTestFailureMode('LOGIN_JUNCTION_FIELD_FAIL') ||
                !Schema.sObjectType.junction_user_process__c.isAccessible() ||
                !allFieldsAccessible(new List<Schema.DescribeFieldResult>{
                    Schema.sObjectType.junction_user_process__c.fields.Name,
                    Schema.sObjectType.junction_user_process__c.fields.Convox_User__c,
                    Schema.sObjectType.Process__c.fields.Name
                }) ||
                !Schema.sObjectType.Process__c.isAccessible()) {
                throw new AuraHandledException('Insufficient field-level security for junction_user_process__c query');
            }

            junction_user_process__c processRecord = [
                SELECT Id, Name, convox_process__r.Name
                FROM junction_user_process__c
                WHERE Convox_User__c = :userRecord.Id
                WITH USER_MODE
                LIMIT 1
            ];
            String processName = processRecord.convox_process__r.Name;
            String endpoint = ConvoxSettingsUtil.getNamedEndpoint('/ConVoxCCS/rest/sfdc/api/v1/users');

            if (isTestFailureMode('LOGIN_SESSION_CREATE_DENIED') || !Schema.sObjectType.Convox_User_Session__c.isCreateable()) {
                throw new AuraHandledException('No permission to create Convox User Session records');
            }

            Integer webrtcEnabledParam = resolveWebrtcEnabledParam(webrtcEnabled, userRecord);
            Map<String, Object> requestBody = buildLoginRequestBody(
                username, password, station, userRecord, processName, agentSecret, webrtcEnabledParam
            );
            Http http = new Http();
            HTTPResponse res = http.send(buildLoginHttpRequest(endpoint, JSON.serialize(requestBody)));

            if (res.getStatusCode() == 200) {
                Map<String, Object> responseBody = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                String status = (String) responseBody.get('STATUS');
                String authToken = (String) responseBody.get('auth_token');
                if (status == 'LI000' || String.isNotBlank(authToken)) {
                    return handleSuccessfulLogin(userRecord, processName, authToken, station);
                }
                return clientSafeBody(res.getBody());
            }

            return 'Error: Login failed. Contact your administrator.';
        } catch (Exception e) {
            return 'Error: Login failed. Contact your administrator.';
        }
    }

    @AuraEnabled
    public static String logoutUser(String userId) {
        try {
            if (!ConvoxSchemaUtil.isOwnAgent(userId)) {
                return 'Error: Logout failed. Contact your administrator.';
            }
            // HTTP logout. Session archive stays in Apex and is not returned to the page.
            String endpoint = ConvoxSettingsUtil.getNamedEndpoint('/ConVoxCCS/rest/sfdc/api/v1/users');
            
            Map<String, Object> requestBody = new Map<String, Object>{
                'action' => 'LOGOUTUSER',
                'userid' => userId,
                'refno' => String.valueOf(System.currentTimeMillis())
            };

            String jsonBody = JSON.serialize(requestBody);

            HttpRequest req = new HttpRequest();
            req.setEndpoint(endpoint);
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setHeader('Access-Token', ConvoxSettingsUtil.getAccessToken());
            String sessionCookie = ConvoxSettingsUtil.getSessionCookie();
            if (String.isNotBlank(sessionCookie)) {
                req.setHeader('Cookie', sessionCookie);
            }
            req.setTimeout(120000);
            req.setBody(jsonBody);

            Http http = new Http();
            HTTPResponse res = http.send(req);

           
            
            if(res.getStatusCode() == 200){
                if (isTestFailureMode('LOGOUT_USER_NO_SESSION_ACCESS') || !Schema.sObjectType.Convox_User_Session__c.isAccessible()) {
                    throw new AuraHandledException('No permission to access Convox User Session records');
                }
                if (isTestFailureMode('LOGOUT_USER_NO_USER_ACCESS') || !Schema.sObjectType.Convox_User__c.isAccessible() ||
                    !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()) {
                    throw new AuraHandledException('No permission to access Convox User for session query');
                }

                // Field-level checks for the fields selected in activeSessions query.
                if (isTestFailureMode('LOGOUT_USER_NO_FIELD_ACCESS') || !Schema.sObjectType.Convox_User_Session__c.fields.Name.isAccessible() ||
                    !Schema.sObjectType.Convox_User_Session__c.fields.Convox_User_name__c.isAccessible() ||
                    !Schema.sObjectType.Convox_User_Session__c.fields.login_time__c.isAccessible() ||
                    !Schema.sObjectType.Convox_User_Session__c.fields.Agent_Status__c.isAccessible() ||
                    !Schema.sObjectType.Convox_User_Session__c.fields.Agent_Status_Reason__c.isAccessible() ||
                    !Schema.sObjectType.Convox_User_Session__c.fields.Is_logged_in__c.isAccessible()) {
                    throw new AuraHandledException('Insufficient field-level security for Convox User Session');
                }
                // Query the active session record
                List<Convox_User_Session__c> activeSessions = [
                    SELECT Id, Name, Convox_User_name__c, login_time__c, Agent_Status__c, Agent_Status_Reason__c
                    FROM Convox_User_Session__c 
                    WHERE Convox_User_name__r.Convox_User_Id__c = :userId 
                    AND Is_logged_in__c = true
                    WITH USER_MODE
                    LIMIT 1
                ];
                
                if(!activeSessions.isEmpty()) {
                    Convox_User_Session_History__c historyRecord = new Convox_User_Session_History__c(
                        Name = activeSessions[0].Name,
                        Convox_User_name__c = activeSessions[0].Convox_User_name__c,
                        login_time__c = activeSessions[0].login_time__c,
                        logout_time__c = System.now(),
                        Is_logged_in__c = false,
                        Agent_Status__c = activeSessions[0].Agent_Status__c,
                        Agent_Status_Reason__c = activeSessions[0].Agent_Status_Reason__c
                    );
                    
                    if (isTestFailureMode('LOGOUT_USER_HISTORY_CREATE_DENIED') || !Schema.sObjectType.Convox_User_Session_History__c.isCreateable()) {
                        throw new AuraHandledException('No permission to create Convox_User_Session_History__c');
                    }
                    List<String> missingFieldsHist = new List<String>();
                    if (!Schema.sObjectType.Convox_User_Session_History__c.fields.Name.isCreateable()) {
                        missingFieldsHist.add('Name');
                    }
                    if (!Schema.sObjectType.Convox_User_Session_History__c.fields.Convox_User_name__c.isCreateable()) {
                        missingFieldsHist.add('Convox_User_name__c');
                    }
                    if (!Schema.sObjectType.Convox_User_Session_History__c.fields.login_time__c.isCreateable()) {
                        missingFieldsHist.add('login_time__c');
                    }
                    if (!Schema.sObjectType.Convox_User_Session_History__c.fields.logout_time__c.isCreateable()) {
                        missingFieldsHist.add('logout_time__c');
                    }
                    if (!Schema.sObjectType.Convox_User_Session_History__c.fields.Is_logged_in__c.isCreateable()) {
                        missingFieldsHist.add('Is_logged_in__c');
                    }
                    if (!Schema.sObjectType.Convox_User_Session_History__c.fields.Agent_Status__c.isCreateable()) {
                        missingFieldsHist.add('Agent_Status__c');
                    }
                    if (!Schema.sObjectType.Convox_User_Session_History__c.fields.Agent_Status_Reason__c.isCreateable()) {
                        missingFieldsHist.add('Agent_Status_Reason__c');
                    }
                    if (isTestFailureMode('LOGOUT_USER_HISTORY_FIELD_DENIED')) {
                        missingFieldsHist.add('Name');
                    }
                    if (!missingFieldsHist.isEmpty()) {
                        throw new AuraHandledException('No create access to fields: ' + String.join(missingFieldsHist, ', '));
                    }
                    if (isTestFailureMode('LOGOUT_USER_HISTORY_CREATEABLE_FALSE_BRANCH') || !Schema.sObjectType.Convox_User_Session_History__c.isCreateable()) {
                        throw new AuraHandledException('No permission to create Convox_User_Session_History__c');
                    }
                    if (isTestFailureMode('LOGOUT_USER_SESSION_DELETE_DENIED') || !Schema.sObjectType.Convox_User_Session__c.isDeletable()) {
                        throw new AuraHandledException('No permission to delete Convox User Session records');
                    }
                    Database.insert(historyRecord, AccessLevel.USER_MODE);
                    Database.delete(activeSessions[0], AccessLevel.USER_MODE);
                    return clientSafeBody(res.getBody());
                }
            }
            
            if (res.getStatusCode() != 200) {
                return 'Error: Logout failed. Contact your administrator.';
            }
            return clientSafeBody(res.getBody());
        } catch (Exception e) {
            return 'Error: Logout failed. Contact your administrator.';
        }
    }


    @AuraEnabled(cacheable=true)
    public static Map<String, Object> checkActiveSession(String userId) {
        try {
            if (isTestFailureMode('CHECK_ACTIVE_FORCE_EXCEPTION')) {
                throw new AuraHandledException('Forced checkActiveSession exception');
            }
            if (!ConvoxSchemaUtil.isOwnAgent(userId)) {
                Map<String, Object> denied = new Map<String, Object>();
                denied.put('hasActiveSession', false);
                return denied;
            }
            if (isTestFailureMode('CHECK_ACTIVE_NO_SESSION_ACCESS') || !Schema.sObjectType.Convox_User_Session__c.isAccessible()) {
                Map<String, Object> err = new Map<String, Object>();
                err.put('hasActiveSession', false);
                err.put('error', 'No permission to access Convox User Session records');
                return err;
            }
            if (isTestFailureMode('CHECK_ACTIVE_NO_USER_ACCESS') || !Schema.sObjectType.Convox_User__c.isAccessible() ||
                !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()) {
                Map<String, Object> err = new Map<String, Object>();
                err.put('hasActiveSession', false);
                err.put('error', 'No permission to access Convox User for session query');
                return err;
            }

            // Field-level checks for the fields selected in activeSessions query.
            if (isTestFailureMode('CHECK_ACTIVE_NO_FIELD_ACCESS') || !Schema.sObjectType.Convox_User_Session__c.fields.Name.isAccessible() ||
                !Schema.sObjectType.Convox_User_Session__c.fields.Convox_User_name__c.isAccessible() ||
                !Schema.sObjectType.Convox_User_Session__c.fields.login_time__c.isAccessible() ||
                !Schema.sObjectType.Convox_User_Session__c.fields.Agent_Status__c.isAccessible() ||
                !Schema.sObjectType.Convox_User_Session__c.fields.Is_logged_in__c.isAccessible()) {
                Map<String, Object> err = new Map<String, Object>();
                err.put('hasActiveSession', false);
                err.put('error', 'Insufficient field-level security for Convox User Session');
                return err;
            }
            List<Convox_User_Session__c> activeSessions = [
                SELECT Id, Name, Convox_User_name__c, login_time__c, Agent_Status__c
                FROM Convox_User_Session__c 
                WHERE Convox_User_name__r.Convox_User_Id__c = :userId 
                AND Is_logged_in__c = true
                WITH USER_MODE
                LIMIT 1
            ];
            
            Map<String, Object> response = new Map<String, Object>();
            
            if(!activeSessions.isEmpty()) {
                response.put('hasActiveSession', true);
                response.put('sessionDetails', activeSessions[0]);
            } else {
                response.put('hasActiveSession', false);
                response.put('sessionDetails', null);
            }
            
            return response;
        } catch (Exception e) {
            Map<String, Object> errorResponse = new Map<String, Object>();
            errorResponse.put('hasActiveSession', false);
            errorResponse.put('error', 'Unable to check active session. Contact your administrator.');
            return errorResponse;
        }
    }
}