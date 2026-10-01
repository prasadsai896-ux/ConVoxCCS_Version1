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
    
    @AuraEnabled
    public static void createTask(Map<String, Object> taskData) {
      

        // Debug each field
        String subject = (String)taskData.get('Subject');
        String description = (String)taskData.get('Description');
        String status = (String)taskData.get('Status');
        String priority = (String)taskData.get('Priority');
        String whoId = (String)taskData.get('WhoId');
        String activityDateStr = (String)taskData.get('ActivityDate');
        String Phone_number = (String)taskData.get('Phone');
        String CallDispotion = (String)taskData.get('CallDisposition');


        // FLS: Object-level check
        if (testSimulatedMode == 'TASK_OBJECT_DENY' || !Schema.sObjectType.Task.isCreateable()) {
            throw new AuraHandledException('You do not have permission to create Task records.');
        }

        // FLS: Field-level checks
        List<String> missingFields = new List<String>();
        if (!Schema.sObjectType.Task.fields.Subject.isCreateable()) missingFields.add('Subject');
        if (!Schema.sObjectType.Task.fields.Description.isCreateable()) missingFields.add('Description');
        if (!Schema.sObjectType.Task.fields.Status.isCreateable()) missingFields.add('Status');
        if (!Schema.sObjectType.Task.fields.Priority.isCreateable()) missingFields.add('Priority');
        if (!Schema.sObjectType.Task.fields.WhoId.isCreateable()) missingFields.add('WhoId');
        if (!Schema.sObjectType.Task.fields.ActivityDate.isCreateable()) missingFields.add('ActivityDate');
        if (!Schema.sObjectType.Task.fields.CallDisposition.isCreateable()) missingFields.add('CallDisposition');
        // Add any other fields you use

        if (testSimulatedMode == 'TASK_FIELD_DENY') {
            missingFields.add('Subject');
        }
        if (!missingFields.isEmpty()) {
            throw new AuraHandledException('You do not have create access to the following Task fields: ' + String.join(missingFields, ', '));
        }

        Id relatedWhoId = authorizedWhoId(whoId);

        Task newTask = new Task();
        newTask.Subject = subject;
        newTask.Description = description;
        newTask.Status = status;
        newTask.Priority = 'Normal';
        newTask.CallDisposition = CallDispotion;
        if (relatedWhoId != null) {
            newTask.WhoId = relatedWhoId;
        }

        if (activityDateStr != null && activityDateStr != '') {
            newTask.ActivityDate = Date.valueOf(activityDateStr);
        }

        Boolean canReadContact = Schema.sObjectType.Contact.isAccessible()
            && Schema.sObjectType.Contact.fields.Id.isAccessible();
        Boolean canReadLead = Schema.sObjectType.Lead.isAccessible()
            && Schema.sObjectType.Lead.fields.Id.isAccessible();
        if (testSimulatedMode == 'TASK_OBJECT_DENY'
            || !Schema.sObjectType.Task.isCreateable()
            || !Schema.sObjectType.Task.fields.WhoId.isCreateable()) {
            throw new AuraHandledException('You do not have permission to create Task records.');
        }
        if (relatedWhoId != null) {
            Schema.SObjectType whoType = relatedWhoId.getSObjectType();
            if ((whoType == Contact.SObjectType && !canReadContact)
                || (whoType == Lead.SObjectType && !canReadLead)) {
                throw new AuraHandledException('You do not have permission to relate this record.');
            }
        }

        SObjectAccessDecision decision = Security.stripInaccessible(
            AccessType.CREATABLE,
            new List<Task>{ newTask }
        );
        Database.insert(decision.getRecords(), AccessLevel.USER_MODE);
    }

    private static Id authorizedWhoId(String whoId) {
        if (String.isBlank(whoId)) {
            return null;
        }
        Id relatedId;
        try {
            relatedId = (Id) whoId;
        } catch (Exception invalidRelated) {
            throw new AuraHandledException('Related record is not valid.');
        }
        if (relatedId.getSObjectType() == Contact.SObjectType) {
            if (!Schema.sObjectType.Contact.isAccessible()
                || !Schema.sObjectType.Contact.fields.Id.isAccessible()) {
                throw new AuraHandledException('You do not have permission to relate this Contact.');
            }
            List<Contact> contacts = [
                SELECT Id
                FROM Contact
                WHERE Id = :relatedId
                WITH USER_MODE
                LIMIT 1
            ];
            if (contacts.isEmpty()) {
                throw new AuraHandledException('Related Contact was not found.');
            }
            return contacts[0].Id;
        }
        if (relatedId.getSObjectType() == Lead.SObjectType) {
            if (!Schema.sObjectType.Lead.isAccessible()
                || !Schema.sObjectType.Lead.fields.Id.isAccessible()) {
                throw new AuraHandledException('You do not have permission to relate this Lead.');
            }
            List<Lead> leads = [
                SELECT Id
                FROM Lead
                WHERE Id = :relatedId
                WITH USER_MODE
                LIMIT 1
            ];
            if (leads.isEmpty()) {
                throw new AuraHandledException('Related Lead was not found.');
            }
            return leads[0].Id;
        }
        throw new AuraHandledException('A task can only be related to a Contact or Lead.');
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
