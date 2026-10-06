import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import getSettingsRecord from '@salesforce/apex/ConvoxSetupController.getSettingsRecord';
import saveSettingsRecord from '@salesforce/apex/ConvoxSetupController.saveSettingsRecord';
import { stripNs, namespacedPayload, upsertUiRecord } from 'c/convoxNs';
import SETTINGS_OBJECT from '@salesforce/schema/ConvoxCustomConfig__c';
import SETTINGS_NAME_FIELD from '@salesforce/schema/ConvoxCustomConfig__c.Name';
import SETTINGS_URL_FIELD from '@salesforce/schema/ConvoxCustomConfig__c.ConVox_URL__c';
import SETTINGS_RECEIVER_FIELD from '@salesforce/schema/ConvoxCustomConfig__c.Salesforce_Platform_Event_reciever_User__c';
import SETTINGS_TOKEN_FIELD from '@salesforce/schema/ConvoxCustomConfig__c.ConvoxCCS_Access_token__c';

const noopLogger = () => {};
export default class SettingsFormComponent extends LightningElement {
    @api recordId;
    @track settings;
    @track error;
    @track isLoading = true;

    get formTitle() {
        return this.recordId ? 'Edit Convox Settings' : 'Add Convox Settings';
    }

    connectedCallback() {
        if (this.recordId) {
            this.loadSettings();
        } else {
            // Creation mode: show blank form
            this.settings = { ConVox_URL__c: '', Salesforce_Platform_Event_reciever_User__c: '', ConvoxCCS_Access_token__c: '' };
            this.isLoading = false;
        }
    }

    loadSettings() {
        getSettingsRecord({ recordId: this.recordId })
            .then(result => {
                if (result) {
                    const rec = stripNs(result);
                    this.settings = {
                        Id: rec.Id,
                        ConVox_URL__c: rec.ConVox_URL__c || '',
                        Salesforce_Platform_Event_reciever_User__c: rec.Salesforce_Platform_Event_reciever_User__c || '',
                        ConvoxCCS_Access_token__c: ''
                    };
                    this.error = undefined;
                } else {
                    this.error = { body: { message: 'Settings record not found' } };
                }
                this.isLoading = false;
            })
            .catch(error => {
                this.error = error;
                this.settings = undefined;
                this.isLoading = false;
                noopLogger('Error loading settings', error);
            });
    }

    handleInputChange(event) {
        const field = event.target.name;
        const value = event.target.value;
    
        // ✅ Reassign a new object to trigger reactivity
        this.settings = {
            ...this.settings,
            [field]: value
        };
    }
    validateForm() {
        const allValid = [...this.template.querySelectorAll('lightning-input')]
            .reduce((validSoFar, inputField) => {
                inputField.reportValidity();
                return validSoFar && inputField.checkValidity();
            }, true);

        // Validate URL format for Convox URL
        const urlRegex = /^(https?:\/\/)?([\da-z.-]+)\.([a-z.]{2,6})([/\w .-]*)*\/?$/;
        if (!urlRegex.test(this.settings.ConVox_URL__c)) {
            this.showToast('Error', 'Please enter a valid URL', 'error');
            return false;
        }

        // Validate platform event receiver URL if provided
        // if (this.settings.Salesforce_Platform_Event_reciever_User__c && !urlRegex.test(this.settings.Salesforce_Platform_Event_reciever_User__c)) {
        //     this.showToast('Error', 'Please enter a valid Platform Event Receiver URL', 'error');
        //     return false;
        // }

        return allValid;
    }

    handleSubmit(event) {
        event.preventDefault();
        
        if (!this.validateForm()) {
            return;
        }

        this.isLoading = true;

        // If this is a new record, ensure we're only sending the URL
        const settingsRecord = this.recordId ? 
            { Id: this.recordId, ...this.settings } : 
            { ConVox_URL__c: this.settings.ConVox_URL__c, Salesforce_Platform_Event_reciever_User__c: this.settings.Salesforce_Platform_Event_reciever_User__c, ConvoxCCS_Access_token__c: this.settings.ConvoxCCS_Access_token__c };

        const uiFields = namespacedPayload(SETTINGS_OBJECT.objectApiName, {
            Id: this.recordId,
            Name: this.settings.Name || 'Convox Settings',
            ConVox_URL__c: this.settings.ConVox_URL__c,
            Salesforce_Platform_Event_reciever_User__c: this.settings.Salesforce_Platform_Event_reciever_User__c,
            ConvoxCCS_Access_token__c: this.settings.ConvoxCCS_Access_token__c
        }, [SETTINGS_NAME_FIELD, SETTINGS_URL_FIELD, SETTINGS_RECEIVER_FIELD, SETTINGS_TOKEN_FIELD]);
        if (!this.settings.ConvoxCCS_Access_token__c) {
            delete uiFields[SETTINGS_TOKEN_FIELD.fieldApiName];
        }

        saveSettingsRecord({ settings: settingsRecord })
            .then(() => upsertUiRecord(SETTINGS_OBJECT.objectApiName, uiFields))
            .then((savedId) => {
                if (savedId && !this.recordId) {
                    this.recordId = savedId;
                }
                this.showToast('Success', 'Settings saved. Convox API update started.', 'success');
                if (this.recordId) {
                    this.loadSettings();
                }
                this.dispatchEvent(new CustomEvent('save', { detail: { recordId: savedId || this.recordId } }));
            })
            .catch(error => {
                noopLogger('Error saving settings:', error);
                this.showToast('Error', this.extractErrorMessage(error), 'error');
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    handleCancel() {
        this.dispatchEvent(new CustomEvent('cancel'));
    }

    extractErrorMessage(error) {
        if (!error) {
            return 'Error saving settings';
        }
        const body = error.body;
        if (typeof body === 'string' && body) {
            return body;
        }
        if (Array.isArray(body) && body.length && body[0].message) {
            return body[0].message;
        }
        if (body?.message) {
            return body.message;
        }
        if (body?.pageErrors?.length && body.pageErrors[0].message) {
            return body.pageErrors[0].message;
        }
        if (error.message) {
            return error.message;
        }
        return 'Error saving settings';
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({
            title,
            message,
            variant
        }));
    }
}