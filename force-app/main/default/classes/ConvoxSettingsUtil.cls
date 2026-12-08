/**
 * Convox integration settings (URL, access token, session cookie).
 * Callout host comes from subscriber ConVox_URL__c. This package does not ship a Named Credential.
 */
public with sharing class ConvoxSettingsUtil {
    private static String baseUrl;
    private static String accessToken;
    private static ConvoxCustomConfig__c cachedConfig;
    private static Boolean configLoaded = false;
    private static Boolean bulkCallout = false;

    public static void beginBulkCallout() {
        bulkCallout = true;
    }
    @TestVisible private static Boolean testSimulateNoConfigAccess = false;
    @TestVisible private static Boolean testSimulateNoUrlFieldAccess = false;
    @TestVisible private static Boolean testSimulateNoTokenFieldAccess = false;
    @TestVisible private static Boolean testSimulateNoCookieFieldAccess = false;
    @TestVisible private static Boolean testForceBaseUrlException = false;
    @TestVisible private static Boolean testForceAccessTokenException = false;
    @TestVisible private static Boolean testForceSessionCookieException = false;
    @TestVisible private static String testAccessToken;

    public static String getBaseUrl() {
        if (baseUrl == null) {
            try {
                if (testForceBaseUrlException) {
                    throw new AuraHandledException('Forced base URL exception');
                }
                if (Test.isRunningTest() && testSimulateNoConfigAccess) {
                    throw new AuraHandledException('No permission to access ConvoxCustomConfig__c records');
                }
                if (Test.isRunningTest() && testSimulateNoUrlFieldAccess) {
                    throw new AuraHandledException('No permission to access ConVox_URL__c field');
                }
                baseUrl = requireHttpsBase(latestConfig());
            } catch (ConvoxSettingsException e) {
                throw e;
            } catch (Exception e) {
                if (!(Test.isRunningTest() && (testForceBaseUrlException || testSimulateNoConfigAccess || testSimulateNoUrlFieldAccess))) {
                    throw new ConvoxSettingsException('Convox URL is not configured. Please set up the URL in Convox Settings.');
                }
            }
            if (baseUrl == null) {
                throw new ConvoxSettingsException('Convox URL is not configured. Please set up the URL in Convox Settings.');
            }
        }
        return baseUrl;
    }

    public static String getEndpoint(String path) {
        String base = getBaseUrl();
        String normalizedPath = path.startsWith('/') ? path : '/' + path;
        return base + normalizedPath;
    }

    /**
     * Builds the callout URL from the ConVox URL on Convox Custom Config.
     * Each customer edits that setting. No Named Credential is required.
     */
    public static String getNamedEndpoint(String path) {
        return getEndpoint(path);
    }

    public static String getAccessToken() {
        if (Test.isRunningTest() && String.isNotBlank(testAccessToken)) {
            return testAccessToken;
        }
        if (accessToken == null) {
            try {
                if (testForceAccessTokenException) {
                    throw new AuraHandledException('Forced settings exception');
                }
                if (Test.isRunningTest() && testSimulateNoConfigAccess) {
                    throw new AuraHandledException('No permission to access ConvoxCustomConfig__c records');
                }
                if (Test.isRunningTest() && testSimulateNoTokenFieldAccess) {
                    throw new AuraHandledException('No permission to read the integration setting');
                }
                Convox_Encryption_Key__c setting = Convox_Encryption_Key__c.getOrgDefaults();
                if (setting != null && String.isNotBlank(setting.Access_Token__c)) {
                    accessToken = revealStoredSecret(setting.Access_Token__c);
                }
            } catch (ConvoxSettingsException e) {
                throw e;
            } catch (Exception e) {
                if (!(Test.isRunningTest() && (testForceAccessTokenException || testSimulateNoConfigAccess || testSimulateNoTokenFieldAccess))) {
                    throw new ConvoxSettingsException('Integration settings are incomplete. Open Convox Settings and save them again.');
                }
            }
            if (accessToken == null) {
                throw new ConvoxSettingsException('Integration settings are incomplete. Open Convox Settings and save them again.');
            }
        }
        return accessToken;
    }

    /**
     * Returns optional session cookie for Convox API callouts.
     * Configure on Convox Custom Config (Session Cookie) instead of hardcoding in Apex.
     */
    public static String getSessionCookie() {
        try {
            if (testForceSessionCookieException) {
                throw new AuraHandledException('Forced settings exception');
            }
            if (Test.isRunningTest() && (testSimulateNoConfigAccess || testSimulateNoCookieFieldAccess)) {
                return '';
            }
            Convox_Encryption_Key__c setting = Convox_Encryption_Key__c.getOrgDefaults();
            if (setting != null && String.isNotBlank(setting.Session_Cookie__c)) {
                return revealStoredSecret(setting.Session_Cookie__c);
            }
        } catch (Exception e) {
            return '';
        }
        return '';
    }

    public static void applyCtiHeaders(HttpRequest request) {
        request.setHeader('Content-Type', 'application/json');
        request.setHeader('Access-Token', getAccessToken());
        String sessionCookie = getSessionCookie();
        if (String.isNotBlank(sessionCookie)) {
            request.setHeader('Cookie', sessionCookie);
        }
    }

    private static String requireHttpsBase(ConvoxCustomConfig__c cfg) {
        if (cfg == null || String.isBlank(cfg.ConVox_URL__c)) {
            return null;
        }
        String trimmed = cfg.ConVox_URL__c.trim();
        if (trimmed.endsWith('/')) {
            trimmed = trimmed.substring(0, trimmed.length() - 1);
        }
        String lower = trimmed.toLowerCase();
        if (!lower.startsWith('https://') || trimmed.contains('@') || lower.contains('localhost') || trimmed.contains('127.0.0.1')) {
            throw new ConvoxSettingsException('Convox URL must be an https URL without embedded credentials.');
        }
        return trimmed;
    }

    /**
     * Copies the callout host, token, and cookie into the protected hierarchy setting
     * so agents can place calls without read access to ConvoxCustomConfig__c.
     */
    @TestVisible
    private static void rememberOrgDefaultsForTests(String url, String token, String cookie) {
        if (!Test.isRunningTest()) {
            return;
        }
        Convox_Encryption_Key__c setting = Convox_Encryption_Key__c.getOrgDefaults();
        if (setting == null) {
            setting = new Convox_Encryption_Key__c();
        }
        if (String.isNotBlank(url)) {
            setting.Integration_Url__c = url.length() > 255 ? url.substring(0, 255) : url;
        }
        if (String.isNotBlank(token)) {
            setting.Access_Token__c = cipherForStorage(token);
        }
        if (cookie != null) {
            setting.Session_Cookie__c = cipherForStorage(cookie);
        }
        Database.upsert(setting, AccessLevel.SYSTEM_MODE);
        configLoaded = false;
        cachedConfig = null;
        baseUrl = null;
        accessToken = null;
    }

    public static void storeProtectedCalloutSecret(String url, String plainSecret, String plainCookie) {
        String cipher = cipherForStorage(plainSecret);
        String cookieCipher = cipherForStorage(plainCookie);
        if (cipher == null && cookieCipher == null && String.isBlank(url)) {
            return;
        }
        if (!canWriteProtectedSetting()) {
            throw new ConvoxSettingsException('You do not have permission to save the integration secret.');
        }
        Convox_Encryption_Key__c setting = Convox_Encryption_Key__c.getOrgDefaults();
        if (setting == null) {
            setting = new Convox_Encryption_Key__c();
        }
        if (String.isNotBlank(url)) {
            String trimmed = url.trim();
            setting.Integration_Url__c = trimmed.length() > 255 ? trimmed.substring(0, 255) : trimmed;
        }
        if (cipher != null) {
            setting.Access_Token__c = cipher;
        }
        if (cookieCipher != null) {
            setting.Session_Cookie__c = cookieCipher;
        }
        Database.upsert(setting, AccessLevel.USER_MODE);
        configLoaded = false;
        cachedConfig = null;
        baseUrl = null;
        accessToken = null;
    }

    private static String cipherForStorage(String value) {
        if (!isStorableSecret(value)) {
            return null;
        }
        String cipher = (value.startsWith('v2:') || value.startsWith('v3:'))
            ? value
            : PasswordEncryptionUtil.encryptPassword(value);
        if (cipher.length() > 255) {
            throw new ConvoxSettingsException('The saved value is too long for protected storage.');
        }
        return cipher;
    }

    private static Boolean canWriteProtectedSetting() {
        return Schema.sObjectType.Convox_Encryption_Key__c.isCreateable()
            && Schema.sObjectType.Convox_Encryption_Key__c.isUpdateable()
            && Schema.sObjectType.Convox_Encryption_Key__c.fields.Integration_Url__c.isCreateable()
            && Schema.sObjectType.Convox_Encryption_Key__c.fields.Integration_Url__c.isUpdateable()
            && Schema.sObjectType.Convox_Encryption_Key__c.fields.Access_Token__c.isCreateable()
            && Schema.sObjectType.Convox_Encryption_Key__c.fields.Access_Token__c.isUpdateable()
            && Schema.sObjectType.Convox_Encryption_Key__c.fields.Session_Cookie__c.isCreateable()
            && Schema.sObjectType.Convox_Encryption_Key__c.fields.Session_Cookie__c.isUpdateable();
    }

    public static void rememberIntegrationConfig(String url, String token, String cookie) {
        if (!canWriteProtectedSetting()) {
            return;
        }
        Convox_Encryption_Key__c setting = Convox_Encryption_Key__c.getOrgDefaults();
        if (setting == null) {
            setting = new Convox_Encryption_Key__c();
        }
        if (String.isNotBlank(url)) {
            String trimmed = url.trim();
            setting.Integration_Url__c = trimmed.length() > 255 ? trimmed.substring(0, 255) : trimmed;
        }
        String tokenCipher = cipherForStorage(token);
        String cookieCipher = cipherForStorage(cookie);
        if (tokenCipher != null) {
            setting.Access_Token__c = tokenCipher;
        }
        if (cookieCipher != null) {
            setting.Session_Cookie__c = cookieCipher;
        }
        if (String.isBlank(setting.Integration_Url__c)
            && String.isBlank(setting.Access_Token__c)
            && String.isBlank(setting.Session_Cookie__c)) {
            return;
        }
        Database.upsert(setting, AccessLevel.USER_MODE);
        configLoaded = false;
        cachedConfig = null;
        baseUrl = null;
        accessToken = null;
    }

    private static String revealStoredSecret(String stored) {
        if (String.isBlank(stored)) {
            return stored;
        }
        if (stored.startsWith('v2:') || stored.startsWith('v3:')) {
            return PasswordEncryptionUtil.decryptPassword(stored);
        }
        return null;
    }

    private static Boolean isStorableSecret(String value) {
        return String.isNotBlank(value) && value.replace('*', '').length() > 0;
    }

    private static ConvoxCustomConfig__c latestConfig() {
        if (bulkCallout && configLoaded) {
            return cachedConfig;
        }
        ConvoxCustomConfig__c loaded;
        if (Schema.sObjectType.ConvoxCustomConfig__c.isAccessible()
            && Schema.sObjectType.ConvoxCustomConfig__c.fields.ConVox_URL__c.isAccessible()) {
            List<ConvoxCustomConfig__c> rows = [
                SELECT ConVox_URL__c
                FROM ConvoxCustomConfig__c
                WITH USER_MODE
                ORDER BY LastModifiedDate DESC
                LIMIT 1
            ];
            loaded = rows.isEmpty() ? null : rows[0];
        }
        if (loaded == null || String.isBlank(loaded.ConVox_URL__c)) {
            ConvoxCustomConfig__c hidden = configFromProtectedSetting();
            if (hidden != null) {
                loaded = hidden;
            }
        }
        if (bulkCallout) {
            cachedConfig = loaded;
            configLoaded = true;
        }
        return loaded;
    }

    private static ConvoxCustomConfig__c configFromProtectedSetting() {
        Convox_Encryption_Key__c setting = Convox_Encryption_Key__c.getOrgDefaults();
        if (setting == null || String.isBlank(setting.Integration_Url__c)) {
            return null;
        }
        ConvoxCustomConfig__c cfg = new ConvoxCustomConfig__c();
        cfg.ConVox_URL__c = setting.Integration_Url__c;
        return cfg;
    }

    public class ConvoxSettingsException extends Exception {}
}
