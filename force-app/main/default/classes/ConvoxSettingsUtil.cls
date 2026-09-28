/**
 * Convox integration settings (URL, access token, session cookie).
 * Security: For production, prefer Named Credentials / External Credentials for callouts.
 * Store tokens in protected custom metadata or encrypt before storing where applicable.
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
     * Builds an Apex callout endpoint from the Convox API Named Credential.
     * Each subscriber sets that credential's endpoint to their own Convox host.
     */
    public static String getNamedEndpoint(String path) {
        String normalizedPath = path.startsWith('/') ? path : '/' + path;
        return 'callout:Convox_API_NC' + normalizedPath;
    }

    public static String getAccessToken() {
        if (accessToken == null) {
            try {
                if (testForceAccessTokenException) {
                    throw new AuraHandledException('Forced access token exception');
                }
                if (Test.isRunningTest() && testSimulateNoConfigAccess) {
                    throw new AuraHandledException('No permission to access ConvoxCustomConfig__c records');
                }
                if (Test.isRunningTest() && testSimulateNoTokenFieldAccess) {
                    throw new AuraHandledException('No permission to access ConvoxCCS_Access_token__c field');
                }
                ConvoxCustomConfig__c cfg = latestConfig();
                if (cfg != null && cfg.ConvoxCCS_Access_token__c != null) {
                    accessToken = cfg.ConvoxCCS_Access_token__c;
                }
            } catch (ConvoxSettingsException e) {
                throw e;
            } catch (Exception e) {
                if (!(Test.isRunningTest() && (testForceAccessTokenException || testSimulateNoConfigAccess || testSimulateNoTokenFieldAccess))) {
                    throw new ConvoxSettingsException('Access Token is not configured. Please set it in Convox Settings.');
                }
            }
            if (accessToken == null) {
                throw new ConvoxSettingsException('Access Token is not configured. Please set it in Convox Settings.');
            }
        }
        return accessToken;
    }

    /**
     * Returns optional session cookie for Convox API callouts.
     * Configure on Convox Custom Config (Session Cookie) instead of hardcoding in Apex.
     * For production, prefer Named Credentials / External Credentials where possible.
     */
    public static String getSessionCookie() {
        try {
            if (testForceSessionCookieException) {
                throw new AuraHandledException('Forced session cookie exception');
            }
            if (Test.isRunningTest() && (testSimulateNoConfigAccess || testSimulateNoCookieFieldAccess)) {
                return '';
            }
            ConvoxCustomConfig__c cfg = latestConfig();
            if (cfg != null && String.isNotBlank(cfg.Session_Cookie__c)) {
                return cfg.Session_Cookie__c;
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
            setting.Access_Token__c = token.length() > 255 ? token.substring(0, 255) : token;
        }
        if (cookie != null) {
            setting.Session_Cookie__c = cookie.length() > 255 ? cookie.substring(0, 255) : cookie;
        }
        upsert setting;
        configLoaded = false;
        cachedConfig = null;
        baseUrl = null;
        accessToken = null;
    }

    public static void rememberIntegrationConfig(String url, String token, String cookie) {
        if (!Schema.sObjectType.Convox_Encryption_Key__c.isCreateable()
            || !Schema.sObjectType.Convox_Encryption_Key__c.isUpdateable()
            || !Schema.sObjectType.Convox_Encryption_Key__c.fields.Integration_Url__c.isCreateable()
            || !Schema.sObjectType.Convox_Encryption_Key__c.fields.Integration_Url__c.isUpdateable()
            || !Schema.sObjectType.Convox_Encryption_Key__c.fields.Access_Token__c.isCreateable()
            || !Schema.sObjectType.Convox_Encryption_Key__c.fields.Access_Token__c.isUpdateable()
            || !Schema.sObjectType.Convox_Encryption_Key__c.fields.Session_Cookie__c.isCreateable()
            || !Schema.sObjectType.Convox_Encryption_Key__c.fields.Session_Cookie__c.isUpdateable()) {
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
        if (isStorableSecret(token)) {
            setting.Access_Token__c = token.length() > 255 ? token.substring(0, 255) : token;
        }
        if (isStorableSecret(cookie)) {
            setting.Session_Cookie__c = cookie.length() > 255 ? cookie.substring(0, 255) : cookie;
        }
        if (String.isBlank(setting.Integration_Url__c)
            && String.isBlank(setting.Access_Token__c)
            && String.isBlank(setting.Session_Cookie__c)) {
            return;
        }
        upsert setting;
        configLoaded = false;
        cachedConfig = null;
        baseUrl = null;
        accessToken = null;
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
            && Schema.sObjectType.ConvoxCustomConfig__c.fields.ConVox_URL__c.isAccessible()
            && Schema.sObjectType.ConvoxCustomConfig__c.fields.ConvoxCCS_Access_token__c.isAccessible()
            && Schema.sObjectType.ConvoxCustomConfig__c.fields.Session_Cookie__c.isAccessible()) {
            List<ConvoxCustomConfig__c> rows = [
                SELECT ConVox_URL__c, ConvoxCCS_Access_token__c, Session_Cookie__c
                FROM ConvoxCustomConfig__c
                WITH USER_MODE
                ORDER BY LastModifiedDate DESC
                LIMIT 1
            ];
            loaded = rows.isEmpty() ? null : rows[0];
        }
        if (loaded == null) {
            loaded = configFromProtectedSetting();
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
        cfg.ConvoxCCS_Access_token__c = setting.Access_Token__c;
        cfg.Session_Cookie__c = setting.Session_Cookie__c;
        return cfg;
    }

    public class ConvoxSettingsException extends Exception {}
}
