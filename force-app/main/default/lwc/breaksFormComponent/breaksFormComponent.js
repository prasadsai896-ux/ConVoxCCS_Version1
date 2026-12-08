import { LightningElement, api, track, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getProcesses from '@salesforce/apex/ConvoxSetupController.getProcesses';
import isBreakNameDuplicate from '@salesforce/apex/ConvoxSetupController.isBreakNameDuplicate';
import { upsertUiRecord } from 'c/convoxNs';
import BREAK_OBJECT from '@salesforce/schema/Convox_Break__c';

import NAME_FIELD from '@salesforce/schema/Convox_Break__c.Name';
import BREAK_DESCRIPTION_FIELD from '@salesforce/schema/Convox_Break__c.Break_Description__c';
import BREAK_TIME_FIELD from '@salesforce/schema/Convox_Break__c.Break_Time__c';
import ADD_TO_PROCESS_FIELD from '@salesforce/schema/Convox_Break__c.Assign_to_process__c';
import PROCESS_FIELD from '@salesforce/schema/Convox_Break__c.Process__c';

const noopLogger = () => {};
const FIELDS = [NAME_FIELD, BREAK_DESCRIPTION_FIELD, BREAK_TIME_FIELD, ADD_TO_PROCESS_FIELD, PROCESS_FIELD];
const MAX_HOURS = 2;
const MAX_MINUTES = 0;

export default class BreaksFormComponent extends LightningElement {
    @api recordId;
    @track breakName = '';
    @track breakDescription = '';
    @track breakHour = '00';
    @track breakMinute = '00';
    @track breakTime = '00:00'; // used for saving
    @track addToProcess = true;
    @track process = '';
    @track processOptions = [];
    @track error;

    get hourOptions() {
        return Array.from({ length: 3 }, (_, i) => ({
            label: i.toString().padStart(2, '0'),
            value: i.toString().padStart(2, '0')
        }));
    }

    get minuteOptions() {
        return Array.from({ length: 60 }, (_, i) => ({
            label: i.toString().padStart(2, '0'),
            value: i.toString().padStart(2, '0')
        }));
    }

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredBreak({ error, data }) {
        if (data) {
            this.breakName = getFieldValue(data, NAME_FIELD);
            this.breakDescription = getFieldValue(data, BREAK_DESCRIPTION_FIELD);
            const savedTime = getFieldValue(data, BREAK_TIME_FIELD); // format: "HH:mm:ss.SSSZ" or "HH:mm:ss"

            if (savedTime) {
                try {
                    const [hour, minute] = savedTime.split(':');
                    this.breakHour = hour.padStart(2, '0');
                    this.breakMinute = minute.padStart(2, '0');
                    this.breakTime = `${this.breakHour}:${this.breakMinute}`;
                } catch (e) {
                    noopLogger('Error parsing break time:', e);
                    this.breakHour = '00';
                    this.breakMinute = '00';
                }
            }

            this.addToProcess = getFieldValue(data, ADD_TO_PROCESS_FIELD);
            this.process = getFieldValue(data, PROCESS_FIELD);
            this.error = undefined;
        } else if (error) {
            this.error = error;
            noopLogger('Error loading break record', error);
        }
    }

    @wire(getProcesses)
    wiredProcesses({ error, data }) {
        if (data) {
            this.processOptions = data.map(proc => ({
                label: proc.Name,
                value: proc.Id
            }));
        } else if (error) {
            this.error = error;
            noopLogger('Error fetching processes:', error);
        }
    }

    get cardTitle() {
        return this.recordId ? 'Edit Break' : 'New Break';
    }

    handleInputChange(event) {
        const field = event.target.dataset.field;
        const value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;

        if (field === 'Name') this.breakName = value;
        if (field === 'Break_Description__c') this.breakDescription = value;
        if (field === 'Add_to_Process__c') this.addToProcess = value;
        if (field === 'Process__c') this.process = value;
    }

    handleHourChange(event) {
        this.breakHour = event.detail.value;
        this.updateBreakTime();
    }

    handleMinuteChange(event) {
        this.breakMinute = event.detail.value;
        this.updateBreakTime();
    }

    updateBreakTime() {
        const hours = parseInt(this.breakHour, 10);
        const minutes = parseInt(this.breakMinute, 10);

        if (hours > MAX_HOURS || (hours === MAX_HOURS && minutes > MAX_MINUTES)) {
            this.showToast('Error', 'Break duration must be between 00:00 and 02:00', 'error');
            this.breakHour = '00';
            this.breakMinute = '00';
        }

        this.breakTime = `${this.breakHour}:${this.breakMinute}`;
    }

    async handleSave() {
        const allValid = [...this.template.querySelectorAll('lightning-input, lightning-combobox')]
            .reduce((validSoFar, inputField) => {
                inputField.reportValidity();
                return validSoFar && inputField.checkValidity();
            }, true);

        if (!allValid) {
            this.showToast('Error', 'Please fill in all required fields.', 'error');
            return;
        }

        // Check for duplicate break name
        try {
            const isDuplicate = await isBreakNameDuplicate({
                name: this.breakName,
                currentId: this.recordId
            });
            if (isDuplicate) {
                this.showToast('Error', 'Break Name already exists', 'error');
                return;
            }
        } catch (err) {
            this.showToast('Error', 'Error checking for duplicate break name: ' + (err.body && err.body.message ? err.body.message : err.message), 'error');
            return;
        }

        const fields = {};
        if (this.recordId) fields.Id = this.recordId;

        fields[NAME_FIELD.fieldApiName] = this.breakName;
        fields[BREAK_DESCRIPTION_FIELD.fieldApiName] = this.breakDescription;
        fields[BREAK_TIME_FIELD.fieldApiName] = this.breakTime + ':00.000Z'; // format to match Salesforce TIME (HH:mm:ss.SSSZ)
        fields[ADD_TO_PROCESS_FIELD.fieldApiName] = this.addToProcess;
        if (!this.recordId) {
            fields[PROCESS_FIELD.fieldApiName] = this.process;
        }

        try {
            const recordId = await upsertUiRecord(BREAK_OBJECT.objectApiName, fields);
            this.showToast('Success', this.recordId ? 'Break updated successfully!' : 'Break created successfully!', 'success');
            this.dispatchEvent(new CustomEvent('breaksaved'));
            this.dispatchEvent(new CustomEvent('save'));
        } catch (err) {
            noopLogger('Error saving record:', err);
            this.showToast('Error saving record', err.body ? err.body.message : err.message, 'error');
        }
    }

    handleCancel() {
        this.dispatchEvent(new CustomEvent('cancel'));
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}