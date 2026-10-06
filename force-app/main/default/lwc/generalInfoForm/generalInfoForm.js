import { LightningElement ,api,track} from 'lwc';
import holdIcon from '@salesforce/resourceUrl/hold_call';
import muteIcon from '@salesforce/resourceUrl/mute_img';
import conferenceIcon from '@salesforce/resourceUrl/conference_img';
import holdCall from '@salesforce/apex/CallControlHandler.holdCall';
import muteCall from '@salesforce/apex/CallControlHandler.muteCall';
import unholdCall from '@salesforce/apex/CallControlHandler.unholdCall';
import unmuteCall from '@salesforce/apex/CallControlHandler.unmuteCall';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { parseApiResponse, stripNs, localField, patchSession } from 'c/convoxNs';

const noopLogger = () => {};
export default class GeneralInfoForm extends LightningElement {


    _processSettings;
    _userSettings;
    _dispositions = [];
    _breakOptions = [];
    _callHitReferenceNo;
    _activeCallNumber;
    _holdFlag;
    _muteFlag;
    _callMode;
    _agentStatus = '';


    
    

    // Reactive UI flags
    @track showConferenceButton = false;
    @track enableFollowup = false;
    @track enableHotTransfer = false;

    @track dispositionOptions = [];
    @track onCallBreakOptions = [];
    @track activeCallNumber = '';
    @track callHitReferenceNo = '';

    @track isOnHold = false;
    @track isMuted = false;

    @track callMode;
    @track _agentStatus = '';
    @track showControls = false;

    // API props with setters
    @api
    set processSettings(value) {
        this._processSettings = stripNs(value);
        this.updateSettingsFlags();
    }
    get processSettings() {
        return this._processSettings;
    }

    @api
    set userSettings(value) {
        this._userSettings = stripNs(value);
        this.updateSettingsFlags();
    }
    get userSettings() {
        return this._userSettings;
    }

    @api
    set dispositions(value) {
        this._dispositions = stripNs(value) || [];
        this.prepareDispositionOptions();
    }
    get dispositions() {
        return this._dispositions;
    }

    @api
    set breakOptions(value) {
        this._breakOptions = stripNs(value) || [];
        this.prepareBreakOptions();
    }
    get breakOptions() {
        return this._breakOptions;
    }
    @api
    set callHitReferenceNo(value) {
        this._callHitReferenceNo = value;
    }
    get callHitReferenceNo() {
        return this._callHitReferenceNo;
    }
    @api
    set activeCallNumber(value) {
        this._activeCallNumber = value;
    }
    get activeCallNumber() {
        return this._activeCallNumber;
    }


    @api 
    set holdFlag(value) {
        noopLogger('Setting holdFlag:', value);
        this._holdFlag = value;
        this.isOnHold = value === true || value === 'true';
        noopLogger('Updated isOnHold:', this.isOnHold);
    }
    get holdFlag() {
        return this._holdFlag;
    }
    @api 
    set muteFlag(value) {
        noopLogger('Setting muteFlag:', value);
        this._muteFlag = value;
        this.isMuted = value === true || value === 'true';
        noopLogger('Updated isMuted:', this.isMuted);
    }
    get muteFlag() {
        return this._muteFlag;
    }
    @api
    set callMode(value)
    {
        this._callMode = value;
    }
    get callMode() {
        return this._callMode;
    }

    @api
    set agentStatus(value) {
        noopLogger('Setting agent status:', value);
        this._agentStatus = value;
        this.updateControlVisibility();
    }
    get agentStatus() {
        return this._agentStatus;
    }

    updateSettingsFlags() {
        this.showConferenceButton = this._processSettings?.Conference_Enable__c ?? false;
        this.enableFollowup = this._userSettings?.Enable_Followups__c ?? false;
        this.enableHotTransfer = this._userSettings?.Allow_Hot_Transfer__c ?? false;
    }

    prepareDispositionOptions() {
        this.dispositionOptions = this._dispositions.map(d => ({
            label: localField(d, 'Name') || d.Name,
            value: localField(d, 'Disposition_Code__c') || d.Disposition_Code__c
        }));
    }

    prepareBreakOptions() {
        this.onCallBreakOptions = [
            { label: 'Select Break', value: '' },
            ...this._breakOptions.map(b => ({
                label: localField(b, 'Name') || b.Name,
                value: localField(b, 'Name') || b.Name
            }))
        ];
    }
    agentNumber = '';
    disposition = '';
    comment = '';
    followupRequired = '';
    followupDate = '';
    followupHour = '';
    transferType = '';
    transferTo = '';
    showFollowupFields = false;
    selectedbreak = '';
    // dispositionOptions = [];
    // onCallBreakOptions = [];
    holdIcon = holdIcon;
    muteIcon = muteIcon;
    conferenceIcon = conferenceIcon;
    userId = sessionStorage.getItem('userId');


    renderedCallback(){
        noopLogger('renderedCallback');
        noopLogger(this.processSettings);
        this.showConferenceButton = this.processSettings?.Conference_Enable__c;
        this.enableFollowup = this.userSettings?.Enable_Followups__c;
        this.enableHotTransfer = this.userSettings?.Allow_Hot_Transfer__c;
    }

