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
        List<List<SObject>> indexed = indexedPhoneMatches(formattedPhone);
        Map<String, List<SearchResult>> matchesByType = new Map<String, List<SearchResult>>();
        if (requested.contains('Lead')) {
            matchesByType.put('Lead', searchInObject('Lead', formattedPhone, indexed));
        }
        if (requested.contains('Account')) {
            matchesByType.put('Account', searchInObject('Account', formattedPhone, indexed));
        }
        if (requested.contains('Opportunity')) {
            matchesByType.put('Opportunity', searchInObject('Opportunity', formattedPhone, indexed));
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

    private static List<List<SObject>> indexedPhoneMatches(String phoneNumber) {
        if (String.isBlank(phoneNumber)) {
            return new List<List<SObject>>();
        }
        try {
            return [
                FIND :phoneNumber IN PHONE FIELDS
                RETURNING
                    Lead(Id, Name, Phone, MobilePhone LIMIT 25),
                    Account(Id, Name, Phone LIMIT 25),
                    Opportunity(Id, Name, Account.Phone LIMIT 25)
                WITH USER_MODE
            ];
        } catch (Exception e) {
            return new List<List<SObject>>();
        }
    }

    private static List<SObject> indexedRows(List<List<SObject>> indexed, Integer index) {
        if (indexed == null || indexed.size() <= index || indexed[index] == null) {
            return new List<SObject>();
        }
        return indexed[index];
    }

    private static List<SearchResult> searchInObject(String objectType, String phoneNumber, List<List<SObject>> indexed) {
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
                for (SObject row : indexedRows(indexed, 0)) {
                    Lead lead = (Lead) row;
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
                for (SObject row : indexedRows(indexed, 1)) {
                    Account acc = (Account) row;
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
                for (SObject row : indexedRows(indexed, 2)) {
                    Opportunity opp = (Opportunity) row;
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
    
    public static String transferLegReference(String callReference, String agentId) {
        if (String.isBlank(callReference) || String.isBlank(agentId)) {
            return callReference;
        }
        return callReference + '-' + agentId;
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
