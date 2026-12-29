import { LightningElement, track } from 'lwc';
import makeOutboundCall from '@salesforce/apex/CallControlHandler.makeOutboundCall';
import updateCallStatus from '@salesforce/apex/CallControlHandler.updateCallStatus';
import logoutUser from '@salesforce/apex/loginController.logoutUser';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

const ACTIVE_STATUSES = ['DIALING', 'ONCALL', 'HOLD', 'MUTE'];

export default class DialerWidget extends LightningElement {
    @track phoneNumber = '';
    @track activeCallNumber = '';
    @track callHitReferenceNo = '';
    @track agentStatus = sessionStorage.getItem('agentStatus') || 'IDLE';
    userId = sessionStorage.getItem('userId');
    keypadKeys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '#'];

    get endCallDisabled() {
        return !ACTIVE_STATUSES.includes(this.agentStatus);
    }

    handleNumberChange(event) {
        this.phoneNumber = event.target.value;
    }

    handleKeyPress(event) {
        this.phoneNumber = (this.phoneNumber || '') + event.currentTarget.dataset.key;
    }

    handleBackspace() {
        this.phoneNumber = (this.phoneNumber || '').slice(0, -1);
    }

    handleClear() {
        this.phoneNumber = '';
    }

    makeCall() {
        const input = this.template.querySelector('lightning-input');
        const number = ((input && input.value) || this.phoneNumber || '').trim();
        if (!number) {
            this.toast('Error', 'Enter a phone number.', 'error');
            return;
        }
        makeOutboundCall({ userId: this.userId, phoneNumber: number })
            .then(result => this.applyResult(result, 'DIALING', number))
            .catch(() => this.toast('Error', 'Call could not be started.', 'error'));
    }

    endCall() {
        if (this.endCallDisabled) {
            return;
        }
        this.setStatus('WRAPUP');
    }

    setStatus(statusValue) {
        updateCallStatus({ userId: this.userId, statusValue })
            .then(result => this.applyResult(result, statusValue, this.activeCallNumber))
            .catch(() => this.toast('Error', 'Call status could not be updated.', 'error'));
    }

    logout() {
        logoutUser({ userId: this.userId })
            .then(() => {
                sessionStorage.clear();
                this.dispatchEvent(new CustomEvent('logout'));
            })
            .catch(() => this.toast('Error', 'Logout failed.', 'error'));
    }

    applyResult(raw, fallbackStatus, numberValue) {
        let parsed = raw;
        if (typeof raw === 'string') {
            try {
                parsed = JSON.parse(raw);
            } catch (e) {
                this.toast('Error', raw, 'error');
                return;
            }
        }
        if (!parsed || (parsed.STATUS !== 'CL000' && parsed.STATUS !== 'OK000')) {
            this.toast('Error', parsed && parsed.MESSAGE ? parsed.MESSAGE : 'Request failed.', 'error');
            return;
        }
        this.agentStatus = parsed.callStatus || fallbackStatus;
        this.activeCallNumber = numberValue || this.activeCallNumber;
        if (parsed.convoxid) {
            this.callHitReferenceNo = parsed.convoxid;
        }
        if (this.agentStatus === 'WRAPUP' || this.agentStatus === 'COMPLETED') {
            this.activeCallNumber = '';
        }
        sessionStorage.setItem('agentStatus', this.agentStatus);
    }

    toast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
