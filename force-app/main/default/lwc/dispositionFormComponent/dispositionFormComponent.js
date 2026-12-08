import { LightningElement, api, track, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import checkDispositionUniqueness from '@salesforce/apex/ConvoxSetupController.checkDispositionUniqueness';
import getProcesses from '@salesforce/apex/ConvoxSetupController.getProcesses';

import DISPOSITION_CODE_FIELD from '@salesforce/schema/Convox_Disposition__c.Disposition_Code__c';
import NAME_FIELD from '@salesforce/schema/Convox_Disposition__c.Name';
import IS_ACTIVE_FIELD from '@salesforce/schema/Convox_Disposition__c.Active__c';
import ADD_TO_PROCESS_FIELD from '@salesforce/schema/Convox_Disposition__c.Add_to_Process__c';
import PROCESS_FIELD from '@salesforce/schema/Convox_Disposition__c.Process__c';
import DISPOSITION_OBJECT from '@salesforce/schema/Convox_Disposition__c';
import { namespacedPayload, upsertUiRecord } from 'c/convoxNs';

const noopLogger = () => {};
const FIELDS = [DISPOSITION_CODE_FIELD, NAME_FIELD, IS_ACTIVE_FIELD, ADD_TO_PROCESS_FIELD, PROCESS_FIELD];

export default class DispositionFormComponent extends LightningElement {
    @api recordId; // Input variable to hold the record ID for editing
    @track dispositionCode = '';
    @track dispositionName = '';
    @track isActive = true;
    @track addToProcess = true;
    @track process = '';
    @track processOptions = [];
    @track error;

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredDisposition({ error, data }) {
        if (data) {
            this.dispositionCode = getFieldValue(data, DISPOSITION_CODE_FIELD);
            this.dispositionName = getFieldValue(data, NAME_FIELD);
            this.isActive = getFieldValue(data, IS_ACTIVE_FIELD);
            this.addToProcess = getFieldValue(data, ADD_TO_PROCESS_FIELD);
            this.process = getFieldValue(data, PROCESS_FIELD);
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.dispositionCode = '';
            this.dispositionName = '';
            this.isActive = true;
            this.addToProcess = true;
            this.process = '';
            noopLogger('Error loading disposition record', error);
        }
    }

    @wire(getProcesses)
    wiredProcesses({ error, data }) {
        if (data) {
            this.processOptions = data.map(process => ({
                label: process.Name,
                value: process.Id
            }));
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.processOptions = [];
            noopLogger('Error fetching processes:', error);
        }
    }

    get cardTitle() {
        return this.recordId ? 'Edit Disposition' : 'New Disposition';
    }

    get isEditMode() {
        return !!this.recordId;
    }

    handleInputChange(event) {
        const fieldApiName = event.target.dataset.field;
        const value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;
        const inputField = event.target;

        // Apply validations
        if (fieldApiName === 'Disposition_Code__c') {
            const dispositionCodeRegex = /^[a-zA-Z0-9]{1,50}$/;
            if (!dispositionCodeRegex.test(value)) {
                inputField.setCustomValidity('Disposition Code must be alphanumeric and cannot exceed 50 characters');
                inputField.reportValidity();
                return;
            }
        } else if (fieldApiName === 'Name') {
            const dispositionNameRegex = /^[a-zA-Z0-9 ]{1,50}$/;
            if (!dispositionNameRegex.test(value)) {
                inputField.setCustomValidity('Disposition Name must be alphanumeric with spaces and cannot exceed 50 characters');
                inputField.reportValidity();
                return;
            }
        }

        // Clear any existing error
        inputField.setCustomValidity('');

        // Map field API names to component property names
        const fieldMap = {
            'Disposition_Code__c': 'dispositionCode',
            'Name': 'dispositionName',
            'Active__c': 'isActive',
            'Add_to_Process__c': 'addToProcess',
            'Process__c': 'process'
        };

        const propertyName = fieldMap[fieldApiName];
        if (propertyName) {
            this[propertyName] = value;
        }
    }

    async handleSave() {
        // Validate required fields and patterns
        const allValid = [...this.template.querySelectorAll('lightning-input, lightning-combobox')]
            .reduce((validSoFar, inputField) => {
                inputField.reportValidity();
                return validSoFar && inputField.checkValidity();
            }, true);

        // Additional validation checks
        const dispositionCodeRegex = /^[a-zA-Z0-9]{1,50}$/;
        const dispositionNameRegex = /^[a-zA-Z0-9 ]{1,50}$/;

        const validations = [
            { isValid: dispositionCodeRegex.test(this.dispositionCode), message: 'Disposition Code must be alphanumeric and cannot exceed 50 characters' },
            { isValid: dispositionNameRegex.test(this.dispositionName), message: 'Disposition Name must be alphanumeric with spaces and cannot exceed 50 characters' }
        ];

        const validationFailed = validations.find(v => !v.isValid);
        if (validationFailed) {
            const toastEvent = new ShowToastEvent({
                title: 'Validation Error',
                message: validationFailed.message,
                variant: 'error',
            });
            this.dispatchEvent(toastEvent);
            return;
        }

        if (!allValid) {
            const toastEvent = new ShowToastEvent({
                title: 'Error',
                message: 'Please fill in all required fields correctly.',
                variant: 'error',
            });
            this.dispatchEvent(toastEvent);
            return;
        }

        // Check for duplicate disposition name/code
        try {
            const duplicateMsg = await checkDispositionUniqueness({
                name: this.dispositionName,
                code: this.dispositionCode,
                currentId: this.recordId
            });
            if (duplicateMsg) {
                const toastEvent = new ShowToastEvent({
                    title: 'Error',
                    message: duplicateMsg,
                    variant: 'error',
                });
                this.dispatchEvent(toastEvent);
                return;
            }
        } catch (err) {
            const toastEvent = new ShowToastEvent({
                title: 'Error',
                message: 'Error checking for duplicate disposition: ' + (err.body && err.body.message ? err.body.message : err.message),
                variant: 'error',
            });
            this.dispatchEvent(toastEvent);
            return;
        }

        const fields = namespacedPayload(DISPOSITION_OBJECT.objectApiName, {
            Id: this.recordId,
            Disposition_Code__c: this.dispositionCode,
            Name: this.dispositionName,
            Active__c: this.isActive,
            Add_to_Process__c: this.addToProcess,
            Process__c: this.process
        }, FIELDS);
        if (this.recordId) {
            delete fields.Process__c;
            delete fields[PROCESS_FIELD.fieldApiName];
        }

        try {
            const recordId = await upsertUiRecord(DISPOSITION_OBJECT.objectApiName, fields);
            noopLogger('Disposition saved with Id:', recordId);

            const toastEvent = new ShowToastEvent({
                title: 'Success',
                message: this.recordId ? 'Disposition updated successfully!' : 'Disposition created successfully!',
                variant: 'success',
            });
            this.dispatchEvent(toastEvent);

            this.dispatchEvent(new CustomEvent('dispositionsaved'));
            this.dispatchEvent(new CustomEvent('save'));

        } catch (err) {
            noopLogger('Error saving disposition record:', err);

            const toastEvent = new ShowToastEvent({
                title: 'Error saving record',
                message: err.body ? err.body.message : err.message,
                variant: 'error',
            });
            this.dispatchEvent(toastEvent);
        }
    }

    handleCancel() {
        this.dispatchEvent(new CustomEvent('cancel'));
    }
}