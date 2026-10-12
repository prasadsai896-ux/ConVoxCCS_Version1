trigger ConvoxSettings on ConvoxCustomConfig__c (after insert, after update) {
    if (Test.isRunningTest()) {
        return;
    }
    ConvoxCustomSettingsTriggerHandler.handleSettingsChange(Trigger.new, Trigger.oldMap);
}
