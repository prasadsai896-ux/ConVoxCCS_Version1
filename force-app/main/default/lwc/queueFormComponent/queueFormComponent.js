import { LightningElement, api, track, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getProcesses from '@salesforce/apex/ConvoxSetupController.getProcesses';
import getQueuesByProcess from '@salesforce/apex/ConvoxSetupController.getQueuesByProcess';
import isQueueNameDuplicate from '@salesforce/apex/ConvoxSetupController.isQueueNameDuplicate';
import { namespacedPayload, upsertUiRecord } from 'c/convoxNs';

import QUEUE_OBJECT from '@salesforce/schema/Convox_Queue__c';
import NAME_FIELD from '@salesforce/schema/Convox_Queue__c.Name';
import QUEUE_TYPE_FIELD from '@salesforce/schema/Convox_Queue__c.Queue_Type__c';
import QUEUE_LENGTH_FIELD from '@salesforce/schema/Convox_Queue__c.Queue_Length__c';
import QUEUE_DROP_TIME_FIELD from '@salesforce/schema/Convox_Queue__c.Queue_Drop_Time__c';
import QUEUE_DROP_ACTION_FIELD from '@salesforce/schema/Convox_Queue__c.Queue_Drop_Action__c';
import QUEUE_DROP_VALUE_FIELD from '@salesforce/schema/Convox_Queue__c.Queue_Drop_Value__c';
import QUEUE_OVERFLOW_FIELD from '@salesforce/schema/Convox_Queue__c.Queue_Overflow__c';
import WAITING_MESSAGE_FIELD from '@salesforce/schema/Convox_Queue__c.Waiting_Message__c';
import PLAY_HOLD_DURATION_FIELD from '@salesforce/schema/Convox_Queue__c.Play_Hold_Duration__c';
import PLAYBACK_FREQUENCY_FIELD from '@salesforce/schema/Convox_Queue__c.PlayBack_Frequency__c';
import PLAY_QUEUE_NO_FIELD from '@salesforce/schema/Convox_Queue__c.Play_Queue_No__c';
import GREETING_FILE_FIELD from '@salesforce/schema/Convox_Queue__c.Greeting_File__c';
import ADD_TO_PROCESS_FIELD from '@salesforce/schema/Convox_Queue__c.Add_to_Process__c';
import PROCESS_FIELD from '@salesforce/schema/Convox_Queue__c.Process__c';

const noopLogger = () => {};
const FIELDS = [NAME_FIELD, QUEUE_TYPE_FIELD, QUEUE_LENGTH_FIELD, QUEUE_DROP_TIME_FIELD, QUEUE_DROP_ACTION_FIELD, QUEUE_DROP_VALUE_FIELD, QUEUE_OVERFLOW_FIELD, WAITING_MESSAGE_FIELD, PLAY_HOLD_DURATION_FIELD, PLAYBACK_FREQUENCY_FIELD, PLAY_QUEUE_NO_FIELD, GREETING_FILE_FIELD, ADD_TO_PROCESS_FIELD, PROCESS_FIELD];

export default class QueueFormComponent extends LightningElement {
    @api recordId; // Input variable to hold the record ID for editing
    @track queueName = '';
    @track queueType = '';
    @track queueLength = '';
    @track queueDropTime = '';
    @track queueDropAction = '';
    @track queueDropValue = '';
    @track queueOverflow = '';
    @track waitingMessage = '';
    @track playHoldDuration = '';
    @track playBackFrequency = '';
    @track playQueueNo = '';
    @track greetingFile = '';
    @track addToProcess = true;
    @track process = '';
    @track processOptions = [];
    @track error;
    @track queueOverflowOptions = [];
    @track selectedProcessId = '';

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredQueue({ error, data }) {
        if (data) {
            this.queueName = getFieldValue(data, NAME_FIELD);
            this.queueType = getFieldValue(data, QUEUE_TYPE_FIELD);
            this.queueLength = getFieldValue(data, QUEUE_LENGTH_FIELD);
            this.queueDropTime = getFieldValue(data, QUEUE_DROP_TIME_FIELD);
            this.queueDropAction = getFieldValue(data, QUEUE_DROP_ACTION_FIELD);
            this.queueDropValue = getFieldValue(data, QUEUE_DROP_VALUE_FIELD);
            this.queueOverflow = getFieldValue(data, QUEUE_OVERFLOW_FIELD);
            this.waitingMessage = getFieldValue(data, WAITING_MESSAGE_FIELD);
            this.playHoldDuration = getFieldValue(data, PLAY_HOLD_DURATION_FIELD);
            this.playBackFrequency = getFieldValue(data, PLAYBACK_FREQUENCY_FIELD);
            this.playQueueNo = getFieldValue(data, PLAY_QUEUE_NO_FIELD);
            this.greetingFile = getFieldValue(data, GREETING_FILE_FIELD);
            this.addToProcess = getFieldValue(data, ADD_TO_PROCESS_FIELD);
            this.process = getFieldValue(data, PROCESS_FIELD);
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.queueName = '';
            this.queueType = '';
            this.queueLength = '';
            this.queueDropTime = '';
            this.queueDropAction = '';
            this.queueDropValue = '';
            this.queueOverflow = '';
            this.waitingMessage = '';
            this.playHoldDuration = '';
            this.playBackFrequency = '';
            this.playQueueNo = '';
            this.greetingFile = '';
            this.addToProcess = true;
            this.process = '';
            noopLogger('Error loading queue record', error);
        }
    }

     @wire(getProcesses)
    wiredProcesses({ error, data }) {
        if (data) {
            this.processOptions = data.map(process => ({
                label: process.Name,
                value: process.Id  // Keep the Id as value for lookup field
            }));
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.processOptions = [];
            noopLogger('Error fetching processes:', error);
        }
    }

    get cardTitle() {
        return this.recordId ? 'Edit Queue' : 'New Queue';
    }

    get isQueueOverflowDisabled() {
        return !this.selectedProcessId;
    }

    // Picklist Options (TODO: Fetch dynamically if needed)
     get queueTypeOptions() {
        return [
            { label: 'Executive', value: 'executive' },
            { label: 'Verifier', value: 'verifier' }
        ];
    }

    get queueDropActionOptions() {
        return [
            { label: 'Play', value: 'play' },
            { label: 'Voicemail', value: 'voicemail' },
            { label: 'Call Forward', value: 'callforward' },
            { label: 'Extension', value: 'extension' },
            { label: 'IP', value: 'ip' },
            { label: 'Queue', value: 'queue' }
        ];
    }

    get queueDropValueOptions() {
        return [
            { label: 'SupportQ', value: 'SupportQ' },
            { label: 'SalesQ', value: 'SalesQ' },
            { label: 'QueueID', value: 'QueueID' },
            { label: 'AverageTime', value: 'AverageTime' },
            { label: 'Silence', value: 'Silence' },
            { label: 'Welcome', value: 'Welcome' }
        ];
    }

    get waitingMessageOptions() {
        return [
            { label: 'SupportQ', value: 'SupportQ' },
            { label: 'SalesQ', value: 'SalesQ' },
            { label: 'QueueID', value: 'QueueID' },
            { label: 'AverageTime', value: 'AverageTime' },
            { label: 'Silence', value: 'Silence' },
            { label: 'Welcome', value: 'Welcome' }
        ];
    }

    get playHoldDurationOptions() {
        return [
            { label: 'SupportQ', value: 'SupportQ' },
            { label: 'SalesQ', value: 'SalesQ' },
            { label: 'QueueID', value: 'QueueID' },
            { label: 'AverageTime', value: 'AverageTime' },
            { label: 'Silence', value: 'Silence' },
            { label: 'Welcome', value: 'Welcome' }
        ];
    }

    get playQueueNoOptions() {
        return [
            { label: 'SupportQ', value: 'SupportQ' },
            { label: 'SalesQ', value: 'SalesQ' },
            { label: 'QueueID', value: 'QueueID' },
            { label: 'AverageTime', value: 'AverageTime' },
            { label: 'Silence', value: 'Silence' },
            { label: 'Welcome', value: 'Welcome' }
        ];
    }

    get greetingFileOptions() {
        return [
            { label: 'SupportQ', value: 'SupportQ' },
            { label: 'SalesQ', value: 'SalesQ' },
            { label: 'QueueID', value: 'QueueID' },
            { label: 'AverageTime', value: 'AverageTime' },
            { label: 'Silence', value: 'Silence' },
            { label: 'Welcome', value: 'Welcome' }
        ];
    }

    handleInputChange(event) {
        const fieldApiName = event.target.dataset.field;
        const value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;

        // Handle process change to update queue overflow options
        if (fieldApiName === 'Process__c') {
            this.selectedProcessId = value;
            this.loadQueueOverflowOptions(value);
        }

        // Apply validations
        let isValid = true;
        let errorMessage = '';

        switch(fieldApiName) {
            case 'Name':
                const queueNameRegex = /^[a-zA-Z0-9_]{4,30}$/;
                if (!queueNameRegex.test(value)) {
                    isValid = false;
                    errorMessage = 'Queue Name must be 4-30 characters long and contain only letters, numbers, and underscores';
                }
                break;
            case 'Queue_Length__c':
                const queueLength = parseInt(value, 10);
                if (isNaN(queueLength) || queueLength < 1 || queueLength > 128) {
                    isValid = false;
                    errorMessage = 'Queue Length must be between 1 and 128';
                }
                break;
            case 'Queue_Drop_Time__c':
                const queueDropTime = parseInt(value, 10);
                if (isNaN(queueDropTime) || queueDropTime < 1 || queueDropTime > 999) {
                    isValid = false;
                    errorMessage = 'Queue Drop Time must be between 1 and 999';
                }
                break;
            case 'PlayBack_Frequency__c':
                const playBackFrequency = parseInt(value, 10);
                if (isNaN(playBackFrequency) || playBackFrequency < 1 || playBackFrequency > 99) {
                    isValid = false;
                    errorMessage = 'PlayBack Frequency must be between 1 and 99';
                }
                break;
        }

        if (!isValid) {
            event.target.setCustomValidity(errorMessage);
        } else {
            event.target.setCustomValidity('');
        }
        event.target.reportValidity();

        // Map field API names to component property names
        const fieldMap = {
            'Name': 'queueName',
            'Queue_Type__c': 'queueType',
            'Queue_Length__c': 'queueLength',
            'Queue_Drop_Time__c': 'queueDropTime',
            'Queue_Drop_Action__c': 'queueDropAction',
            'Queue_Drop_Value__c': 'queueDropValue',
            'Queue_Overflow__c': 'queueOverflow',
            'Waiting_Message__c': 'waitingMessage',
            'Play_Hold_Duration__c': 'playHoldDuration',
            'PlayBack_Frequency__c': 'playBackFrequency',
            'Play_Queue_No__c': 'playQueueNo',
            'Greeting_File__c': 'greetingFile',
            'Add_to_Process__c': 'addToProcess',
            'Process__c': 'process'
        };

        const propertyName = fieldMap[fieldApiName];
        if (propertyName) {
            this[propertyName] = value;
        }
    }

    async loadQueueOverflowOptions(processId) {
        if (!processId) {
            this.queueOverflowOptions = [];
            return;
        }

        try {
            const queues = await getQueuesByProcess({ processId: processId });
            // Filter out the current queue if in edit mode
            const filteredQueues = this.recordId 
                ? queues.filter(queue => queue.Id !== this.recordId)
                : queues;
            
            this.queueOverflowOptions = filteredQueues.map(queue => ({
                label: queue.Name,
                value: queue.Name
            }));
        } catch (err) {
            noopLogger('Error loading queue overflow options:', err);
            this.queueOverflowOptions = [];
        }
    }

    async handleSave() {
        // Validate all fields
        const allValid = [...this.template.querySelectorAll('lightning-input, lightning-combobox')]
            .reduce((validSoFar, inputField) => {
                inputField.reportValidity();
                return validSoFar && inputField.checkValidity();
            }, true);

        // Additional validation checks
        const queueNameRegex = /^[a-zA-Z0-9_]{4,30}$/;
        const queueLength = parseInt(this.queueLength, 10);
        const queueDropTime = parseInt(this.queueDropTime, 10);
        const playBackFrequency = parseInt(this.playBackFrequency, 10);

        const validations = [
            { isValid: queueNameRegex.test(this.queueName), message: 'Queue Name must be 4-30 characters long and contain only letters, numbers, and underscores' },
            { isValid: !isNaN(queueLength) && queueLength >= 1 && queueLength <= 128, message: 'Queue Length must be between 1 and 128' },
            { isValid: !isNaN(queueDropTime) && queueDropTime >= 1 && queueDropTime <= 999, message: 'Queue Drop Time must be between 1 and 999' },
            { isValid: !isNaN(playBackFrequency) && playBackFrequency >= 1 && playBackFrequency <= 99, message: 'PlayBack Frequency must be between 1 and 99' }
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

        // Check for duplicate queue name
        try {
            const isDuplicate = await isQueueNameDuplicate({
                name: this.queueName,
                currentId: this.recordId
            });
            if (isDuplicate) {
                const toastEvent = new ShowToastEvent({
                    title: 'Error',
                    message: 'Queue Name already exists',
                    variant: 'error',
                });
                this.dispatchEvent(toastEvent);
                return;
            }
        } catch (err) {
            const toastEvent = new ShowToastEvent({
                title: 'Error',
                message: 'Error checking for duplicate queue name: ' + (err.body && err.body.message ? err.body.message : err.message),
                variant: 'error',
            });
            this.dispatchEvent(toastEvent);
            return;
        }

        const fields = namespacedPayload(QUEUE_OBJECT.objectApiName, {
            Id: this.recordId,
            Name: this.queueName,
            Queue_Type__c: this.queueType,
            Queue_Length__c: queueLength,
            Queue_Drop_Time__c: queueDropTime,
            Queue_Drop_Action__c: this.queueDropAction,
            Queue_Drop_Value__c: this.queueDropValue,
            Queue_Overflow__c: this.queueOverflow,
            Waiting_Message__c: this.waitingMessage,
            Play_Hold_Duration__c: this.playHoldDuration,
            PlayBack_Frequency__c: this.playBackFrequency,
            Play_Queue_No__c: this.playQueueNo,
            Greeting_File__c: this.greetingFile,
            Add_to_Process__c: this.addToProcess,
            Process__c: this.process
        }, FIELDS);
        if (this.recordId) {
            delete fields.Process__c;
            delete fields[PROCESS_FIELD.fieldApiName];
        }

        try {
            const recordId = await upsertUiRecord(QUEUE_OBJECT.objectApiName, fields);
            noopLogger('Queue saved with Id:', recordId);

            const toastEvent = new ShowToastEvent({
                title: 'Success',
                message: this.recordId ? 'Queue updated successfully!' : 'Queue created successfully!',
                variant: 'success',
            });
            this.dispatchEvent(toastEvent);

            this.dispatchEvent(new CustomEvent('queuesaved'));
            this.dispatchEvent(new CustomEvent('save'));

        } catch (err) {
            noopLogger('Error saving queue record:', err);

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