import { LightningElement, api, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getUserById from '@salesforce/apex/ConvoxUserSetupController.getUserById';
import getAvailableSalesforceUsers from '@salesforce/apex/ConvoxUserSetupController.getAvailableSalesforceUsers';
import checkUserUniqueness from '@salesforce/apex/ConvoxUserSetupController.checkUserUniqueness';
import storeUserSecret from '@salesforce/apex/ConvoxUserSetupController.storeUserSecret';
import { stripNs, namespacedPayload, upsertUiRecord } from 'c/convoxNs';
import USER_OBJECT from '@salesforce/schema/Convox_User__c';
import USER_NAME_FIELD from '@salesforce/schema/Convox_User__c.Name';
import CONV_USER_ID_FIELD from '@salesforce/schema/Convox_User__c.Convox_User_Id__c';
import CONV_PASSWORD_FIELD from '@salesforce/schema/Convox_User__c.Convox_Password__c';
import USER_ACTIVE_FIELD from '@salesforce/schema/Convox_User__c.Active__c';
import AGENT_STATION_FIELD from '@salesforce/schema/Convox_User__c.Agent_Station__c';
import SALESFORCE_USER_FIELD from '@salesforce/schema/Convox_User__c.salesforce_user__c';

const USER_SAVE_FIELDS = [
    USER_NAME_FIELD, CONV_USER_ID_FIELD, CONV_PASSWORD_FIELD, USER_ACTIVE_FIELD,
    AGENT_STATION_FIELD, SALESFORCE_USER_FIELD
];

export default class UserFormComponent extends LightningElement {
    @api recordId;
    @track user = {
        Name: '',
        Convox_User_Id__c: '',
        Convox_Password__c: '',
        Active__c: true,
        Agent_Station__c: '',
        salesforce_user__c: ''
    };
    @track passwordType = 'password';
    @track passwordIcon = 'utility:preview';
    @track salesforceUserOptions = [];
    @track usersLoaded = false;

    get isPasswordRequired() {
        return !this.recordId;
    }

    get currentSalesforceUserId() {
        return this.recordId || null;
    }

    get showNoSalesforceUsers() {
        return this.usersLoaded && this.salesforceUserOptions.length === 0;
    }

    connectedCallback() {
        if (this.recordId) {
            this.loadUser();
        }
    }

    loadUser() {
        getUserById({ userId: this.recordId })
            .then(userRecord => {
                const rec = stripNs(userRecord);
                this.user = { ...this.user, ...rec };
                if (rec.Agent_Station__c) {
                    this.user.Agent_Station__c = String(rec.Agent_Station__c).replace(/[^0-9]/g, '').slice(0, 10);
                }
            })
            .catch(error => {
                this.showToast('Error', error.body ? error.body.message : error.message, 'error');
            });
    }

    @wire(getAvailableSalesforceUsers, { currentUserId: '$currentSalesforceUserId' })
    wiredSalesforceUsers({ error, data }) {
        if (data) {
            this.salesforceUserOptions = data.map(user => ({ label: user.Name, value: user.Id }));
            this.usersLoaded = true;
        } else if (error) {
            this.salesforceUserOptions = [];
            this.usersLoaded = true;
            this.showToast('Error', 'Unable to load Salesforce users.', 'error');
        }
    }

    handleInputChange(event) {
        const field = event.target.name;
        let value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;
        if (field === 'Agent_Station__c') {
            value = value ? String(value).replace(/[^0-9]/g, '').slice(0, 10) : '';
        }
        this.user[field] = value;
    }

    validateForm() {
        const allValid = [...this.template.querySelectorAll('lightning-input, lightning-combobox')]
            .reduce((validSoFar, inputField) => {
                inputField.reportValidity();
                return validSoFar && inputField.checkValidity();
            }, true);
        const userNameRegex = /^[a-zA-Z0-9_]{4,30}$/;
        if (!userNameRegex.test(this.user.Name || '')) {
            this.showToast('Error', 'Username must be 4 to 30 letters, numbers, or underscores.', 'error');
            return false;
        }
        if (!userNameRegex.test(this.user.Convox_User_Id__c || '')) {
            this.showToast('Error', 'User id must be 4 to 30 letters, numbers, or underscores.', 'error');
            return false;
        }
        const password = this.user.Convox_Password__c || '';
        const passwordRegex = /^(?=.*[a-zA-Z])(?=.*\d)(?=.*[!@#$*\-_.])[a-zA-Z0-9!@#$*\-_.]{8,}$/;
        if (this.isPasswordRequired || password) {
            if (!passwordRegex.test(password)) {
                this.showToast('Error', 'Password must be at least 8 characters with a letter, number, and special character.', 'error');
                return false;
            }
        }
        if (this.user.Agent_Station__c && this.user.Agent_Station__c.length !== 10) {
            this.showToast('Error', 'Agent Station must be 10 digits.', 'error');
            return false;
        }
        return allValid;
    }

    async handleSubmit(event) {
        event.preventDefault();
        if (!this.validateForm()) {
            return;
        }
        try {
            const uniquenessError = await checkUserUniqueness({
                name: this.user.Name,
                userId: this.user.Convox_User_Id__c,
                currentId: this.recordId,
                salesforceUserId: this.user.salesforce_user__c
            });
            if (uniquenessError) {
                this.showToast('Error', uniquenessError, 'error');
                return;
            }
            const userRecord = namespacedPayload(USER_OBJECT.objectApiName, {
                ...this.user,
                Id: this.recordId
            }, USER_SAVE_FIELDS);
            const typedSecret = this.user.Convox_Password__c;
            const payload = { ...userRecord };
            delete payload[CONV_PASSWORD_FIELD.fieldApiName];
            const savedId = await upsertUiRecord(USER_OBJECT.objectApiName, payload);
            if (typedSecret) {
                await storeUserSecret({ userId: savedId, plainValue: typedSecret });
            }
            this.dispatchEvent(new CustomEvent('save'));
            this.showToast('Success', 'User saved in Salesforce.', 'success');
        } catch (error) {
            const message = error.body && error.body.message ? error.body.message : error.message;
            this.showToast('Error', 'Error saving user: ' + message, 'error');
        }
    }

    handleCancel() {
        this.dispatchEvent(new CustomEvent('cancel'));
    }

    togglePasswordVisibility(event) {
        event.preventDefault();
        event.stopPropagation();
        this.passwordType = this.passwordType === 'password' ? 'text' : 'password';
        this.passwordIcon = this.passwordType === 'password' ? 'utility:preview' : 'utility:hide';
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
