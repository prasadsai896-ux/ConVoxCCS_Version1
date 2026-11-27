import { LightningElement, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import saveProcessJson from '@salesforce/apex/ConvoxSetupController.saveProcessJson';

const noopLogger = () => {};
export default class ProcessCreateComponent extends LightningElement {
    @track showProcessFields = false;

    get toggleIconName() {
        return this.showProcessFields ? 'utility:chevrondown' : 'utility:chevronright';
    }

    // Basic Process Fields
    @track processName = '';
    @track active = false;
    @track processDescription = '';
    @track processType = '';
    @track processTypeOptions = [
        { label: 'Outbound - Predictive', value: 'outbound-predictive' },
        { label: 'Outbound - Preview', value: 'outbound-preview' },
        { label: 'Outbound - Progressive', value: 'outbound-progressive' },
        { label: 'Blended - Predictive', value: 'blended-predictive' },
        { label: 'Blended - Preview', value: 'blended-preview' },
        { label: 'Blended - Progressive', value: 'blended-progressive' },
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
    @track listSelection = '';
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

    toggleProcessFields() {
        this.showProcessFields = !this.showProcessFields;
    }

    handleInputChange(event) {
        const { name, value, checked } = event.target;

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
            this[name] = value;
        }
    }

    async handleSave() {
        // Validate required fields
        const allValid = [...this.template.querySelectorAll('lightning-input, lightning-textarea, lightning-combobox, lightning-dual-listbox')]
            .reduce((validSoFar, inputField) => {
                inputField.reportValidity();
                return validSoFar && inputField.checkValidity();
            }, true);

        if (allValid) {
            // Create the process record object
            const processData = {
                // SObject type is required for Apex method input
                sobjectType: 'Process__c',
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
            };

            try {
                const recordId = await saveProcessJson({ payload: JSON.stringify(processData) });
                noopLogger('Process record saved with Id:', recordId);

                // Show success toast notification
                const toastEvent = new ShowToastEvent({
                    title: 'Success',
                    message: 'Process record saved successfully!',
                    variant: 'success',
                });
                this.dispatchEvent(toastEvent);

                // Optionally reset fields or navigate away
                // this.resetFields();

            } catch (err) {
                noopLogger('Error saving process record:', err);

                // Show error toast notification
                const toastEvent = new ShowToastEvent({
                    title: 'Error saving record',
                    message: err.body.message,
                    variant: 'error',
                });
                this.dispatchEvent(toastEvent);
            }
        }
    }
}