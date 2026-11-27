import { LightningElement, track, wire, api } from 'lwc';
import logoUrl from '@salesforce/resourceUrl/SFDC_APP_CONVOX_LOGO';
import logoutIcon from '@salesforce/resourceUrl/logout';
import logoutUser from '@salesforce/apex/loginController.logoutUser';
import getDispositionsByProcess from '@salesforce/apex/FetchProcessDetails.getDispositionsByProcess';
import getBreaksByProcess from '@salesforce/apex/FetchProcessDetails.getBreaksByProcess';
import getProcessSettings from '@salesforce/apex/FetchProcessDetails.getProcessSettings';
import readyAgent from '@salesforce/apex/CallControlHandler.readyAgent';
import agentBreak from '@salesforce/apex/CallControlHandler.agentBreak';
import waitingCallIcon from '@salesforce/resourceUrl/phone_waiting_img';
import profile_img from '@salesforce/resourceUrl/user_icon';
import getSessionData from '@salesforce/apex/FetchProcessDetails.getSessionData';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { parseApiResponse, patchSession } from 'c/convoxNs';

const noopLogger = () => {};
export default class dialerHeader extends LightningElement {
    @api dispositions;
    @api breakOptions;
    @api processSettings;
    @api isOnBreak;
    logoUrl = logoUrl;
    logoutIcon = logoutIcon;
    profile_img = profile_img;
    waitingCallIcon = waitingCallIcon;

    @track showPopup = false;
    @track showBreakOptions = false;
    @track currentTime = '00:00:00';
  
    @track phoneNumber = '';
    @track sessionData;

    _agentStatus = (typeof sessionStorage !== 'undefined' && sessionStorage.getItem('agentStatus')) || '';
    @api
    set agentStatus(value) {
        const next = value || '';
        if (this._agentStatus === next) {
            return;
        }
        this._agentStatus = next;
        sessionStorage.setItem('agentStatus', this._agentStatus);
        this.resetTimer();
        this.startIdleTimer();
    }
    get agentStatus() {
        return this._agentStatus;
    }

    _breakName;
    @api
    set breakName(value) {
        this._breakName = value;
    }
    get breakName() {
        return this._breakName;
    }

    _lastUpdatedTime;
    @api
    set lastUpdatedTime(value) {
        this._lastUpdatedTime = value;
        if (value) {
            sessionStorage.setItem('LastUpdatedTime', value);
            this.startTimerFromLastUpdate(value);
        }
    }
    get lastUpdatedTime() {
        return this._lastUpdatedTime;
    }

    intervalId;
    seconds = 0;

