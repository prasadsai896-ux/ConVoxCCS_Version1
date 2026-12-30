import { LightningElement, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import LightningConfirm from 'lightning/confirm';
import getUsers from '@salesforce/apex/ConvoxUserSetupController.getUsers';
import getUserById from '@salesforce/apex/ConvoxUserSetupController.getUserById';
import deleteUser from '@salesforce/apex/ConvoxUserSetupController.deleteUser';
import getAvailableSalesforceUsers from '@salesforce/apex/ConvoxUserSetupController.getAvailableSalesforceUsers';
import saveUser from '@salesforce/apex/ConvoxUserSetupController.saveUser';
import { stripNs } from 'c/convoxNs';

const EMPTY_USER = {
    Name: '',
    Convox_User_Id__c: '',
    Convox_Password__c: '',
    Active__c: true,
    Agent_Station__c: '',
    salesforce_user__c: ''
};

export default class UserFormComponent extends LightningElement {
    recordId;
    @track user = { ...EMPTY_USER };
    @track users = [];
    @track showForm = false;
    @track passwordType = 'password';
    @track passwordIcon = 'utility:preview';
    @track salesforceUserOptions = [];
    @track usersLoaded = false;
    @track listLoaded = false;

    get isPasswordRequired() {
        return !this.recordId;
    }

    get showNoSalesforceUsers() {
        return this.usersLoaded && this.salesforceUserOptions.length === 0;
    }

    get formTitle() {
        return this.recordId ? 'Edit Convox User' : 'Create Convox User';
    }

    get hasUsers() {
        return this.users.length > 0;
    }

    connectedCallback() {
        this.loadUsers();
    }

    loadUsers() {
        getUsers()
            .then((rows) => {
                this.users = (rows || []).map((row) => {
                    const rec = stripNs(row);
                    const related = rec.salesforce_user__r || {};
                    return {
                        ...rec,
                        salesforceUserName: this.capitalizeName(related.Name),
                        activeLabel: rec.Active__c ? 'Yes' : 'No'
                    };
                });
                this.listLoaded = true;
            })
            .catch((error) => {
                this.listLoaded = true;
                this.showToast('Error', error.body ? error.body.message : error.message, 'error');
            });
    }

    loadSalesforceUsers() {
        this.usersLoaded = false;
        getAvailableSalesforceUsers({ currentUserId: this.recordId || null })
            .then((rows) => {
                this.salesforceUserOptions = (rows || []).map((user) => ({
                    label: this.capitalizeName(user.Name),
                    value: user.Id
                }));
                this.usersLoaded = true;
            })
            .catch(() => {
                this.salesforceUserOptions = [];
                this.usersLoaded = true;
                this.showToast('Error', 'Unable to load Salesforce users.', 'error');
            });
    }

    capitalizeName(value) {
        if (!value) {
            return '';
        }
        return String(value)
            .split(/\s+/)
            .map((part) => (part ? part.charAt(0).toUpperCase() + part.slice(1) : ''))
            .join(' ');
    }

    handleCreate() {
        this.recordId = undefined;
        this.resetForm();
        this.showForm = true;
        this.loadSalesforceUsers();
    }

    handleEdit(event) {
        this.recordId = event.currentTarget.dataset.id;
        this.resetForm();
        this.showForm = true;
        this.loadUser();
        this.loadSalesforceUsers();
    }

    async handleDelete(event) {
        const userId = event.currentTarget.dataset.id;
        const userName = event.currentTarget.dataset.name;
        const confirmed = await LightningConfirm.open({
            message: 'Delete Convox user ' + userName + '?',
            label: 'Delete user',
            theme: 'warning'
        });
        if (!confirmed) {
            return;
        }
        deleteUser({ userId })
            .then(() => {
                this.showToast('Success', 'User deleted.', 'success');
                this.loadUsers();
            })
            .catch((error) => {
                this.showToast('Error', error.body ? error.body.message : error.message, 'error');
            });
    }

    loadUser() {
        getUserById({ userId: this.recordId })
            .then((userRecord) => {
                const rec = stripNs(userRecord);
                this.user = { ...EMPTY_USER, ...rec, Convox_Password__c: '' };
                if (rec.Agent_Station__c) {
                    this.user.Agent_Station__c = String(rec.Agent_Station__c).replace(/[^0-9]/g, '').slice(0, 10);
                }
            })
            .catch((error) => {
                this.showToast('Error', error.body ? error.body.message : error.message, 'error');
            });
    }

    handleInputChange(event) {
        const field = event.target.name;
        let value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;
        if (field === 'Agent_Station__c') {
            value = value ? String(value).replace(/[^0-9]/g, '').slice(0, 10) : '';
        }
        this.user[field] = value;
    }

    validateForm() {
        const allValid = [...this.template.querySelectorAll('lightning-input, lightning-combobox')]
            .reduce((validSoFar, inputField) => {
                inputField.reportValidity();
                return validSoFar && inputField.checkValidity();
            }, true);
        const userNameRegex = /^[a-zA-Z0-9_]{4,30}$/;
        if (!userNameRegex.test(this.user.Name || '')) {
            this.showToast('Error', 'Username must be 4 to 30 letters, numbers, or underscores.', 'error');
            return false;
        }
        if (!userNameRegex.test(this.user.Convox_User_Id__c || '')) {
            this.showToast('Error', 'User id must be 4 to 30 letters, numbers, or underscores.', 'error');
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
        if (!this.user.Agent_Station__c || this.user.Agent_Station__c.length !== 10) {
            this.showToast('Error', 'Agent Station must be 10 digits.', 'error');
            return false;
        }
        return allValid;
    }

    async handleSubmit(event) {
        event.preventDefault();
        if (!this.validateForm()) {
            return;
        }
        try {
            await saveUser({
                currentId: this.recordId || null,
                name: this.user.Name,
                userId: this.user.Convox_User_Id__c,
                password: this.user.Convox_Password__c,
                salesforceUserId: this.user.salesforce_user__c,
                station: this.user.Agent_Station__c,
                active: this.user.Active__c
            });
            this.showToast('Success', 'User saved in Salesforce.', 'success');
            this.resetForm();
            this.recordId = undefined;
            this.showForm = false;
            this.loadUsers();
        } catch (error) {
            const message = error.body && error.body.message ? error.body.message : error.message;
            this.showToast('Error', 'Error saving user: ' + message, 'error');
        }
    }

    handleCancel() {
        this.resetForm();
        this.recordId = undefined;
        this.showForm = false;
    }

    resetForm() {
        this.user = { ...EMPTY_USER };
        this.passwordType = 'password';
        this.passwordIcon = 'utility:preview';
    }

    togglePasswordVisibility(event) {
        event.preventDefault();
        event.stopPropagation();
        this.passwordType = this.passwordType === 'password' ? 'text' : 'password';
        this.passwordIcon = this.passwordType === 'password' ? 'utility:preview' : 'utility:hide';
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
