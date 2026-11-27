Integer movedSettings = 0;
List<ConvoxCustomConfig__c> configs = [
    SELECT ConVox_URL__c, ConvoxCCS_Access_token__c
    FROM ConvoxCustomConfig__c
    LIMIT 1
];
if (!configs.isEmpty()) {
    ConvoxCustomConfig__c config = configs[0];
    String cookie;
    try {
        cookie = (String) config.get('Session_Cookie__c');
    } catch (Exception ignored) {
        cookie = null;
    }
    if (String.isNotBlank(config.ConvoxCCS_Access_token__c) || String.isNotBlank(cookie)) {
        ConvoxSettingsUtil.storeProtectedCalloutSecret(config.ConVox_URL__c, config.ConvoxCCS_Access_token__c, cookie);
        movedSettings = 1;
    }
}
System.debug('movedSettings=' + movedSettings);
