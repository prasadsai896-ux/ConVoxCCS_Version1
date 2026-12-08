@isTest
private class PasswordEncryptionUtilTest {

    @TestSetup
    static void setupTestData() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User standardUser = new User(Alias = 'stusr', Email = 'pwenc@convox.test', EmailEncodingKey = 'UTF-8', LastName = 'PasswordEncTest',
            LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US', ProfileId = p.Id, TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'pwenc' + System.currentTimeMillis() + '@convox.test');
        insert standardUser;
    }

    private static User getStandardUser() {
        return [SELECT Id FROM User WHERE UserName LIKE 'pwenc%@convox.test' ORDER BY CreatedDate DESC LIMIT 1];
    }

    @isTest
    static void testEncryptPassword_Success() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            String plainTextPassword = 'TestPassword123!';
            String encryptedPassword = PasswordEncryptionUtil.encryptPassword(plainTextPassword);
            Test.stopTest();
            Assert.areNotEqual(plainTextPassword, encryptedPassword, 'Encrypted password should be different from plain text');
            Assert.areNotEqual(null, encryptedPassword, 'Encrypted password should not be null');
            Assert.isTrue(encryptedPassword.length() > 0, 'Encrypted password should not be empty');
            Assert.isTrue(encryptedPassword.length() > plainTextPassword.length(), 'Encrypted password should be longer than plain text');
        }
    }
    
    @isTest
    static void testDecryptPassword_Success() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            String plainTextPassword = 'TestPassword123!';
            String encryptedPassword = PasswordEncryptionUtil.encryptPassword(plainTextPassword);
            String decryptedPassword = PasswordEncryptionUtil.decryptPassword(encryptedPassword);
            Test.stopTest();
            Assert.areEqual(plainTextPassword, decryptedPassword, 'Decrypted password should match original');
        }
    }
    
    @isTest
    static void testEncryptDecryptRoundTrip() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            List<String> testPasswords = new List<String>{
                'SimplePass123', 'Complex!@#$%^&*()Password123', 'ShortP1!', 'VeryLongPasswordThatExceedsNormalLength123!@#$%',
                'PasswordWithSpecialChars!@#$%^&*()_+-=[]{}|;:,.<>?', '123456789', 'abcdefghijklmnopqrstuvwxyz', 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'
            };
            for (String originalPassword : testPasswords) {
                String encrypted = PasswordEncryptionUtil.encryptPassword(originalPassword);
                String decrypted = PasswordEncryptionUtil.decryptPassword(encrypted);
                Assert.areEqual(originalPassword, decrypted, 'Round-trip encryption/decryption failed for: ' + originalPassword);
            }
            Test.stopTest();
        }
    }
    
    @isTest
    static void testEncryptPassword_NullInput() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            Assert.areEqual(null, PasswordEncryptionUtil.encryptPassword(null), 'Encrypting null should return null');
            Test.stopTest();
        }
    }

    @isTest
    static void testEncryptPassword_EmptyString() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            Assert.areEqual('', PasswordEncryptionUtil.encryptPassword(''), 'Encrypting empty string should return empty string');
            Test.stopTest();
        }
    }

    @isTest
    static void testEncryptPassword_BlankString() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            Assert.areEqual('   ', PasswordEncryptionUtil.encryptPassword('   '), 'Encrypting blank string should return blank string');
            Test.stopTest();
        }
    }

    @isTest
    static void testDecryptPassword_NullInput() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            Assert.areEqual(null, PasswordEncryptionUtil.decryptPassword(null), 'Decrypting null should return null');
            Test.stopTest();
        }
    }

    @isTest
    static void testDecryptPassword_EmptyString() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            Assert.areEqual('', PasswordEncryptionUtil.decryptPassword(''), 'Decrypting empty string should return empty string');
            Test.stopTest();
        }
    }
    
    @isTest
    static void testDecryptPassword_PlainTextRejected() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            String plainTextPassword = 'PlainTextPassword123';
            try {
                PasswordEncryptionUtil.decryptPassword(plainTextPassword);
                Assert.fail('Plain text passwords should not be accepted by decryptPassword');
            } catch (Exception e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected plaintext rejection error');
            }
        }
    }

    @isTest
    static void testDecryptPassword_ShortPlainTextRejected() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            String shortPassword = 'Short123';
            try {
                PasswordEncryptionUtil.decryptPassword(shortPassword);
                Assert.fail('Short plain text passwords should not be accepted by decryptPassword');
            } catch (Exception e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected plaintext rejection error');
            }
        }
    }

    @isTest
    static void testDecryptPassword_InvalidEncryptedFormat() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            String invalidEncrypted = 'ThisIsNotAValidBase64EncryptedPasswordButItIsLongEnoughToTriggerTheCheck';
            String definitelyNotBase64 = '%%%not-base64%%%';
            try {
                PasswordEncryptionUtil.decryptPassword(invalidEncrypted);
                Assert.fail('Invalid encrypted format should be rejected');
            } catch (Exception e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected invalid format rejection error');
            }
            try {
                PasswordEncryptionUtil.decryptPassword(definitelyNotBase64);
                Assert.fail('Non-base64 values should be rejected');
            } catch (Exception e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected non-base64 rejection error');
            }
        }
    }

    @isTest
    static void testConsistentEncryption() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            String password = 'TestPassword123!';
            String encrypted1 = PasswordEncryptionUtil.encryptPassword(password);
            String encrypted2 = PasswordEncryptionUtil.encryptPassword(password);
            String decrypted1 = PasswordEncryptionUtil.decryptPassword(encrypted1);
            String decrypted2 = PasswordEncryptionUtil.decryptPassword(encrypted2);
            Test.stopTest();
            Assert.areEqual(password, decrypted1, 'First encryption should decrypt correctly');
            Assert.areEqual(password, decrypted2, 'Second encryption should decrypt correctly');
            Assert.areEqual(decrypted1, decrypted2, 'Both encrypted versions should decrypt to the same value');
        }
    }
    
    @isTest
    static void testEncryptPassword_SpecialCharacters() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            List<String> specialCharPasswords = new List<String>{ 'Pass!@#$%^&*()', 'Test-_.Password', 'P@ssw0rd#123', 'Password with spaces', 'Password\nWith\nNewlines', 'Password\tWith\tTabs' };
            for (String password : specialCharPasswords) {
                String encrypted = PasswordEncryptionUtil.encryptPassword(password);
                Assert.areEqual(password, PasswordEncryptionUtil.decryptPassword(encrypted), 'Special character password failed: ' + password);
            }
            Test.stopTest();
        }
    }

    @isTest
    static void testEncryptPassword_UnicodeCharacters() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            String unicodePassword = 'Passwordæµ‹è¯•123';
            String encrypted = PasswordEncryptionUtil.encryptPassword(unicodePassword);
            Assert.areEqual(unicodePassword, PasswordEncryptionUtil.decryptPassword(encrypted), 'Unicode password should encrypt/decrypt correctly');
            Test.stopTest();
        }
    }

    @isTest
    static void testMultipleEncryptionDecryptionCycles() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            String originalPassword = 'TestPassword123!';
            String currentPassword = originalPassword;
            for (Integer i = 0; i < 5; i++) {
                String encrypted = PasswordEncryptionUtil.encryptPassword(currentPassword);
                String decrypted = PasswordEncryptionUtil.decryptPassword(encrypted);
                Assert.areEqual(originalPassword, decrypted, 'Password should remain consistent after cycle ' + i);
                currentPassword = decrypted;
            }
            Test.stopTest();
        }
    }

    @isTest
    static void testEncryptionKeyConsistency() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            String password1 = 'Password1';
            String password2 = 'Password2';
            String encrypted1a = PasswordEncryptionUtil.encryptPassword(password1);
            String encrypted1b = PasswordEncryptionUtil.encryptPassword(password1);
            String encrypted2 = PasswordEncryptionUtil.encryptPassword(password2);
            Assert.areEqual(password1, PasswordEncryptionUtil.decryptPassword(encrypted1a), 'First encryption of password1 should decrypt correctly');
            Assert.areEqual(password1, PasswordEncryptionUtil.decryptPassword(encrypted1b), 'Second encryption of password1 should decrypt correctly');
            Assert.areEqual(password2, PasswordEncryptionUtil.decryptPassword(encrypted2), 'Encryption of password2 should decrypt correctly');
            Test.stopTest();
        }
    }

    @isTest
    static void testVeryLongPassword() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            String longPassword = '';
            for (Integer i = 0; i < 150; i++) longPassword += 'A';
            longPassword += '123!';
            String encrypted = PasswordEncryptionUtil.encryptPassword(longPassword);
            Assert.areEqual(longPassword, PasswordEncryptionUtil.decryptPassword(encrypted), 'Very long password should encrypt/decrypt correctly');
            Test.stopTest();
        }
    }

    @isTest
    static void testPasswordWithEqualsSign() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            String passwordWithEquals = 'Password=123';
            String encrypted = PasswordEncryptionUtil.encryptPassword(passwordWithEquals);
            Assert.areEqual(passwordWithEquals, PasswordEncryptionUtil.decryptPassword(encrypted), 'Password with equals sign should encrypt/decrypt correctly');
            Test.stopTest();
        }
    }

    @isTest
    static void testBulkEncryptionDecryption() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Test.startTest();
            List<String> passwords = new List<String>();
            for (Integer i = 0; i < 100; i++) passwords.add('Password' + i + '!');
            List<String> encrypted = new List<String>();
            for (String pwd : passwords) encrypted.add(PasswordEncryptionUtil.encryptPassword(pwd));
            List<String> decrypted = new List<String>();
            for (String enc : encrypted) decrypted.add(PasswordEncryptionUtil.decryptPassword(enc));
            Test.stopTest();
            for (Integer i = 0; i < passwords.size(); i++) Assert.areEqual(passwords[i], decrypted[i], 'Bulk encryption/decryption failed at index ' + i);
        }
    }

    @isTest
    static void testDecryptLegacyVersion() {
        User standardUser = getStandardUser();
        System.runAs(standardUser) {
            Blob keySeed = Crypto.generateDigest(
                'SHA-256',
                Blob.valueOf('PasswordEncryptionUtil:' + UserInfo.getOrganizationId())
            );
            Blob keyBlob = Crypto.generateDigest('SHA-256', Blob.valueOf(EncodingUtil.convertToHex(keySeed)));
            Blob iv = Crypto.generateAesKey(128);
            Blob encrypted = Crypto.encrypt('AES256', keyBlob, iv, Blob.valueOf('legacy-secret'));
            String stored = 'v2:' + EncodingUtil.base64Encode(iv) + ':' + EncodingUtil.base64Encode(encrypted);
            Test.startTest();
            String decrypted = PasswordEncryptionUtil.decryptPassword(stored);
            String current = PasswordEncryptionUtil.encryptPassword('legacy-secret');
            Test.stopTest();
            Assert.areEqual('legacy-secret', decrypted, 'Previous ciphertext should still decrypt');
            Assert.isTrue(current.startsWith('v3:'), 'New ciphertext should use managed IV');
        }
    }

    @isTest
    static void testOrgKeyIsCreatedWhenMissing() {
        Convox_Encryption_Key__c setting = Convox_Encryption_Key__c.getOrgDefaults();
        if (setting == null) {
            setting = new Convox_Encryption_Key__c();
        }
        setting.Key__c = null;
        upsert setting;
        PasswordEncryptionUtil.testPersistOrgKey = true;
        Test.startTest();
        String encrypted = PasswordEncryptionUtil.encryptPassword('OrgKey#1');
        Test.stopTest();
        Assert.isTrue(encrypted.startsWith('v3:'), 'Encryption should use the org key');
        Assert.areEqual('OrgKey#1', PasswordEncryptionUtil.decryptPassword(encrypted), 'Org key should round-trip');
    }

    @isTest
    static void testRejectsMalformedLegacyCipher() {
        try {
            PasswordEncryptionUtil.decryptPassword('v2:only-one-part');
            Assert.fail('Malformed legacy cipher should be rejected');
        } catch (Exception e) {
            Assert.isTrue(String.isNotBlank(e.getMessage()), 'Expected a format error');
        }
    }
}

