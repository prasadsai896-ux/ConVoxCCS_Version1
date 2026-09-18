import { LightningElement, api, track, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import saveProcessRecord from '@salesforce/apex/ConvoxSetupController.saveProcessRecord';
import isProcessNameDuplicate from '@salesforce/apex/ConvoxSetupController.isProcessNameDuplicate';
import { namespacedPayload } from 'c/convoxNs';
import PROCESS_OBJECT from '@salesforce/schema/Process__c';
import NAME_FIELD from '@salesforce/schema/Process__c.Name';
import CONVOX_PROCESS_NAME_FIELD from '@salesforce/schema/Process__c.convox_Process_Name__c';
import ACTIVE_FIELD from '@salesforce/schema/Process__c.Active__c';
import PROCESS_DESCRIPTION_FIELD from '@salesforce/schema/Process__c.Process_Description__c';
import PROCESS_TYPE_FIELD from '@salesforce/schema/Process__c.Process_Type__c';
import AUTO_WRAPUP_ENABLE_FIELD from '@salesforce/schema/Process__c.Auto_Wrapup_Enable__c';
import AUTO_WRAPUP_TIME_FIELD from '@salesforce/schema/Process__c.Auto_Wrapup_Time__c';
import AUTO_MISSED_ENABLE_FIELD from '@salesforce/schema/Process__c.Auto_Missed_Enable__c';
import AUTO_MISSED_TIME_FIELD from '@salesforce/schema/Process__c.Auto_Missed_Time__c';
import AUTO_OUTBOUND_ENABLE_FIELD from '@salesforce/schema/Process__c.Auto_Outbound_Enable__c';
import AUTO_OUTBOUND_TIME_FIELD from '@salesforce/schema/Process__c.Auto_Outbound_Time__c';
import AUTO_FIRSTLOGIN_ENABLE_FIELD from '@salesforce/schema/Process__c.Auto_FirstLogin_Enable__c';
import AUTO_FIRSTLOGIN_TIME_FIELD from '@salesforce/schema/Process__c.Auto_FirstLogin_Time__c';
import CALL_LIMITS_FIELD from '@salesforce/schema/Process__c.Call_Limits__c';
import DAILY_CALL_LIMITS_FIELD from '@salesforce/schema/Process__c.Daily_Call_Limits__c';
import MONTHLY_CALL_LIMITS_FIELD from '@salesforce/schema/Process__c.Monthly_Call_Limits__c';
import REDIAL_ENABLE_FIELD from '@salesforce/schema/Process__c.Redial_Enable__c';
import CONFERENCE_ENABLE_FIELD from '@salesforce/schema/Process__c.Conference_Enable__c';
import DNC_ENABLE_FIELD from '@salesforce/schema/Process__c.DNC_Enable__c';
import NUMBER_MASKING_FIELD from '@salesforce/schema/Process__c.Number_Masking__c';
import DISPOSITION_MANDATORY_FIELD from '@salesforce/schema/Process__c.Disposition_Mandatory__c';
import COMMENTS_MANDATORY_FIELD from '@salesforce/schema/Process__c.Comments_Mandatory__c';
import CALLRECORDING_ENABLE_FIELD from '@salesforce/schema/Process__c.CallRecording_Enable__c';
import QUEUE_WISE_DIALING_FIELD from '@salesforce/schema/Process__c.Queue_Wise_Dialing__c';
import LIST_SELECTION_FIELD from '@salesforce/schema/Process__c.List_Selection__c';
import RECORDING_FILE_NAME_ORDER_FIELD from '@salesforce/schema/Process__c.RECORDING_FILE_NAME_ORDER__c';

const noopLogger = () => {};
const FIELDS = [
    NAME_FIELD, CONVOX_PROCESS_NAME_FIELD, ACTIVE_FIELD, PROCESS_DESCRIPTION_FIELD, PROCESS_TYPE_FIELD,
    AUTO_WRAPUP_ENABLE_FIELD, AUTO_WRAPUP_TIME_FIELD, AUTO_MISSED_ENABLE_FIELD,
    AUTO_MISSED_TIME_FIELD, AUTO_OUTBOUND_ENABLE_FIELD, AUTO_OUTBOUND_TIME_FIELD,
    AUTO_FIRSTLOGIN_ENABLE_FIELD, AUTO_FIRSTLOGIN_TIME_FIELD, CALL_LIMITS_FIELD,
    DAILY_CALL_LIMITS_FIELD, MONTHLY_CALL_LIMITS_FIELD, REDIAL_ENABLE_FIELD,
    CONFERENCE_ENABLE_FIELD, DNC_ENABLE_FIELD, NUMBER_MASKING_FIELD,
    DISPOSITION_MANDATORY_FIELD, COMMENTS_MANDATORY_FIELD, CALLRECORDING_ENABLE_FIELD,
    QUEUE_WISE_DIALING_FIELD, LIST_SELECTION_FIELD, RECORDING_FILE_NAME_ORDER_FIELD
];

export default class ProcessFormComponent extends LightningElement {
    @api recordId; // Input variable to hold the record ID for editing

    // Basic Process Fields
    @track processName = '';
    @track active = false;
    @track processDescription = '';
    @track processType = '';
    @track processTypeOptions = [
        // { label: 'Outbound - Predictive', value: 'outbound-predictive' },
        // { label: 'Outbound - Preview', value: 'outbound-preview' },
        // { label: 'Outbound - Progressive', value: 'outbound-progressive' },
        // { label: 'Blended - Predictive', value: 'blended-predictive' },
        // { label: 'Blended - Preview', value: 'blended-preview' },
        // { label: 'Blended - Progressive', value: 'blended-progressive' },
        { label: 'Inbound & Manual Out Dial', value: 'inbound' }
    ];

    // Auto Settings
    @track autoWrapupEnable = false;
    @track autoWrapupTime = '';
    @track autoMissedEnable = false;
    @track autoMissedTime = '';
    @track autoOutboundEnable = false;
    @track autoOutboundTime = '';
    @track autoFirstLoginEnable = false;
    @track autoFirstLoginTime = '';

    // Call Settings
    @track callLimits = false;
    @track dailyCallLimits = '';
    @track monthlyCallLimits = '';
    @track redialEnable = false;
    @track conferenceEnable = false;
    @track dncEnable = false;
    @track numberMasking = false;
    @track dispositionMandatory = false;
    @track commentsMandatory = false;
    @track callRecordingEnable = false;
    @track queueWiseDialing = false;

    // List Settings
    @track listSelection = 'Serial';
    @track listSelectionOptions = [
        { label: 'Serial', value: 'Serial' },
        { label: 'Shuffle', value: 'Shuffle' }
    ];

    // Recording Settings
    @track recordingFileNameOrder = [];
    @track recordingFileNameOrderOptions = [
        { label: 'Process Name', value: 'Process' },
        { label: 'Queue', value: 'Queue' },
        { label: 'AgentID', value: 'AgentID' },
        { label: 'Extension', value: 'Extension' },
        { label: 'CallMode', value: 'CallMode' }
    ];

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredProcess({ error, data }) {
        if (data) {
            // Set all field values from the record
            this.processName = getFieldValue(data, NAME_FIELD);
            this.active = getFieldValue(data, ACTIVE_FIELD);
            this.processDescription = getFieldValue(data, PROCESS_DESCRIPTION_FIELD);
            this.processType = getFieldValue(data, PROCESS_TYPE_FIELD);
            this.autoWrapupEnable = getFieldValue(data, AUTO_WRAPUP_ENABLE_FIELD);
            this.autoWrapupTime = getFieldValue(data, AUTO_WRAPUP_TIME_FIELD);
            this.autoMissedEnable = getFieldValue(data, AUTO_MISSED_ENABLE_FIELD);
            this.autoMissedTime = getFieldValue(data, AUTO_MISSED_TIME_FIELD);
            this.autoOutboundEnable = getFieldValue(data, AUTO_OUTBOUND_ENABLE_FIELD);
            this.autoOutboundTime = getFieldValue(data, AUTO_OUTBOUND_TIME_FIELD);
            this.autoFirstLoginEnable = getFieldValue(data, AUTO_FIRSTLOGIN_ENABLE_FIELD);
            this.autoFirstLoginTime = getFieldValue(data, AUTO_FIRSTLOGIN_TIME_FIELD);
            this.callLimits = getFieldValue(data, CALL_LIMITS_FIELD);
            this.dailyCallLimits = getFieldValue(data, DAILY_CALL_LIMITS_FIELD);
            this.monthlyCallLimits = getFieldValue(data, MONTHLY_CALL_LIMITS_FIELD);
            this.redialEnable = getFieldValue(data, REDIAL_ENABLE_FIELD);
            this.conferenceEnable = getFieldValue(data, CONFERENCE_ENABLE_FIELD);
            this.dncEnable = getFieldValue(data, DNC_ENABLE_FIELD);
            this.numberMasking = getFieldValue(data, NUMBER_MASKING_FIELD);
            this.dispositionMandatory = getFieldValue(data, DISPOSITION_MANDATORY_FIELD);
            this.commentsMandatory = getFieldValue(data, COMMENTS_MANDATORY_FIELD);
            this.callRecordingEnable = getFieldValue(data, CALLRECORDING_ENABLE_FIELD);
            this.queueWiseDialing = getFieldValue(data, QUEUE_WISE_DIALING_FIELD);
            this.listSelection = getFieldValue(data, LIST_SELECTION_FIELD);
            
            // Handle recording file name order (semicolon-separated string to array)
            const recordingFileNameOrderStr = getFieldValue(data, RECORDING_FILE_NAME_ORDER_FIELD);
            this.recordingFileNameOrder = recordingFileNameOrderStr ? recordingFileNameOrderStr.split(';') : [];
            
            this.error = undefined;
        } else if (error) {
            this.error = error;
            noopLogger('Error loading process record', error);
            // Reset all fields to default values
            this.resetFields();
        }
    }

    get cardTitle() {
        return this.recordId ? 'Edit Process' : 'New Process';
    }

    get isEditMode() {
        return !!this.recordId;
    }

    handleInputChange(event) {
        const { name, value, checked } = event.target;
        const inputField = event.target;
        
        // Handle checkbox fields
        if (name === 'active' ||
            name === 'autoWrapupEnable' ||
            name === 'autoMissedEnable' ||
            name === 'autoOutboundEnable' ||
            name === 'autoFirstLoginEnable' ||
            name === 'callLimits' ||
            name === 'redialEnable' ||
            name === 'conferenceEnable' ||
            name === 'dncEnable' ||
            name === 'numberMasking' ||
            name === 'dispositionMandatory' ||
            name === 'commentsMandatory' ||
            name === 'callRecordingEnable' ||
            name === 'queueWiseDialing') {
            this[name] = checked;
        } else {
            if (name === 'processName') {
                if (this.validateProcessName(value)) {
                    inputField.setCustomValidity(''); // Clear any existing error
                    this[name] = value;
                } else {
                    inputField.setCustomValidity('Process name must be 4-30 characters long and can only contain letters, numbers, and underscores.');
                    inputField.reportValidity();
                    return;
                }
            } else if (name === 'processDescription') {
                if (value.length <= 255) {
                    inputField.setCustomValidity(''); // Clear any existing error
                    this[name] = value;
                } else {
                    inputField.setCustomValidity('Process Description cannot exceed 255 characters');
                    inputField.reportValidity();
                    // Show toast message
                    const toastEvent = new ShowToastEvent({
                        title: 'Error',
                        message: 'Process Description cannot exceed 255 characters',
                        variant: 'error',
                    });
                    this.dispatchEvent(toastEvent);
                    return;
                }
            } else if (['autoWrapupTime', 'autoMissedTime', 'autoOutboundTime', 'autoFirstLoginTime'].includes(name)) {
                if (this.validateTimeRange(value)) {
                    inputField.setCustomValidity(''); // Clear any existing error
                    this[name] = value;
                } else {
                    inputField.setCustomValidity('Time must be between 10 and 600 seconds.');
                    inputField.reportValidity();
                    return;
                }
            } else if (name === 'dailyCallLimits') {
                if (this.validateDailyCallLimits(value)) {
                    inputField.setCustomValidity(''); // Clear any existing error
                    this[name] = value;
                } else {
                    inputField.setCustomValidity('Daily call limits must be between 1 and 10.');
                    inputField.reportValidity();
                    return;
                }
            } else if (name === 'monthlyCallLimits') {
                if (this.validateMonthlyCallLimits(value)) {
                    inputField.setCustomValidity(''); // Clear any existing error
                    this[name] = value;
                } else {
                    inputField.setCustomValidity('Monthly call limits must be between 1 and 50.');
                    inputField.reportValidity();
                    return;
                }
            } else {
                this[name] = value;
            }
        }
    }

    validateProcessName(name) {
        const regex = /^[a-zA-Z0-9_]{4,30}$/;
        return regex.test(name);
    }

    validateTimeRange(value) {
        const num = parseInt(value, 10);
        return !isNaN(num) && num >= 10 && num <= 600;
    }

    validateDailyCallLimits(value) {
        const num = parseInt(value, 10);
        return !isNaN(num) && num >= 1 && num <= 10;
    }

    validateMonthlyCallLimits(value) {
        const num = parseInt(value, 10);
        return !isNaN(num) && num >= 1 && num <= 50;
    }

    resetFields() {
        this.processName = '';
        this.active = false;
        this.processDescription = '';
        this.processType = '';
        this.autoWrapupEnable = false;
        this.autoWrapupTime = '';
        this.autoMissedEnable = false;
        this.autoMissedTime = '';
        this.autoOutboundEnable = false;
        this.autoOutboundTime = '';
        this.autoFirstLoginEnable = false;
        this.autoFirstLoginTime = '';
        this.callLimits = false;
        this.dailyCallLimits = '';
        this.monthlyCallLimits = '';
        this.redialEnable = false;
        this.conferenceEnable = false;
        this.dncEnable = false;
        this.numberMasking = false;
        this.dispositionMandatory = false;
        this.commentsMandatory = false;
        this.callRecordingEnable = false;
        this.queueWiseDialing = false;
        this.listSelection = '';
        this.recordingFileNameOrder = [];
    }

    async handleSave() {
        // Validate required fields
        const allValid = [...this.template.querySelectorAll('lightning-input, lightning-textarea, lightning-combobox, lightning-dual-listbox')]
            .reduce((validSoFar, inputField) => {
                inputField.reportValidity();
                return validSoFar && inputField.checkValidity();
            }, true);

        if (!allValid) {
            return;
        }
        // Check for duplicate process name
        try {
            const isDuplicate = await isProcessNameDuplicate({
                name: this.processName,
                currentId: this.recordId
            });
            if (isDuplicate) {
                const toastEvent = new ShowToastEvent({
                    title: 'Error',
                    message: 'Process Name already exists',
                    variant: 'error',
                });
                this.dispatchEvent(toastEvent);
                return;
            }
        } catch (err) {
            const toastEvent = new ShowToastEvent({
                title: 'Error',
                message: 'Error checking for duplicate process name: ' + (err.body && err.body.message ? err.body.message : err.message),
                variant: 'error',
            });
            this.dispatchEvent(toastEvent);
            return;
        }
        // Create the process record object
        const processData = namespacedPayload(PROCESS_OBJECT.objectApiName, {
            Id: this.recordId,
            Name: this.processName,
            convox_Process_Name__c: this.processName,
            Active__c: this.active,
            Process_Description__c: this.processDescription,
            Process_Type__c: this.processType,
            Auto_Wrapup_Enable__c: this.autoWrapupEnable,
            Auto_Wrapup_Time__c: this.autoWrapupTime ? parseInt(this.autoWrapupTime, 10) : null,
            Auto_Missed_Enable__c: this.autoMissedEnable,
            Auto_Missed_Time__c: this.autoMissedTime ? parseInt(this.autoMissedTime, 10) : null,
            Auto_Outbound_Enable__c: this.autoOutboundEnable,
            Auto_Outbound_Time__c: this.autoOutboundTime ? parseInt(this.autoOutboundTime, 10) : null,
            Auto_FirstLogin_Enable__c: this.autoFirstLoginEnable,
            Auto_FirstLogin_Time__c: this.autoFirstLoginTime ? parseInt(this.autoFirstLoginTime, 10) : null,
            Call_Limits__c: this.callLimits,
            Daily_Call_Limits__c: this.dailyCallLimits ? parseInt(this.dailyCallLimits, 10) : null,
            Monthly_Call_Limits__c: this.monthlyCallLimits ? parseInt(this.monthlyCallLimits, 10) : null,
            Redial_Enable__c: this.redialEnable,
            Conference_Enable__c: this.conferenceEnable,
            DNC_Enable__c: this.dncEnable,
            Number_Masking__c: this.numberMasking,
            Disposition_Mandatory__c: this.dispositionMandatory,
            Comments_Mandatory__c: this.commentsMandatory,
            CallRecording_Enable__c: this.callRecordingEnable,
            Queue_Wise_Dialing__c: this.queueWiseDialing,
            List_Selection__c: this.listSelection,
            RECORDING_FILE_NAME_ORDER__c: this.recordingFileNameOrder.join(';')
        }, FIELDS);

        try {
            const recordId = await saveProcessRecord({ processRecord: processData });
            noopLogger('Process record saved with Id:', recordId);

            const toastEvent = new ShowToastEvent({
                title: 'Success',
                message: this.recordId ? 'Process updated successfully!' : 'Process created successfully!',
                variant: 'success',
            });
            this.dispatchEvent(toastEvent);

            // Dispatch event to notify parent component
            this.dispatchEvent(new CustomEvent('save'));

        } catch (err) {
            noopLogger('Error saving process record:', err);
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