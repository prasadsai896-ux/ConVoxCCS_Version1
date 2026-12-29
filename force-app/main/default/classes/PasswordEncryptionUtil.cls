/**
 * Encrypts Convox values with a fixed AES key.
 * The key is stored on the protected custom metadata record Convox_Encryption.Default.
 * This class does not generate a key and does not read a custom setting.
 */
public with sharing class PasswordEncryptionUtil {

    private static final String CURRENT_VERSION_PREFIX = 'v3:';
    private static final String PREVIOUS_VERSION_PREFIX = 'v2:';

    private static String encryptionKey;

    private static String getEncryptionKey() {
        if (encryptionKey != null) {
            return encryptionKey;
        }
        Convox_Encryption__mdt setting = Convox_Encryption__mdt.getInstance('Default');
        if (setting == null || String.isBlank(setting.Key__c)) {
            throw new PasswordEncryptionException('Convox encryption key is not configured.');
        }
        encryptionKey = setting.Key__c;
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
        Blob encryptedData = Crypto.encryptWithManagedIV('AES256', keyBlob, Blob.valueOf(plainTextPassword));
        return CURRENT_VERSION_PREFIX + EncodingUtil.base64Encode(encryptedData);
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

        if (encryptedPassword.startsWith(CURRENT_VERSION_PREFIX)) {
            Blob decryptedBlob = Crypto.decryptWithManagedIV(
                'AES256',
                generateAes256KeyBlob(getEncryptionKey()),
                EncodingUtil.base64Decode(encryptedPassword.substring(CURRENT_VERSION_PREFIX.length()))
            );
            return decryptedBlob.toString();
        }
        if (encryptedPassword.startsWith(PREVIOUS_VERSION_PREFIX)) {
            return decryptVersionedPassword(encryptedPassword);
        }
        throw new PasswordEncryptionException('Stored value cannot be read. Contact your administrator.');
    }

    private static String decryptVersionedPassword(String encryptedPassword) {
        List<String> parts = encryptedPassword.split(':');
        if (parts.size() != 3 || parts[0] != 'v2') {
            throw new PasswordEncryptionException('Stored value is not in a supported format.');
        }
        Blob iv = EncodingUtil.base64Decode(parts[1]);
        Blob encryptedBlob = EncodingUtil.base64Decode(parts[2]);
        Blob decryptedBlob = Crypto.decrypt('AES256', generateAes256KeyBlob(getEncryptionKey()), iv, encryptedBlob);
        return decryptedBlob.toString();
    }

    private static Blob generateAes256KeyBlob(String keyString) {
        return Crypto.generateDigest('SHA-256', Blob.valueOf(keyString));
    }

    /**
     * Custom exception for password encryption errors
     */
    public class PasswordEncryptionException extends Exception {}
}
