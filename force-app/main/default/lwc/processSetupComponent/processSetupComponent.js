import { LightningElement, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class ProcessSetupComponent extends LightningElement {
    @track activeTab = 'process';
    @track processId = null;

    // Tab visibility getters
    get isProcessActive() {
        return this.activeTab === 'process';
    }

    get isQueueActive() {
        return this.activeTab === 'queue';
    }

    get isDispositionActive() {
        return this.activeTab === 'disposition';
    }

    get isBreaksActive() {
        return this.activeTab === 'breaks';
    }

    // Tab class getters
    get processTabClass() {
        return `slds-tabs_default__item ${this.isProcessActive ? 'slds-is-active' : ''}`;
    }

    get queueTabClass() {
        return `slds-tabs_default__item ${this.isQueueActive ? 'slds-is-active' : ''}`;
    }

    get dispositionTabClass() {
        return `slds-tabs_default__item ${this.isDispositionActive ? 'slds-is-active' : ''}`;
    }

    get breaksTabClass() {
        return `slds-tabs_default__item ${this.isBreaksActive ? 'slds-is-active' : ''}`;
    }

    // Tab content class getters
    get processTabContentClass() {
        return `slds-tabs_default__content ${this.isProcessActive ? 'slds-show' : 'slds-hide'}`;
    }

    get queueTabContentClass() {
        return `slds-tabs_default__content ${this.isQueueActive ? 'slds-show' : 'slds-hide'}`;
    }

    get dispositionTabContentClass() {
        return `slds-tabs_default__content ${this.isDispositionActive ? 'slds-show' : 'slds-hide'}`;
    }

    get breaksTabContentClass() {
        return `slds-tabs_default__content ${this.isBreaksActive ? 'slds-show' : 'slds-hide'}`;
    }

    // Tab click handlers
    handleProcessTabClick() {
        this.activeTab = 'process';
    }

    handleQueueTabClick() {
        if (this.processId) {
            this.activeTab = 'queue';
        } else {
            // Show error toast if trying to access queue tab without process
            this.showToast('Error', 'Please create a process first', 'error');
        }
    }

    handleDispositionTabClick() {
        if (this.processId) {
            this.activeTab = 'disposition';
        } else {
            this.showToast('Error', 'Please create a process first', 'error');
        }
    }

    handleBreaksTabClick() {
        if (this.processId) {
            this.activeTab = 'breaks';
        } else {
            this.showToast('Error', 'Please create a process first', 'error');
        }
    }

    // Event handlers for component communication
    handleProcessSaved(event) {
        this.processId = event.detail.processId;
        this.showToast('Success', 'Process created successfully', 'success');
        // Automatically navigate to queue creation
        this.activeTab = 'queue';
    }

    handleQueueSaved(event) {
        this.showToast('Success', 'Queue created successfully', 'success');
        // Automatically navigate to disposition creation
        this.activeTab = 'disposition';
    }

    handleDispositionSaved(event) {
        this.showToast('Success', 'Disposition created successfully', 'success');
        // Automatically navigate to breaks creation
        this.activeTab = 'breaks';
    }

    handleBreaksSaved(event) {
        this.showToast('Success', 'Breaks created successfully', 'success');
        // Reset to process tab for new setup
        this.activeTab = 'process';
        this.processId = null;
    }

    // Helper method to show toast messages
    showToast(title, message, variant) {
        const toastEvent = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(toastEvent);
    }
}