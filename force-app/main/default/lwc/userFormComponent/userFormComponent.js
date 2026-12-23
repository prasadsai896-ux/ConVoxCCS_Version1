import { LightningElement, api, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { createRecord, deleteRecord } from 'lightning/uiRecordApi';
import getProcesses from '@salesforce/apex/ConvoxSetupController.getProcesses';
import getQueues from '@salesforce/apex/ConvoxSetupController.getQueues';
import getUserById from '@salesforce/apex/ConvoxSetupController.getUserById';
import getQueuesByProcess from '@salesforce/apex/ConvoxSetupController.getQueuesByProcess';
import handleUserCreation from '@salesforce/apex/ConvoxUserController.handleUserCreation';
import handleUserModification from '@salesforce/apex/ConvoxUserController.handleUserModification';
import getAvailableSalesforceUsers from '@salesforce/apex/ConvoxSetupController.getAvailableSalesforceUsers';
import checkUserUniqueness from '@salesforce/apex/ConvoxSetupController.checkUserUniqueness';
import storeUserSecret from '@salesforce/apex/ConvoxSetupController.storeUserSecret';
import getJunctionRecordIds from '@salesforce/apex/ConvoxSetupController.getJunctionRecordIds';
import { stripNs, namespacedPayload, upsertUiRecord } from 'c/convoxNs';
import USER_OBJECT from '@salesforce/schema/Convox_User__c';
import USER_NAME_FIELD from '@salesforce/schema/Convox_User__c.Name';
import CONV_USER_ID_FIELD from '@salesforce/schema/Convox_User__c.Convox_User_Id__c';
import CONV_PASSWORD_FIELD from '@salesforce/schema/Convox_User__c.Convox_Password__c';
import USER_PROCESS_FIELD from '@salesforce/schema/Convox_User__c.Process__c';
import USER_ACTIVE_FIELD from '@salesforce/schema/Convox_User__c.Active__c';
import CALL_RECORDING_FIELD from '@salesforce/schema/Convox_User__c.CallRecordingEnable__c';
import FOLLOWUPS_FIELD from '@salesforce/schema/Convox_User__c.Enable_Followups__c';
import HOT_TRANSFER_FIELD from '@salesforce/schema/Convox_User__c.Allow_Hot_Transfer__c';
import AUTO_ANSWER_FIELD from '@salesforce/schema/Convox_User__c.Enable_AutoAnswer__c';
import AGENT_STATION_FIELD from '@salesforce/schema/Convox_User__c.Agent_Station__c';
import REMOTE_LOGIN_FIELD from '@salesforce/schema/Convox_User__c.Enable_Remote_Login__c';
import WEBRTC_FIELD from '@salesforce/schema/Convox_User__c.Enable_WebRTC_Phone__c';
import QUEUES_CHECKED_FIELD from '@salesforce/schema/Convox_User__c.queues_checked__c';
import SALESFORCE_USER_FIELD from '@salesforce/schema/Convox_User__c.salesforce_user__c';
import PROCESS_JUNCTION_OBJECT from '@salesforce/schema/Junction_user_process__c';
import PROCESS_JUNCTION_USER_FIELD from '@salesforce/schema/Junction_user_process__c.Convox_User__c';
import PROCESS_JUNCTION_PROCESS_FIELD from '@salesforce/schema/Junction_user_process__c.convox_process__c';
import QUEUE_JUNCTION_OBJECT from '@salesforce/schema/Junction_user_queue__c';
import QUEUE_JUNCTION_USER_FIELD from '@salesforce/schema/Junction_user_queue__c.Convox_User__c';
import QUEUE_JUNCTION_QUEUE_FIELD from '@salesforce/schema/Junction_user_queue__c.Convox_Queue__c';

const USER_SAVE_FIELDS = [
    USER_NAME_FIELD, CONV_USER_ID_FIELD, CONV_PASSWORD_FIELD, USER_PROCESS_FIELD, USER_ACTIVE_FIELD,
    CALL_RECORDING_FIELD, FOLLOWUPS_FIELD, HOT_TRANSFER_FIELD, AUTO_ANSWER_FIELD, AGENT_STATION_FIELD,
    REMOTE_LOGIN_FIELD, WEBRTC_FIELD, QUEUES_CHECKED_FIELD, SALESFORCE_USER_FIELD
];

const noopLogger = () => {};
export default class UserFormComponent extends LightningElement {
    @api recordId;
    @track user = {
        Name: '',
        Convox_User_Id__c: '',
        Convox_Password__c: '',
        Process__c: '',
        Active__c: true,
        CallRecordingEnable__c: true,
        Enable_Followups__c: false,
        Allow_Hot_Transfer__c: false,
        Enable_AutoAnswer__c: false,
        Agent_Station__c: '',
        Enable_Remote_Login__c: true,
        Enable_WebRTC_Phone__c: false,
        queues_checked__c: '',
        salesforce_user__c: ''
    };
    @track error;
    @track processes = [];
    @track processOptions = [];
    @track queues = [];
    @track queueOptions = [];
    @track selectedQueues = [];
    @track showQueues = false;
    @track passwordType = 'password';
    @track passwordIcon = 'utility:preview';
    @track salesforceUserOptions = [];
    @track isLoading = true;

    get isPasswordRequired() {
        return !this.recordId;
    }

    connectedCallback() {
        if (this.recordId) {
            this.loadUser();
        }
        this.isLoading = false;
    }

    loadUser() {
        this.isLoading = true;
        getUserById({ userId: this.recordId })
            .then(userRecord => {
                const rec = stripNs(userRecord);
                this.user = { ...this.user, ...rec };
                if (rec.Agent_Station__c && typeof rec.Agent_Station__c === 'string') {
                    this.user.Agent_Station__c = rec.Agent_Station__c.split(',')[0].replace(/[^0-9]/g, '');
                }
                
                if (rec.salesforce_user__c) {
                    this.user.salesforce_user__c = rec.salesforce_user__c;
                    if (rec.salesforce_user__r && rec.salesforce_user__r.Name) {
                        const currentUserOption = {
                            label: rec.salesforce_user__r.Name,
                            value: rec.salesforce_user__c
                        };
                        if (!this.salesforceUserOptions.some(opt => opt.value === currentUserOption.value)) {
                            this.salesforceUserOptions = [...this.salesforceUserOptions, currentUserOption];
                        }
                    }
                }
                
                this.showQueues = !!rec.Process__c;
                if (rec.Process__c) {
                    this.fetchQueuesForProcess(rec.Process__c).then(() => {
                        this.selectedQueues = rec.queues_checked__c
                            ? rec.queues_checked__c.split(',').map(id => id.trim()).filter(id => id)
                            : [];
                        this.selectedQueues = this.selectedQueues.filter(id =>
                            this.queueOptions.some(opt => opt.value === id)
                        );
                    });
                } else {
                    this.selectedQueues = [];
                }
                this.isLoading = false;
            })
            .catch(error => {
                this.error = error;
                this.showToast('Error', error.body ? error.body.message : error.message, 'error');
                this.isLoading = false;
            });
    }

    @wire(getAvailableSalesforceUsers, { currentUserId: '$recordId' })
    wiredSalesforceUsers({ error, data }) {
        if (data) {
            noopLogger('Available Salesforce users:', data);
            this.salesforceUserOptions = data.map(user => ({
                label: user.Name,
                value: user.Id
            }));
            noopLogger('Salesforce user options:', this.salesforceUserOptions);
            // If we have a user record and it has a salesforce_user__c, ensure it's in the options
            if (this.user && this.user.salesforce_user__c) {
                const currentUser = data.find(user => user.Id === this.user.salesforce_user__c);
                if (currentUser && !this.salesforceUserOptions.some(opt => opt.value === currentUser.Id)) {
                    this.salesforceUserOptions.push({
                        label: currentUser.Name,
                        value: currentUser.Id
                    });
                }
            }
        } else if (error) {
            noopLogger('Error loading Salesforce users:', error);
            this.error = error;
            this.salesforceUserOptions = [];
            this.showToast('Error', 'Error loading Salesforce users: ' + error.message, 'error');
        }
    }

    @wire(getProcesses)
    wiredProcesses({ error, data }) {
        if (data) {
            this.processes = data;
            this.processOptions = data.map(process => ({
                label: process.Name,
                value: process.Id
            }));
        } else if (error) {
            this.error = error;
            this.processOptions = [];
        }
    }

    fetchQueuesForProcess(processId) {
        if (!processId) {
            this.queues = [];
            this.queueOptions = [];
            return Promise.resolve();
        }
        return getQueuesByProcess({ processId })
            .then(data => {
                const rows = stripNs(data) || [];
                if (rows.length > 0) {
                    this.applyQueueOptions(rows);
                    return null;
                }
                return getQueues().then(allQueues => {
                    const matched = (stripNs(allQueues) || []).filter(queue => queue.Process__c === processId);
                    this.applyQueueOptions(matched);
                });
            })
            .catch(error => {
                this.error = error;
                this.queueOptions = [];
                this.showToast(
                    'Error',
                    'Unable to load queues for this process: ' + (error.body && error.body.message ? error.body.message : error.message),
                    'error'
                );
            });
    }

    applyQueueOptions(rows) {
        this.queues = rows || [];
        this.queueOptions = this.queues.map(queue => ({
            label: queue.Name,
            value: queue.Id
        }));
    }

    handleInputChange(event) {
        const field = event.target.name;
        let value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;
        if (field === 'Process__c') {
            // If process changes, delete existing junction records and update the process
            if (this.recordId && this.user.Process__c !== value) {
                this.deleteJunctions(this.recordId)
                    .catch(error => {
                        this.showToast('Error', 'Error updating process relationships: ' + error.message, 'error');
                    });
            }
            this.user[field] = value;
            this.showQueues = !!value;
            this.selectedQueues = [];
            this.user.queues_checked__c = '';
            if (value) {
                this.fetchQueuesForProcess(value);
            } else {
                this.queueOptions = [];
            }
        } else if (field === 'Agent_Station__c') {
            // Remove any non-numeric characters and limit to 10 digits
            value = value ? value.toString().replace(/[^0-9]/g, '').slice(0, 10) : '';
            this.user[field] = value;
        } else if (field === 'Enable_WebRTC_Phone__c') {
            this.user[field] = value;
            if (value) {
                this.user.Enable_Remote_Login__c = false;
            }
        } else {
            this.user[field] = value;
        }
    }

    handleQueuesChange(event) {
        this.selectedQueues = event.detail.value;
        this.user.queues_checked__c = this.selectedQueues.join(',');
    }

    validateForm() {
        const allValid = [...this.template.querySelectorAll('lightning-input')]
            .reduce((validSoFar, inputField) => {
                inputField.reportValidity();
                return validSoFar && inputField.checkValidity();
            }, true);
        const userNameRegex = /^[a-zA-Z0-9_]{4,30}$/;
        if (!userNameRegex.test(this.user.Name)) {
            this.showToast('Error', 'Username must be at least 4 characters and use only letters, numbers, or underscores.', 'error');
            return false;
        }
        if (!userNameRegex.test(this.user.Convox_User_Id__c)) {
            this.showToast('Error', 'Userid must be at least 4 characters and use only letters, numbers, or underscores.', 'error');
            return false;
        }
        const password = this.user.Convox_Password__c || '';
        const passwordRegex = /^(?=.*[a-zA-Z])(?=.*\d)(?=.*[!@#$*\-_.])[a-zA-Z0-9!@#$*\-_.]{8,}$/;
        if (this.isPasswordRequired || password) {
            if (!passwordRegex.test(password)) {
                this.showToast('Error', 'Password must be at least 8 characters with a letter, number, and special character.', 'error');
                return false;
            }
        }
        // Enforce Agent Station as mandatory when remote login is selected
        if (this.user.Enable_Remote_Login__c && (!this.user.Agent_Station__c || this.user.Agent_Station__c.length !== 10)) {
            this.showToast('Error', 'Agent Station is mandatory and must be exactly 10 digits when Remote Login is enabled.', 'error');
            return false;
        }
        // Validate Agent Station number
        if (this.user.Agent_Station__c && this.user.Agent_Station__c.length !== 10) {
            this.showToast('Error', 'Agent Station number must be exactly 10 digits.', 'error');
            return false;
        }
        const queueBox = this.template.querySelector('lightning-dual-listbox');
        if (queueBox) {
            queueBox.reportValidity();
        }
        if (!this.selectedQueues || this.selectedQueues.length === 0) {
            this.showToast('Error', 'Select at least one queue.', 'error');
            return false;
        }
        return allValid;
    }

    async handleSubmit(event) {
        event.preventDefault();
        if (!this.validateForm()) {
            return;
        }
        // Check uniqueness before saving
        try {
            const uniquenessError = await checkUserUniqueness({
                name: this.user.Name,
                userId: this.user.Convox_User_Id__c,
                currentId: this.recordId
            });
            if (uniquenessError) {
                this.showToast('Error', uniquenessError, 'error');
                return;
            }
        } catch (err) {
            this.showToast('Error', 'Error checking uniqueness: ' + (err.body && err.body.message ? err.body.message : err.message), 'error');
            return;
        }
        // Sanitize Agent_Station__c before saving
        this.user.Agent_Station__c = this.user.Agent_Station__c
            ? this.user.Agent_Station__c.toString().split(',')[0].replace(/[^0-9]/g, '')
            : '';
        this.user.queues_checked__c = this.selectedQueues.join(',');

        const userRecord = namespacedPayload(USER_OBJECT.objectApiName, {
            ...this.user,
            Id: this.recordId
        }, USER_SAVE_FIELDS);

        const typedSecret = this.user.Convox_Password__c;
        const persistUser = async () => {
            const payload = { ...userRecord };
            delete payload[CONV_PASSWORD_FIELD.fieldApiName];
            const savedId = await upsertUiRecord(USER_OBJECT.objectApiName, payload);
            if (typedSecret) {
                await storeUserSecret({ userId: savedId, plainValue: typedSecret });
            }
            return savedId;
        };

        persistUser()
            .then(result => {
                noopLogger('User record saved with ID:', result);
                return this.replaceJunctions(result).then(() => result);
            })
            .then(result => {
                if (this.recordId) {
                    return handleUserModification({
                        userId: result,
                        oldUserId: this.user.Convox_User_Id__c
                    }).catch(syncError => {
                        const syncMessage = syncError.body && syncError.body.message ? syncError.body.message : syncError.message;
                        if (!typedSecret && syncMessage && syncMessage.includes('Unable to create Convox user')) {
                            return result;
                        }
                        throw syncError;
                    });
                }
                return handleUserCreation({ userId: result });
            })
            .then(() => {
                this.dispatchEvent(new CustomEvent('save'));
                this.showToast('Success', 'User saved successfully', 'success');
            })
            .catch(error => {
                noopLogger('Error in handleSubmit:', error);
                this.error = error;
                let message = error.body && error.body.message ? error.body.message : error.message;
                if (message && message.includes('already exists')) {
                    this.showToast('Error', message, 'error');
                } else {
                    this.dispatchEvent(new CustomEvent('error', { detail: error }));
                    this.showToast('Error', 'Error saving user: ' + message, 'error');
                }
            });
    }

    async deleteJunctions(userId) {
        const ids = await getJunctionRecordIds({ userId });
        const allIds = [...(ids.process || []), ...(ids.queue || [])];
        await Promise.all(allIds.map((recordId) => deleteRecord(recordId)));
    }

    async replaceJunctions(userId) {
        await this.deleteJunctions(userId);
        const creates = [];
        if (this.user.Process__c) {
            creates.push(createRecord({
                apiName: PROCESS_JUNCTION_OBJECT.objectApiName,
                fields: {
                    Name: ('P-' + userId).slice(0, 80),
                    [PROCESS_JUNCTION_USER_FIELD.fieldApiName]: userId,
                    [PROCESS_JUNCTION_PROCESS_FIELD.fieldApiName]: this.user.Process__c
                }
            }));
        }
        for (const queueId of this.selectedQueues || []) {
            creates.push(createRecord({
                apiName: QUEUE_JUNCTION_OBJECT.objectApiName,
                fields: {
                    Name: ('Q-' + queueId).slice(0, 80),
                    [QUEUE_JUNCTION_USER_FIELD.fieldApiName]: userId,
                    [QUEUE_JUNCTION_QUEUE_FIELD.fieldApiName]: queueId
                }
            }));
        }
        await Promise.all(creates);
    }

    handleCancel() {
        this.dispatchEvent(new CustomEvent('cancel'));
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant
            })
        );
    }

    handleAgentStationBlur(event) {
        let value = event.target.value;
        // Remove any non-numeric characters and limit to 10 digits
        value = value ? value.toString().replace(/[^0-9]/g, '').slice(0, 10) : '';
        this.user.Agent_Station__c = value;
    }

    get showAgentStation() {
        return this.user.Enable_Remote_Login__c === true && this.user.Enable_WebRTC_Phone__c !== true;
    }

    togglePasswordVisibility(event) {
        event.preventDefault();
        event.stopPropagation();
        this.passwordType = this.passwordType === 'password' ? 'text' : 'password';
        this.passwordIcon = this.passwordType === 'password' ? 'utility:preview' : 'utility:hide';
    }
}