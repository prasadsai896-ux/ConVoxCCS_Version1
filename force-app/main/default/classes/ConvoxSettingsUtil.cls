/**
 * Convox integration settings (URL, access token, session cookie).
 * Security: For production, prefer Named Credentials / External Credentials for callouts.
 * Store tokens in protected custom metadata or encrypt before storing where applicable.
 */
public with sharing class ConvoxSettingsUtil {
    private static String baseUrl;
    private static String accessToken;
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
     * Builds an Apex callout endpoint. Uses the Convox URL saved in Settings so
     * Process/Queue/User/CTI callouts hit the customer host, not the Named Credential placeholder.
     */
    public static String getNamedEndpoint(String path) {
        String normalizedPath = path.startsWith('/') ? path : '/' + path;
        try {
            return getEndpoint(normalizedPath);
        } catch (Exception e) {
            return 'callout:Convox_API_NC' + normalizedPath;
        }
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

    private static ConvoxCustomConfig__c latestConfig() {
        return new IntegrationConfig().load();
    }

    private without sharing class IntegrationConfig {
        ConvoxCustomConfig__c load() {
            List<ConvoxCustomConfig__c> rows = [
                SELECT ConVox_URL__c, ConvoxCCS_Access_token__c, Session_Cookie__c
                FROM ConvoxCustomConfig__c
                ORDER BY LastModifiedDate DESC
                LIMIT 1
            ];
            return rows.isEmpty() ? null : rows[0];
        }
    }

    public class ConvoxSettingsException extends Exception {}
}
