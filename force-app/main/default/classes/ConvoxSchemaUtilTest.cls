@isTest
private class ConvoxSchemaUtilTest {
    @isTest
    static void testTokenAndCopyIncoming() {
        Process__c incoming = new Process__c(
            Name = 'SchemaUtilProc',
            convox_Process_Name__c = 'SchemaUtilProc',
            Process_Type__c = 'manual',
            Process_Description__c = 'desc',
            Active__c = true
        );
        Map<String, Schema.SObjectField> fieldMap = Schema.sObjectType.Process__c.fields.getMap();
        Test.startTest();
        Schema.SObjectField nameToken = ConvoxSchemaUtil.token(fieldMap, 'Name');
        Schema.SObjectField typeToken = ConvoxSchemaUtil.token(fieldMap, 'Process_Type__c');
        Schema.SObjectField missing = ConvoxSchemaUtil.token(fieldMap, 'Not_A_Real_Field__c');
        Schema.SObjectField blank = ConvoxSchemaUtil.token(fieldMap, '');
        SObject copied = ConvoxSchemaUtil.copyIncoming(incoming);
        SObject none = ConvoxSchemaUtil.copyIncoming(null);
        Test.stopTest();
        Assert.isNotNull(nameToken, 'Name token should resolve');
        Assert.isNotNull(typeToken, 'Process Type token should resolve with or without namespace');
        Assert.isNull(missing, 'Unknown field should be null');
        Assert.isNull(blank, 'Blank api name should be null');
        Assert.isNull(none, 'Null incoming should return null');
        Process__c toSave = (Process__c) copied;
        Assert.areEqual('SchemaUtilProc', toSave.Name, 'Copied Name should match');
        Assert.areEqual('manual', toSave.Process_Type__c, 'Copied Process Type should match');
    }
}