    followupRequiredOptions = [
        { label: 'Yes', value: 'Yes' },
        { label: 'No', value: 'No' }
    ];

    transferTypeOptions = [
        { label: 'Select Transfer Type', value: '' },
        { label: 'Agent', value: 'Agent' },
        { label: 'Queue', value: 'Queue' },
        { label: 'Process', value: 'Process' }
    ];

    transferToOptions = [];

    agentOptions = [
        { label: 'Agent 001', value: 'agent001' },
        { label: 'Agent 002', value: 'agent002' }
    ];

    queueOptions = [
        { label: 'Queue Alpha', value: 'queue_alpha' },
        { label: 'Queue Beta', value: 'queue_beta' }
    ];

    processOptions = [
        { label: 'Sales Process', value: 'sales_process' },
        { label: 'Support Process', value: 'support_process' }
    ];

    // Icon button handlers
    async handleHold() {
        if (this.isMuted) {
            noopLogger('Cannot hold while muted');
            return;
        }

        try {
            noopLogger('=== Hold/Unhold Request ===');
            noopLogger('Current Hold State:', this.isOnHold);
            noopLogger('User ID:', this.userId);
    
            let result, parsedResult;
    
            if (this.isOnHold) {
                // Currently on hold → Unhold
                result = await unholdCall({ userId: this.userId });
                noopLogger('=== Unhold Response ===');
                noopLogger('Response:', result);
                parsedResult = parseApiResponse(result);
    
                if (parsedResult && parsedResult.STATUS === 'H0000') {
                    await patchSession(parsedResult.sfdcSessionId, { Convox_Hold_Flag__c: false });
                    this.isOnHold = false;
                    this._holdFlag = false;
                } else {
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Unhold failed',
                        message: String((parsedResult && (parsedResult.MESSAGE || parsedResult.message)) || result || 'Unhold failed').substring(0, 250),
                        variant: 'error'
                    }));
                }
    
            } else {
                result = await holdCall({ userId: this.userId });
                parsedResult = parseApiResponse(result);
    
                if (parsedResult && parsedResult.STATUS === 'H0000') {
                    await patchSession(parsedResult.sfdcSessionId, { Convox_Hold_Flag__c: true });
                    this.isOnHold = true;
                    this._holdFlag = true;
                } else {
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Hold failed',
                        message: String((parsedResult && (parsedResult.MESSAGE || parsedResult.message)) || result || 'Hold failed').substring(0, 250),
                        variant: 'error'
                    }));
                }
            }
    
            noopLogger('New Hold State:', this.isOnHold);
        } catch (err) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Hold failed',
                message: 'Could not change hold state',
                variant: 'error'
            }));
        }
    }
    
    async handleMute() {
        if (this.isOnHold) {
            noopLogger('Cannot mute while on hold');
            return;
        }

        try {
            noopLogger('=== Mute/Unmute Request ===');
            noopLogger('Current Mute State:', this.isMuted);
            noopLogger('User ID:', this.userId);
    
            let result, parsedResult;
    
            if (this.isMuted) {
                // Currently muted → Unmute
                result = await unmuteCall({ userId: this.userId });
                noopLogger('=== Unmute Response ===');
                noopLogger('Response:', result);
                parsedResult = parseApiResponse(result);
    
                if (parsedResult && parsedResult.STATUS === 'UM000') {
                    await patchSession(parsedResult.sfdcSessionId, { Convox_Mute_Flag__c: false });
                    this.isMuted = false;
                    this._muteFlag = false;
                } else {
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Unmute failed',
                        message: String((parsedResult && (parsedResult.MESSAGE || parsedResult.message)) || result || 'Unmute failed').substring(0, 250),
                        variant: 'error'
                    }));
                }
    
            } else {
                result = await muteCall({ userId: this.userId });
                parsedResult = parseApiResponse(result);
    
                if (parsedResult && parsedResult.STATUS === 'MU000') {
                    await patchSession(parsedResult.sfdcSessionId, { Convox_Mute_Flag__c: true });
                    this.isMuted = true;
                    this._muteFlag = true;
                } else {
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Mute failed',
                        message: String((parsedResult && (parsedResult.MESSAGE || parsedResult.message)) || result || 'Mute failed').substring(0, 250),
                        variant: 'error'
                    }));
                }
            }
    
            noopLogger('New Mute State:', this.isMuted);
        } catch (err) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Mute failed',
                message: 'Could not change mute state',
                variant: 'error'
            }));
        }
    }
    

    
    

    handleConference() {
        this.dispatchEvent(new CustomEvent('sectionselect', {
            detail: { section: 'conference' },
            bubbles: true,
            composed: true
        }));
    }

    handleInput(event) {
        const field = event.target.label.toLowerCase().replace(/\s+/g, '');
        this[field] = event.target.value;
    }

    handleTransferTypeChange(event) {
        this.transferType = event.detail.value;

        if (this.transferType === 'Agent') {
            this.transferToOptions = this.agentOptions;
        } else if (this.transferType === 'Queue') {
            this.transferToOptions = this.queueOptions;
        } else if (this.transferType === 'Process') {
            this.transferToOptions = this.processOptions;
        } else {
            this.transferToOptions = [];
        }

        this.transferTo = '';
    }

    handleTransferToChange(event) {
        this.transferTo = event.detail.value;
    }

    handleFollowupRequiredChange(event) {
        this.followupRequired = event.detail.value;
        this.showFollowupFields = this.followupRequired === 'Yes';

        if (!this.showFollowupFields) {
            this.followupDate = '';
            this.followupHour = '';
        }
    }

    handleFollowupDateChange(event) {
        const selectedDate = new Date(event.target.value);
        const currentDate = new Date();
        
        // Reset hours to compare dates only
        currentDate.setHours(0, 0, 0, 0);
        selectedDate.setHours(0, 0, 0, 0);
        
        if (selectedDate < currentDate) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Please select a future date for follow-up',
                variant: 'error'
            }));
            this.followupDate = '';
            return;
        }
        
        this.followupDate = event.target.value;
        noopLogger('Follow-up date set to:', this.followupDate);
    }

    handleFollowupHourChange(event) {
        if (!this.followupDate) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Please select a follow-up date first',
                variant: 'error'
            }));
            this.followupHour = '';
            return;
        }

        const selectedDateTime = new Date(`${this.followupDate}T${event.target.value}`);
        const currentDateTime = new Date();
        
        if (selectedDateTime < currentDateTime) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Please select a future time for follow-up',
                variant: 'error'
            }));
            this.followupHour = '';
            return;
        }
        
        this.followupHour = event.target.value;
        noopLogger('Follow-up hour set to:', this.followupHour);
    }

    handleBreak() {
        if (this.selectedbreak) {
            // If a break is already selected, deselect it
            this.selectedbreak = '';
        } else {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Info',
                message: 'Agent is now on break.',
                variant: 'info'
            }));
        }
    }

    handleEndCall() {
        noopLogger('End Call - Current Values:', {
            followupRequired: this.followupRequired,
            followupDate: this.followupDate,
            followupHour: this.followupHour
        });

        // Validate disposition if mandatory
        if(this.processSettings?.Disposition_Mandatory__c && this.disposition === '') {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Please enter a disposition for the call.',
                variant: 'error'
            }));
            return;
        }

        // Validate comments if mandatory
        if(this.processSettings?.Comments_Mandatory__c && this.comment === '') {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Please enter a comment for the call.',
                variant: 'error'
            }));
            return;
        }

        // Validate follow-up details if follow-up is required
        if (this.followupRequired === 'Yes') {
            if (!this.followupDate || this.followupDate.trim() === '') {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error',
                    message: 'Please select a follow-up date.',
                    variant: 'error'
                }));
                return;
            }
            if (!this.followupHour || this.followupHour.trim() === '') {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error',
                    message: 'Please select a follow-up time.',
                    variant: 'error'
                }));
                return;
            }

            // Additional validation to ensure date and time are set
            const followupDateTime = new Date(`${this.followupDate}T${this.followupHour}`);
            const currentDateTime = new Date();
            
            if (followupDateTime < currentDateTime) {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error',
                    message: 'Follow-up date and time must be in the future.',
                    variant: 'error'
                }));
                return;
            }
        }

        const callData = {
            customerNumber: this.activeCallNumber,
            disposition: this.disposition,
            comment: this.comment,
            followupRequired: this.followupRequired,
            followupDate: this.followupDate,
            followupHour: this.followupHour,
            selectedBreak: this.selectedbreak,
            callHitReferenceNo: this.callHitReferenceNo
        };

        noopLogger('End Call - Call Data:', callData);

        const event = new CustomEvent('endcall', {
            detail: {
                callData: callData
            }
        });
        this.dispatchEvent(event);
        
        // Reset all fields
        this._activeCallNumber = '';
        this.disposition = '';
        this.comment = '';
        this.followupRequired = '';
        this.followupDate = '';
        this.followupHour = '';
        this.selectedbreak = '';
    }

    get holdButtonClass() {
        return `icon-btn ${this.isOnHold ? 'active' : ''} ${this.isMuted ? 'disabled' : ''}`;
    }

    get muteButtonClass() {
        return `icon-btn ${this.isMuted ? 'active' : ''} ${this.isOnHold ? 'disabled' : ''}`;
    }

    get holdButtonLabel() {
        return this.isOnHold ? 'Unhold' : 'Hold';
    }

    get muteButtonLabel() {
        return this.isMuted ? 'Unmute' : 'Mute';
    }

    get isHoldDisabled() {
        return this.isMuted;
    }

    get isMuteDisabled() {
        return this.isOnHold;
    }

    // Add method to update control visibility
    updateControlVisibility() {
        noopLogger('Updating control visibility. Agent Status:', this._agentStatus);
        this.showControls = this._agentStatus === 'ONCALL';
        noopLogger('Show Controls:', this.showControls);
    }
}