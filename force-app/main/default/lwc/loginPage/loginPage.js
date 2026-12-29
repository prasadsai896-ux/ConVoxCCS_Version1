import { LightningElement, track, wire } from 'lwc';
import logo from '@salesforce/resourceUrl/convox_logo';
import getUserDetails from '@salesforce/apex/loginController.getUserDetails';
import loginUser from '@salesforce/apex/loginController.loginUser';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class LoginForm extends LightningElement {
    @track username = '';
    @track password = '';
    @track station = '';
    @track webrtcEnabled = false;
    @track passwordVisible = false;
    passwordIcon = 'utility:preview';
    @track userData = {};
    @track isLoading = true;
    @track showLogin = true;
    @track errorMessage = '';
    logoUrl = logo;

    @wire(getUserDetails)
    wiredUser({ data }) {
        if (data) {
            this.userData = { ...data };
            if (this.userData.Name) {
                this.username = this.userData.Name;
            }
            if (this.userData.Agent_Station__c) {
                this.station = this.userData.Agent_Station__c;
            }
        }
        this.isLoading = false;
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
            const response = await loginUser({
                username: this.username,
                password: this.password,
                webrtcEnabled: this.webrtcEnabled,
                station: this.station
            });
            let result = response;
            if (typeof response === 'string') {
                result = JSON.parse(response);
            }
            if (result.STATUS === 'LI000') {
                sessionStorage.setItem('isLoggedIn', 'true');
                sessionStorage.setItem('station', result.station || '');
                sessionStorage.setItem('userId', result.userId);
                sessionStorage.setItem('agentStatus', 'IDLE');
                this.dispatchEvent(new CustomEvent('login_success'));
            } else {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error',
                    message: result.MESSAGE || 'Login failed. Please try again.',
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
