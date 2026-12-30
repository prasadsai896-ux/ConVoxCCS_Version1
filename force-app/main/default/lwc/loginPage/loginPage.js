import { LightningElement, track } from 'lwc';
import logo from '@salesforce/resourceUrl/convox_logo';
import getUserDetails from '@salesforce/apex/loginController.getUserDetails';
import loginUser from '@salesforce/apex/loginController.loginUser';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { stripNs } from 'c/convoxNs';

export default class LoginForm extends LightningElement {
    @track username = '';
    @track password = '';
    @track station = '';
    @track passwordVisible = false;
    passwordIcon = 'utility:preview';
    logoUrl = logo;

    connectedCallback() {
        getUserDetails()
            .then((data) => {
                if (!data) {
                    return;
                }
                const rec = stripNs(data);
                if (rec.Name) {
                    this.username = rec.Name;
                }
                if (rec.Agent_Station__c) {
                    this.station = rec.Agent_Station__c;
                }
            })
            .catch(() => {});
    }

    handleInputChange(event) {
        const field = event.target.dataset.field;
        this[field] = event.target.value;
    }

    togglePasswordVisibility() {
        this.passwordVisible = !this.passwordVisible;
        const passwordField = this.template.querySelector('input[data-field="password"]');
        passwordField.type = this.passwordVisible ? 'text' : 'password';
        this.passwordIcon = this.passwordVisible ? 'utility:hide' : 'utility:preview';
    }

    async handleLogin() {
        if (!this.username.trim() || !this.password.trim() || !this.station.trim()) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Please fill in all required fields.',
                variant: 'error'
            }));
            return;
        }
        try {
            const result = await loginUser({
                username: this.username,
                password: this.password,
                station: this.station
            });
            if (result && result.success) {
                this.dispatchEvent(new CustomEvent('login_success', {
                    detail: { userId: result.userId }
                }));
            } else {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error',
                    message: (result && result.message) || 'Login failed. Please try again.',
                    variant: 'error'
                }));
            }
        } catch (err) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Something went wrong. Please contact support.',
                variant: 'error'
            }));
        }
    }
}
