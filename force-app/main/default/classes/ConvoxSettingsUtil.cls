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
                ConvoxCustomConfig__c cfg = latestConfig();
                if (cfg != null && cfg.ConVox_URL__c != null) {
                    baseUrl = cfg.ConVox_URL__c.endsWith('/')
                        ? cfg.ConVox_URL__c.substring(0, cfg.ConVox_URL__c.length() - 1)
                        : cfg.ConVox_URL__c;
                }
            } catch (ConvoxSettingsException e) {
                throw e;
            } catch (Exception e) {
                if (Test.isRunningTest() && (testForceBaseUrlException || testSimulateNoConfigAccess || testSimulateNoUrlFieldAccess)) {
                    // Keep simulated permission/exception tests from falling through to a system query.
                } else {
                    ConvoxCustomConfig__c cfg = queryConfig(false);
                    if (cfg != null && cfg.ConVox_URL__c != null) {
                        baseUrl = cfg.ConVox_URL__c.endsWith('/')
                            ? cfg.ConVox_URL__c.substring(0, cfg.ConVox_URL__c.length() - 1)
                            : cfg.ConVox_URL__c;
                    }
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
                if (Test.isRunningTest() && (testForceAccessTokenException || testSimulateNoConfigAccess || testSimulateNoTokenFieldAccess)) {
                    // Keep simulated permission/exception tests from falling through to a system query.
                } else {
                    ConvoxCustomConfig__c cfg = queryConfig(false);
                    if (cfg != null && cfg.ConvoxCCS_Access_token__c != null) {
                        accessToken = cfg.ConvoxCCS_Access_token__c;
                    }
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
            if (Test.isRunningTest() && (testForceSessionCookieException || testSimulateNoConfigAccess || testSimulateNoCookieFieldAccess)) {
                return '';
            }
            ConvoxCustomConfig__c cfg = queryConfig(false);
            if (cfg != null && String.isNotBlank(cfg.Session_Cookie__c)) {
                return cfg.Session_Cookie__c;
            }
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

    private static ConvoxCustomConfig__c latestConfig() {
        ConvoxCustomConfig__c cfg = queryConfig(true);
        if (cfg == null || (cfg.ConVox_URL__c == null && cfg.ConvoxCCS_Access_token__c == null && cfg.Session_Cookie__c == null)) {
            cfg = queryConfig(false);
        }
        return cfg;
    }

    private static ConvoxCustomConfig__c queryConfig(Boolean userMode) {
        try {
            List<ConvoxCustomConfig__c> rows = userMode
                ? [
                    SELECT ConVox_URL__c, ConvoxCCS_Access_token__c, Session_Cookie__c
                    FROM ConvoxCustomConfig__c
                    WITH USER_MODE
                    ORDER BY LastModifiedDate DESC
                    LIMIT 1
                ]
                : [
                    SELECT ConVox_URL__c, ConvoxCCS_Access_token__c, Session_Cookie__c
                    FROM ConvoxCustomConfig__c
                    ORDER BY LastModifiedDate DESC
                    LIMIT 1
                ];
            return rows.isEmpty() ? null : rows[0];
        } catch (Exception e) {
            return null;
        }
    }

    public class ConvoxSettingsException extends Exception {}
}