    sanitize(str) {
        return str ? str.replace(/[<>&'"/]/g, c => ({
            '<': '&lt;', '>': '&gt;', '&': '&amp;', '\'': '&#39;', '"': '&quot;', '/': '&#x2F;'
        }[c])) : '';
    }

    async connectedCallback() {
        try {
            // Initialize timer from lastUpdatedTime if available
            const storedLastUpdate = sessionStorage.getItem('LastUpdatedTime');
            if (storedLastUpdate) {
                noopLogger('Starting timer from stored LastUpdatedTime:', storedLastUpdate);
                this.startTimerFromLastUpdate(storedLastUpdate);
            } else {
                this.startIdleTimer();
            }

            document.addEventListener('click', this.handleGlobalClick.bind(this));
            this.agentName = this.sanitize(sessionStorage.getItem('userId'));
            this.station = this.sanitize(sessionStorage.getItem('station'));
            this.process = this.sanitize(sessionStorage.getItem('process'));
        } catch (err) {
            noopLogger('Error in connectedCallback:', err);
            this.startIdleTimer();
        }
    }

    disconnectedCallback() {
        clearInterval(this.intervalId);
        document.removeEventListener('click', this.handleGlobalClick.bind(this));
    }

    resetTimer() {
        noopLogger('Resetting timer');
        if (this.intervalId) {
            clearInterval(this.intervalId);
            this.intervalId = null;
        }
        this.seconds = 0;
        this.currentTime = '00:00:00';
    }

    startTimerFromLastUpdate(lastUpdateTime) {
        noopLogger('Starting timer from:', lastUpdateTime);
        this.resetTimer();

        try {
            const lastUpdate = new Date(lastUpdateTime);
            const now = new Date();
            
            this.seconds = Math.floor((now - lastUpdate) / 1000);
            noopLogger('Initial seconds difference:', this.seconds);
            
            this.updateTimerDisplay();
            
            if (this.intervalId) {
                clearInterval(this.intervalId);
            }
            
            this.intervalId = setInterval(() => {
                this.seconds++;
                this.updateTimerDisplay();
            }, 1000);
        } catch (err) {
            noopLogger('Error starting timer:', err);
            this.startIdleTimer();
        }
    }

    startIdleTimer() {
        noopLogger('Starting idle timer');
        this.resetTimer();
        this.intervalId = setInterval(() => {
            this.seconds++;
            this.updateTimerDisplay();
        }, 1000);
    }

    updateTimerDisplay() {
        const hrs = String(Math.floor(this.seconds / 3600)).padStart(2, '0');
        const mins = String(Math.floor((this.seconds % 3600) / 60)).padStart(2, '0');
        const secs = String(this.seconds % 60).padStart(2, '0');
        this.currentTime = `${hrs}:${mins}:${secs}`;

        // Check for auto-ready conditions
        this.checkAutoReadyConditions();
    }

    checkAutoReadyConditions() {
        if (this.processSettings) {
            // Check for First Login auto-ready
            if (this.processSettings.Auto_FirstLogin_Enable__c && 
                (this.agentStatus === 'FIRSTLOGIN' || 
                (this.agentStatus === 'BREAK' && this.breakName === 'FIRSTLOGIN'))) {
                
                const autoFirstLoginTime = this.processSettings.Auto_FirstLogin_Time__c;
                if (this.seconds >= autoFirstLoginTime) {
                    noopLogger('Auto-ready conditions met for FIRSTLOGIN. Calling handleReadyClick...');
                    this.handleReadyClick(new Event('auto-ready'));
                }
            }

            // Check for Missed Call auto-ready
            if (this.processSettings.Auto_Missed_Enable__c && 
                (this.agentStatus === 'MISSED' || 
                (this.agentStatus === 'BREAK' && this.breakName === 'MISSED'))) {
                
                const autoMissedTime = this.processSettings.Auto_Missed_Time__c;
                if (this.seconds >= autoMissedTime) {
                    noopLogger('Auto-ready conditions met for MISSED. Calling handleReadyClick...');
                    this.handleReadyClick(new Event('auto-ready'));
                }
            }

            if(this.processSettings.Auto_Wrapup_Enable__c && (this.agentStatus === 'WRAPUP' || this.agentStatus === 'ONCALL')){
                const autoWrapupTime = this.processSettings.Auto_Wrapup_Time__c;
                if(this.seconds >= autoWrapupTime){
                    noopLogger('Auto-ready conditions met for WRAPUP. Calling handleReadyClick...');

                    const callData = {
                        customerNumber:sessionStorage.getItem('MobileNumber'),
                        disposition: 'AUTOWRAPUP',
                        comment: 'AUTOWRAPUP',
                        followupRequired: '',
                        followupDate: '',
                        followupHour: '',
                        selectedBreak: '',
                        callHitReferenceNo: sessionStorage.getItem('CallHitRefNumber')
                    };
                    noopLogger('CallData',callData);
            
                    noopLogger('End Call - Call Data:', callData);
            
                    const event = new CustomEvent('endcall', {
                        detail: {
                            callData: callData
                        }
                    });
                    this.dispatchEvent(event);


                   
                }
            }
            
        }
    }

    togglePopup() {
        this.showPopup = !this.showPopup;
    }

    toggleBreakOptions(event) {
        event.stopPropagation();
        this.showBreakOptions = !this.showBreakOptions;
    }

    @api
    async selectBreak(breakType) {
        noopLogger('>>> selectBreak called with:', breakType);
        try {
            const result = await agentBreak({
                userId: sessionStorage.getItem('userId'),
                breakType: breakType
            });
            noopLogger('=== Break Response ===');
            noopLogger('Response:', result);

            const parsedResult = parseApiResponse(result);

            if (parsedResult && parsedResult.STATUS === 'AB000') {
                await patchSession(parsedResult.sfdcSessionId, {
                    Agent_Status__c: breakType
                });
                this.agentStatus = 'BREAK';
                sessionStorage.setItem('agentStatus', 'BREAK');
                this.isOnBreak = true;
                this.breakName = breakType;
                this.showBreakOptions = false;
                this.resetTimer();
                this.startIdleTimer();
                this.dispatchEvent(new CustomEvent('agentready', {
                    detail: { status: 'BREAK', reason: breakType }
                }));
            } else {
                const message = (parsedResult && (parsedResult.MESSAGE || parsedResult.message)) || result || 'Break request failed';
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Break failed',
                    message: String(message).substring(0, 250),
                    variant: 'error'
                }));
            }
        } catch (err) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Break failed',
                message: 'Could not start break',
                variant: 'error'
            }));
        }
    }

    handleBreakClick(event) {
        event.stopPropagation();
        const breakType = event.currentTarget.dataset.id || event.currentTarget.innerText;
        this.selectBreak(breakType.trim());
    }

    async handleReadyClick(event) {
        if (event && event.stopPropagation) {
            event.stopPropagation();
        }
        if (event && event.preventDefault) {
            event.preventDefault();
        }
        try {
            const result = await readyAgent({ userId: sessionStorage.getItem('userId') });
            const parsedResult = parseApiResponse(result);
            if (parsedResult && parsedResult.STATUS === 'RA000') {
                if (parsedResult.sfdcSessionId) {
                    await patchSession(parsedResult.sfdcSessionId, { Agent_Status__c: 'IDLE' });
                }
                this.agentStatus = 'IDLE';
                sessionStorage.setItem('agentStatus', 'IDLE');
                this.isOnBreak = false;
                this.breakName = '';
                this.resetTimer();
                this.startIdleTimer();
                this.dispatchEvent(new CustomEvent('agentready', {
                    detail: { status: 'IDLE' }
                }));
            } else {
                let message = (parsedResult && (parsedResult.MESSAGE || parsedResult.message)) || result || 'Ready request failed';
                if (parsedResult && parsedResult.ERRORS && typeof parsedResult.ERRORS === 'object') {
                    message += ' ' + Object.values(parsedResult.ERRORS).join(' ');
                }
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Ready failed',
                    message: String(message).substring(0, 250),
                    variant: 'error'
                }));
            }
        } catch (err) {
            const detail = err && err.body && err.body.message
                ? err.body.message
                : (err && err.message ? err.message : 'Could not set agent to Ready');
            this.dispatchEvent(new ShowToastEvent({
                title: 'Ready failed',
                message: String(detail).substring(0, 250),
                variant: 'error'
            }));
        }
    }

    async handleLogout() {
        if (this.agentStatus == 'WRAPUP' || this.agentStatus == 'ONCALL' || this.agentStatus == 'DIALING' || this.agentStatus == 'RINGING') {
            alert('You are currently on a call. Please complete the call before logging out.');
            return;
        }
        try {
            const response = await logoutUser({ userId: sessionStorage.getItem('userId') });
            const parsedResult = parseApiResponse(response);
            if (parsedResult && parsedResult.STATUS === 'LO000') {
                sessionStorage.removeItem('isLoggedIn');
                sessionStorage.removeItem('process');
                sessionStorage.removeItem('station');
                sessionStorage.removeItem('userId');
                sessionStorage.removeItem('agentStatus');
                sessionStorage.removeItem('LastUpdatedTime');
                window.location.reload();
            } else {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Logout failed',
                    message: String((parsedResult && (parsedResult.MESSAGE || parsedResult.message)) || response || 'Error in logout').substring(0, 250),
                    variant: 'error'
                }));
            }
        } catch (err) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Logout failed',
                message: 'Could not log out',
                variant: 'error'
            }));
        }
    }

    handleGlobalClick(event) {
        const breakWrapper = this.template.querySelector('.break-wrapper');
        if (breakWrapper && !breakWrapper.contains(event.target)) {
            this.showBreakOptions = false;
        }
    }

    buttons = [
        { label: '1', value: '1' },
        { label: '2', value: '2' },
        { label: '3', value: '3' },
        { label: '4', value: '4' },
        { label: '5', value: '5' },
        { label: '6', value: '6' },
        { label: '7', value: '7' },
        { label: '8', value: '8' },
        { label: '9', value: '9' },
        { label: '⌫', value: 'backspace' },
        { label: '0', value: '0' },
        { label: '🗑️', value: 'clear' }
    ];

    handleButtonClick(event) {
        const value = event.target.dataset.value;

        if (value === 'backspace') {
            this.phoneNumber = this.phoneNumber.slice(0, -1);
        } else if (value === 'clear') {
            this.phoneNumber = '';
        } else {
            this.phoneNumber += value;
        }
    }

    clearInput() {
        this.phoneNumber = '';
    }

    makeCall() {
        if (this.phoneNumber) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Info',
                message: `Calling ${this.phoneNumber}...`,
                variant: 'info'
            }));
        } else {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Please enter a phone number.',
                variant: 'error'
            }));
        }
    }
}