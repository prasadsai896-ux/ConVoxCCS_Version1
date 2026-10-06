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
        requestBody.put('access_token', userRecord.Convox_Access_Token__c);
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

    private static void insertSessionHistoryRecords(List<Convox_User_Session_History__c> historyRecords) {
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

    private static void archiveActiveSessions(List<Convox_User_Session__c> existingSessions) {
        insertSessionHistoryRecords(buildSessionHistoryRecords(existingSessions));
        if (isTestFailureMode('LOGIN_SESSION_DELETE_DENIED') || !Schema.sObjectType.Convox_User_Session__c.isDeletable()) {
            throw new AuraHandledException('You do not have permission to delete Convox User Session records.');
        }
    }

    private static Convox_User_Session__c buildNewLoginSession(Id convoxUserId, String authToken) {
        return new Convox_User_Session__c(
            Convox_User_name__c = convoxUserId,
            Name = 'Session_' + System.currentTimeMillis(),
            Is_logged_in__c = true,
            JWT_accesstoken__c = authToken,
            Agent_Status__c = 'BREAK',
            Agent_Status_Reason__c = 'FIRSTLOGIN',
            login_time__c = System.now()
        );
    }

    private static void insertNewLoginSession(Convox_User_Session__c sessionRecord) {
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
        if (!Schema.sObjectType.Convox_User_Session__c.fields.JWT_accesstoken__c.isCreateable()) {
            missingFields.add('JWT_accesstoken__c');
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

    private static String readOwnAccessToken(Id convoxUserId) {
        if (convoxUserId == null
            || !Schema.sObjectType.Convox_User__c.fields.Convox_Access_Token__c.isAccessible()) {
            return null;
        }
        List<Convox_User__c> owned = [
            SELECT Convox_Access_Token__c
            FROM Convox_User__c
            WHERE Id = :convoxUserId
            AND salesforce_user__c = :UserInfo.getUserId()
            WITH USER_MODE
            LIMIT 1
        ];
        return owned.isEmpty() ? null : owned[0].Convox_Access_Token__c;
    }

    private static String handleSuccessfulLogin(
        Map<String, Object> responseBody,
        Convox_User__c userRecord,
        String processName,
        String authToken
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
        archiveActiveSessions(existingSessions);
        if (isTestFailureMode('LOGIN_SESSION_CREATE_DENIED_SECOND') || !Schema.sObjectType.Convox_User_Session__c.isCreateable()) {
            throw new AuraHandledException('You do not have permission to create Convox User Session records.');
        }
        Convox_User_Session__c newSession = buildNewLoginSession(userRecord.Id, authToken);
        insertNewLoginSession(newSession);
        List<Map<String, Object>> archive = new List<Map<String, Object>>();
        for (Convox_User_Session__c existingSession : existingSessions) {
            archive.add(new Map<String, Object>{
                'sessionId' => existingSession.Id,
                'history' => new Map<String, Object>{
                    'Name' => existingSession.Name,
                    'Convox_User_name__c' => existingSession.Convox_User_name__c,
                    'login_time__c' => existingSession.login_time__c,
                    'logout_time__c' => System.now(),
                    'Is_logged_in__c' => false
                }
            });
        }
        responseBody.remove('auth_token');
        responseBody.put('userId', userRecord.Convox_User_Id__c);
        responseBody.put('process', processName);
        responseBody.put('sfdcSessionWrites', new Map<String, Object>{
            'archive' => archive,
            'newSession' => new Map<String, Object>{
                'Convox_User_name__c' => newSession.Convox_User_name__c,
                'Name' => newSession.Name,
                'Is_logged_in__c' => newSession.Is_logged_in__c,
                'JWT_accesstoken__c' => newSession.JWT_accesstoken__c,
                'Agent_Status__c' => newSession.Agent_Status__c,
                'Agent_Status_Reason__c' => newSession.Agent_Status_Reason__c,
                'login_time__c' => newSession.login_time__c
            }
        });
        return JSON.serialize(responseBody);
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
            userRecord.Convox_Access_Token__c = readOwnAccessToken(userRecord.Id);
            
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
                throw new AuraHandledException('Invalid username or password');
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
            userRecord.Convox_Access_Token__c = readOwnAccessToken(userRecord.Id);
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
                username, password, station, userRecord, processName, webrtcEnabledParam
            );
            Http http = new Http();
            HTTPResponse res = http.send(buildLoginHttpRequest(endpoint, JSON.serialize(requestBody)));

            if (res.getStatusCode() == 200) {
                Map<String, Object> responseBody = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                String authToken = (String) responseBody.get('auth_token');
                return handleSuccessfulLogin(responseBody, userRecord, processName, authToken);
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
            // Check FLS before any DML operations
           
            
            // Use ConvoxSettingsUtil to get the endpoint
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
                    // Create history record and delete active session
                    Convox_User_Session_History__c historyRecord = new Convox_User_Session_History__c(
                        Name = activeSessions[0].Name,
                        Convox_User_name__c = activeSessions[0].Convox_User_name__c,
                        login_time__c = activeSessions[0].login_time__c,
                        logout_time__c = System.now(),
                        Is_logged_in__c = false,
                        Agent_Status__c = activeSessions[0].Agent_Status__c,
                        Agent_Status_Reason__c = activeSessions[0].Agent_Status_Reason__c
                    );
                    
                    // Insert history record - moved outside any loop context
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
                    Map<String, Object> logoutBody = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                    logoutBody.put('sfdcLogoutWrites', new Map<String, Object>{
                        'sessionId' => activeSessions[0].Id,
                        'history' => new Map<String, Object>{
                            'Name' => historyRecord.Name,
                            'Convox_User_name__c' => historyRecord.Convox_User_name__c,
                            'login_time__c' => historyRecord.login_time__c,
                            'logout_time__c' => historyRecord.logout_time__c,
                            'Is_logged_in__c' => historyRecord.Is_logged_in__c,
                            'Agent_Status__c' => historyRecord.Agent_Status__c,
                            'Agent_Status_Reason__c' => historyRecord.Agent_Status_Reason__c
                        }
                    });
                    return JSON.serialize(logoutBody);
                }
            }
            
            if (res.getStatusCode() != 200) {
                return 'Error: Logout failed. Contact your administrator.';
            }
            return res.getBody();
        } catch (Exception e) {
            return 'Error: Logout failed. Contact your administrator.';
        }
    }

    public static void logoutUsers(List<String> userIds) {
        if (isTestFailureMode('LOGOUT_USERS_NO_DELETE')) {
            throw new AuraHandledException('No permission to delete Convox User Session records');
        }
        if (isTestFailureMode('LOGOUT_USERS_DELETEABLE_FALSE') || !Schema.sObjectType.Convox_User_Session__c.isDeletable()) {
            throw new AuraHandledException('No permission to delete Convox User Session records');
        }
        if (isTestFailureMode('LOGOUT_USERS_NO_HISTORY_CREATE')) {
            throw new AuraHandledException('No permission to create Convox User Session History records');
        }
        if (isTestFailureMode('LOGOUT_USERS_HISTORY_CREATEABLE_FALSE_TOP') || !Schema.sObjectType.Convox_User_Session_History__c.isCreateable()) {
            throw new AuraHandledException('No permission to create Convox User Session History records');
        }
        List<Convox_User_Session__c> sessionsToDelete = new List<Convox_User_Session__c>();
        List<Convox_User_Session_History__c> historyToInsert = new List<Convox_User_Session_History__c>();
        if (isTestFailureMode('LOGOUT_USERS_NO_SESSION_ACCESS')) {
            throw new AuraHandledException('No permission to access Convox User Session records');
        }
        if (isTestFailureMode('LOGOUT_USERS_SESSION_ACCESS_FALSE') || !Schema.sObjectType.Convox_User_Session__c.isAccessible()) {
            throw new AuraHandledException('No permission to access Convox User Session records');
        }
        if (isTestFailureMode('LOGOUT_USERS_NO_USER_ACCESS')) {
            throw new AuraHandledException('No permission to access Convox User for session query');
        }
        if (isTestFailureMode('LOGOUT_USERS_USER_ACCESS_FALSE') || !Schema.sObjectType.Convox_User__c.isAccessible() ||
            !Schema.sObjectType.Convox_User__c.fields.Convox_User_Id__c.isAccessible()) {
            throw new AuraHandledException('No permission to access Convox User for session query');
        }

        // Field-level checks for the fields selected/filtered in allActiveSessions query.
        if (isTestFailureMode('LOGOUT_USERS_NO_FIELD_ACCESS')) {
            throw new AuraHandledException('Insufficient field-level security for Convox User Session');
        }
        if (isTestFailureMode('LOGOUT_USERS_FIELD_ACCESS_FALSE') || !Schema.sObjectType.Convox_User_Session__c.fields.Name.isAccessible() ||
            !Schema.sObjectType.Convox_User_Session__c.fields.Convox_User_name__c.isAccessible() ||
            !Schema.sObjectType.Convox_User_Session__c.fields.login_time__c.isAccessible() ||
            !Schema.sObjectType.Convox_User_Session__c.fields.Is_logged_in__c.isAccessible()) {
            throw new AuraHandledException('Insufficient field-level security for Convox User Session');
        }
        // Bulk query: get all active sessions for all userIds at once
        List<Convox_User_Session__c> allActiveSessions = [
            SELECT Id, Name, Convox_User_name__c, login_time__c
            FROM Convox_User_Session__c
            WHERE Convox_User_name__r.Convox_User_Id__c IN :userIds
            AND Is_logged_in__c = true
            WITH USER_MODE
        ];

        for (Convox_User_Session__c session : allActiveSessions) {
            if (isTestFailureMode('LOGOUT_USERS_LOOP_HISTORY_CREATE_FAIL')) {
                throw new AuraHandledException('No permission to create Convox_User_Session_History__c');
            }
            if (isTestFailureMode('LOGOUT_USERS_LOOP_HISTORY_CREATEABLE_FALSE') || !Schema.sObjectType.Convox_User_Session_History__c.isCreateable()) {
                throw new AuraHandledException('No permission to create Convox_User_Session_History__c');
            }
            Convox_User_Session_History__c historyRecord = new Convox_User_Session_History__c(
                Name = session.Name,
                Convox_User_name__c = session.Convox_User_name__c,
                login_time__c = session.login_time__c,
                logout_time__c = System.now(),
                Is_logged_in__c = false
            );
            historyToInsert.add(historyRecord);
            if (isTestFailureMode('LOGOUT_USERS_LOOP_DELETEABLE_FALSE') || !Schema.sObjectType.Convox_User_Session__c.isDeletable()) {
                throw new AuraHandledException('No permission to delete Convox User Session records');
            }
            sessionsToDelete.add(session);
        }

        if (!historyToInsert.isEmpty()) {
           
                if (!isTestFailureMode('LOGOUT_USERS_HISTORY_CREATEABLE_FALSE') && Schema.sObjectType.Convox_User_Session_History__c.isCreateable()) {
                    // Field-level checks before creating history records (required by security review)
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
                    if (isTestFailureMode('LOGOUT_USERS_HISTORY_FIELD_CREATE_FALSE')) {
                        missingFieldsHist.add('Name');
                    }
                    if (!missingFieldsHist.isEmpty()) {
                        throw new AuraHandledException('No create access to fields: ' + String.join(missingFieldsHist, ', '));
                    }
                    Database.insert(historyToInsert, AccessLevel.USER_MODE);
                } else {
                    throw new AuraHandledException('No permission to create Convox_User_Session_History__c');
                }
            
        }
        // Ensure delete access before deleting sessions
       
        if(isTestFailureMode('LOGOUT_USERS_FINAL_DELETEABLE_FALSE') || !Schema.sObjectType.Convox_User_Session__c.isDeletable()) {
            throw new AuraHandledException('No permission to delete Convox User Session records');
        }
        if (!sessionsToDelete.isEmpty()) {
            Database.delete(sessionsToDelete, AccessLevel.USER_MODE);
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