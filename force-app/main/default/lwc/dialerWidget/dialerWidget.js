import { LightningElement, api, track } from 'lwc';
import makeOutboundCall from '@salesforce/apex/CallControlHandler.makeOutboundCall';
import updateCallStatus from '@salesforce/apex/CallControlHandler.updateCallStatus';
import getOpenCall from '@salesforce/apex/CallControlHandler.getOpenCall';
import logoutUser from '@salesforce/apex/loginController.logoutUser';
import logo from '@salesforce/resourceUrl/convox_logo';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

const ONCALL_DELAY_MS = 2000;
const WRAPUP_DELAY_MS = 3000;

export default class DialerWidget extends LightningElement {
    @api userId;
    @track phoneNumber = '';
    @track activeCallNumber = '';
    @track agentStatus = 'IDLE';
    keypadKeys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '#'];
    logoUrl = logo;
    onCallTimer;
    wrapupTimer;

    get endCallDisabled() {
        return this.agentStatus !== 'ONCALL';
    }

    get callDisabled() {
        return this.agentStatus !== 'IDLE';
    }

    get showEndCall() {
        return this.agentStatus === 'ONCALL' || this.agentStatus === 'WRAPUP';
    }

    get showCallDetails() {
        return this.agentStatus === 'ONCALL' || this.agentStatus === 'WRAPUP';
    }

    get displayCallNumber() {
        return this.activeCallNumber || this.phoneNumber || '';
    }

    connectedCallback() {
        this.restoreOpenCall();
    }

    disconnectedCallback() {
        this.clearTimers();
    }

    restoreOpenCall() {
        if (!this.userId) {
            return;
        }
        getOpenCall({ userId: this.userId })
            .then(result => {
                if (!result || result.success !== true || !result.callStatus || result.callStatus === 'IDLE') {
                    return;
                }
                this.agentStatus = result.callStatus;
                this.activeCallNumber = result.phoneNumber || '';
                this.phoneNumber = result.phoneNumber || '';
                if (this.agentStatus === 'DIALING') {
                    this.scheduleOnCall();
                }
                if (this.agentStatus === 'WRAPUP') {
                    this.scheduleIdle();
                }
            })
            .catch(() => this.toast('Error', 'Open call could not be loaded.', 'error'));
    }

    handleNumberChange(event) {
        this.phoneNumber = event.target.value;
    }

    handleKeyPress(event) {
        if (this.callDisabled) {
            return;
        }
        this.phoneNumber = (this.phoneNumber || '') + event.currentTarget.dataset.key;
    }

    handleBackspace() {
        if (this.callDisabled) {
            return;
        }
        this.phoneNumber = (this.phoneNumber || '').slice(0, -1);
    }

    handleClear() {
        if (this.callDisabled) {
            return;
        }
        this.phoneNumber = '';
    }

    makeCall() {
        if (this.callDisabled) {
            return;
        }
        const input = this.template.querySelector('lightning-input');
        const number = ((input && input.value) || this.phoneNumber || '').trim();
        if (!number) {
            this.toast('Error', 'Enter a phone number.', 'error');
            return;
        }
        if (!/^[0-9]{7,15}$/.test(number)) {
            this.toast('Error', 'Enter a phone number with 7 to 15 digits.', 'error');
            return;
        }
        makeOutboundCall({ userId: this.userId, phoneNumber: number })
            .then(result => {
                this.applyResult(result, 'DIALING', number);
                if (this.agentStatus === 'DIALING') {
                    this.scheduleOnCall();
                }
            })
            .catch(() => this.toast('Error', 'Call could not be started.', 'error'));
    }

    endCall() {
        if (this.endCallDisabled) {
            return;
        }
        this.clearTimers();
        this.setStatus('WRAPUP');
    }

    setStatus(statusValue) {
        updateCallStatus({ userId: this.userId, statusValue })
            .then(result => this.applyResult(result, statusValue, this.activeCallNumber))
            .catch(() => this.toast('Error', 'Call status could not be updated.', 'error'));
    }

    logout() {
        this.clearTimers();
        logoutUser({ userId: this.userId })
            .then(() => {
                this.dispatchEvent(new CustomEvent('logout'));
            })
            .catch(() => this.toast('Error', 'Logout failed.', 'error'));
    }

    scheduleOnCall() {
        this.clearTimers();
        this.onCallTimer = window.setTimeout(() => {
            if (this.agentStatus === 'DIALING') {
                this.setStatus('ONCALL');
            }
        }, ONCALL_DELAY_MS);
    }

    scheduleIdle() {
        this.clearTimers();
        this.wrapupTimer = window.setTimeout(() => {
            if (this.agentStatus === 'WRAPUP') {
                this.finishWrapup();
            }
        }, WRAPUP_DELAY_MS);
    }

    finishWrapup() {
        updateCallStatus({ userId: this.userId, statusValue: 'COMPLETED' })
            .then(result => {
                this.applyResult(result, 'COMPLETED', '');
                if (this.agentStatus === 'COMPLETED' || this.agentStatus === 'IDLE') {
                    this.agentStatus = 'IDLE';
                    this.activeCallNumber = '';
                    this.phoneNumber = '';
                }
            })
            .catch(() => this.toast('Error', 'Call status could not be updated.', 'error'));
    }

    clearTimers() {
        if (this.onCallTimer) {
            window.clearTimeout(this.onCallTimer);
            this.onCallTimer = null;
        }
        if (this.wrapupTimer) {
            window.clearTimeout(this.wrapupTimer);
            this.wrapupTimer = null;
        }
    }

    applyResult(result, fallbackStatus, numberValue) {
        if (!result || result.success !== true) {
            this.toast('Error', result && result.message ? result.message : 'Request failed.', 'error');
            return;
        }
        this.agentStatus = result.callStatus || fallbackStatus;
        this.activeCallNumber = numberValue || this.activeCallNumber;
        if (this.agentStatus === 'COMPLETED') {
            this.activeCallNumber = '';
        }
        if (this.agentStatus === 'WRAPUP') {
            this.scheduleIdle();
        }
    }

    toast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
