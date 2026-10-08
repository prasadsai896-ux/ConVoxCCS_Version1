public with sharing class PhoneNumberSearchController {
    @TestVisible private static String testSimulatedMode;
    
    @AuraEnabled
    public static List<SearchResult> searchByPhoneNumber(String phoneNumber, List<String> objectTypes) {
        List<SearchResult> results = new List<SearchResult>();
        
        // Format phone number to handle different formats
        String formattedPhone = formatPhoneNumber(phoneNumber);
        if (objectTypes == null || objectTypes.isEmpty()) {
            return results;
        }

        // Query each object once, before the result loop. Lead, Account, and Opportunity
        // cannot share one SOQL statement.
        Set<String> requested = new Set<String>(objectTypes);
        Map<String, List<SearchResult>> matchesByType = new Map<String, List<SearchResult>>();
        if (requested.contains('Lead')) {
            matchesByType.put('Lead', searchInObject('Lead', formattedPhone));
        }
        if (requested.contains('Account')) {
            matchesByType.put('Account', searchInObject('Account', formattedPhone));
        }
        if (requested.contains('Opportunity')) {
            matchesByType.put('Opportunity', searchInObject('Opportunity', formattedPhone));
        }

        for (String objType : objectTypes) {
            List<SearchResult> objectResults = matchesByType.get(objType);
            if (objectResults != null && !objectResults.isEmpty()) {
                results.addAll(objectResults);
                // If we found results in the first object type, return them
                break;
            }
        }
        
        return results;
    }

    private static List<SearchResult> searchInObject(String objectType, String phoneNumber) {
        List<SearchResult> results = new List<SearchResult>();
        
        switch on objectType {
            when 'Lead' {
                if (testSimulatedMode == 'LEAD_OBJECT_DENY' || !Schema.sObjectType.Lead.isAccessible()) {
                    return results;
                }
                if (!Schema.sObjectType.Lead.fields.Phone.isAccessible() ||
                    !Schema.sObjectType.Lead.fields.MobilePhone.isAccessible() ||
                    !Schema.sObjectType.Lead.fields.Name.isAccessible() ||
                    testSimulatedMode == 'LEAD_FIELD_DENY' ||
                    !Schema.sObjectType.Lead.fields.CreatedDate.isAccessible()) {
                    return results;
                }
                List<Lead> leads = [
                    SELECT Id, Name, Phone, MobilePhone, CreatedDate 
                    FROM Lead
                    WHERE Phone != null
                    OR MobilePhone != null
                    WITH USER_MODE
                    ORDER BY CreatedDate DESC
                    LIMIT 2000
                ];

                for(Lead lead : leads) {
                    String phone = formatPhoneNumber(lead.Phone);
                    String mobile = formatPhoneNumber(lead.MobilePhone);
                    if (phone == phoneNumber || mobile == phoneNumber) {
                        results.add(new SearchResult(lead.Id, lead.Name, 'Lead'));
                    }
                }
            }
            when 'Account' {
                if (testSimulatedMode == 'ACCOUNT_OBJECT_DENY' || !Schema.sObjectType.Account.isAccessible()) {
                    return results;
                }
                if (!Schema.sObjectType.Account.fields.Phone.isAccessible() ||
                    !Schema.sObjectType.Account.fields.Name.isAccessible() ||
                    testSimulatedMode == 'ACCOUNT_FIELD_DENY' ||
                    !Schema.sObjectType.Account.fields.CreatedDate.isAccessible()) {
                    return results;
                }
                List<Account> accounts = [
                    SELECT Id, Name, Phone, CreatedDate 
                    FROM Account
                    WHERE Phone != null
                    WITH USER_MODE
                    ORDER BY CreatedDate DESC
                    LIMIT 2000
                ];

                for(Account acc : accounts) {
                    if (formatPhoneNumber(acc.Phone) == phoneNumber) {
                        results.add(new SearchResult(acc.Id, acc.Name, 'Account'));
                    }
                }
            }
            when 'Opportunity' {
                if (testSimulatedMode == 'OPPORTUNITY_OBJECT_DENY' || !Schema.sObjectType.Opportunity.isAccessible()) {
                    return results;
                }
                if (!Schema.sObjectType.Opportunity.fields.Name.isAccessible() ||
                    !Schema.sObjectType.Opportunity.fields.CreatedDate.isAccessible() ||
                    testSimulatedMode == 'OPPORTUNITY_FIELD_DENY' ||
                    !Schema.sObjectType.Account.fields.Phone.isAccessible()) {
                    return results;
                }
                List<Opportunity> opportunities = [
                    SELECT Id, Name, Account.Phone, CreatedDate
                    FROM Opportunity
                    WHERE Account.Phone != null
                    WITH USER_MODE
                    ORDER BY CreatedDate DESC
                    LIMIT 2000
                ];

                for(Opportunity opp : opportunities) {
                    if (formatPhoneNumber(opp.Account.Phone) == phoneNumber) {
                        results.add(new SearchResult(opp.Id, opp.Name, 'Opportunity'));
                    }
                }
            }
        }
        
        return results;
    }
    
    private static String formatPhoneNumber(String phoneNumber) {
        if (String.isBlank(phoneNumber)) {
            return '';
        }
        // Remove all non-numeric characters
        return phoneNumber.replaceAll('[^0-9]', '');
    }
    
    public class SearchResult {
        @AuraEnabled public String Id;
        @AuraEnabled public String Name;
        @AuraEnabled public String ObjectType;
        
        public SearchResult(String id, String name, String objectType) {
            this.Id = id;
            this.Name = name;
            this.ObjectType = objectType;
        }
    }
}
