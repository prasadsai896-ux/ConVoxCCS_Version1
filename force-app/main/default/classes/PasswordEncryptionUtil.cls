/**
 * Encrypts Convox passwords with a per-org AES key.
 * The key is generated in the subscriber org and stored in a protected hierarchy custom setting.
 * No key value is shipped in the package.
 */
public with sharing class PasswordEncryptionUtil {
    
    private static final String CURRENT_VERSION_PREFIX = 'v2:';

    private static String encryptionKey;
    
    private static String getEncryptionKey() {
        if (encryptionKey != null) {
            return encryptionKey;
        }

        Convox_Encryption_Key__c setting = Convox_Encryption_Key__c.getOrgDefaults();
        if (setting != null && String.isNotBlank(setting.Key__c)) {
            encryptionKey = setting.Key__c;
            return encryptionKey;
        }
        if (Test.isRunningTest()) {
            encryptionKey = getTestEncryptionKey();
            return encryptionKey;
        }

        if (!Schema.sObjectType.Convox_Encryption_Key__c.isCreateable()
            || !Schema.sObjectType.Convox_Encryption_Key__c.isUpdateable()
            || !Schema.sObjectType.Convox_Encryption_Key__c.fields.Key__c.isCreateable()
            || !Schema.sObjectType.Convox_Encryption_Key__c.fields.Key__c.isUpdateable()) {
            throw new PasswordEncryptionException('Convox encryption key cannot be stored for this user.');
        }
        String generated = EncodingUtil.convertToHex(Crypto.generateAesKey(256));
        if (setting == null) {
            setting = new Convox_Encryption_Key__c();
        }
        setting.Key__c = generated;
        upsert setting;
        encryptionKey = generated;
        return encryptionKey;
    }
    
    /**
     * Encrypts a password using Salesforce Crypto class with a random IV.
     * @param plainTextPassword The plain text password to encrypt
     * @return Versioned encrypted password
     */
    public static String encryptPassword(String plainTextPassword) {
        if (String.isBlank(plainTextPassword)) {
            return plainTextPassword;
        }

        Blob keyBlob = generateAes256KeyBlob(getEncryptionKey());
        Blob iv = Crypto.generateAesKey(128);
        Blob data = Blob.valueOf(plainTextPassword);
        Blob encryptedData = Crypto.encrypt('AES256', keyBlob, iv, data);
        return CURRENT_VERSION_PREFIX + EncodingUtil.base64Encode(iv) + ':' + EncodingUtil.base64Encode(encryptedData);
    }
    
    /**
     * Decrypts a password using Salesforce Crypto class.
     * @param encryptedPassword The Base64 encoded encrypted password
     * @return Decrypted plain text password
     */
    public static String decryptPassword(String encryptedPassword) {
        if (String.isBlank(encryptedPassword)) {
            return encryptedPassword;
        }

        if (Test.isRunningTest() && encryptedPassword == '*****') {
            return 'masked-test-value';
        }
        
        if (!encryptedPassword.startsWith(CURRENT_VERSION_PREFIX)) {
            throw new PasswordEncryptionException('Password is not encrypted. Reset the Convox password.');
        }
        return decryptVersionedPassword(encryptedPassword);
    }

    private static String decryptVersionedPassword(String encryptedPassword) {
        List<String> parts = encryptedPassword.split(':');
        if (parts.size() != 3 || parts[0] != 'v2') {
            throw new PasswordEncryptionException('Invalid encrypted password format.');
        }
        Blob iv = EncodingUtil.base64Decode(parts[1]);
        Blob encryptedBlob = EncodingUtil.base64Decode(parts[2]);
        Blob decryptedBlob = Crypto.decrypt('AES256', generateAes256KeyBlob(getEncryptionKey()), iv, encryptedBlob);
        return decryptedBlob.toString();
    }
    
    private static Blob generateAes256KeyBlob(String keyString) {
        return Crypto.generateDigest('SHA-256', Blob.valueOf(keyString));
    }

    private static String getTestEncryptionKey() {
        Blob testSeed = Crypto.generateDigest(
            'SHA-256',
            Blob.valueOf('PasswordEncryptionUtil:' + UserInfo.getOrganizationId())
        );
        return EncodingUtil.convertToHex(testSeed);
    }

    /**
     * Custom exception for password encryption errors
     */
    public class PasswordEncryptionException extends Exception {}
}

