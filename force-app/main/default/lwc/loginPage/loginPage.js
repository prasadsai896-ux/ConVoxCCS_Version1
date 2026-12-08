import { LightningElement, track,wire } from 'lwc';
import logo from '@salesforce/resourceUrl/convox_logo'; // Import logo from static resource
import { getWorkspaceApi } from 'lightning/platformWorkspaceApi';
import getUserDetails from '@salesforce/apex/loginController.getUserDetails';
import loginUser from '@salesforce/apex/loginController.loginUser';
import autoLoginUser from '@salesforce/apex/loginController.autoLoginUser';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

const noopLogger = () => {};
export default class LoginForm extends LightningElement {
    @track username = '';
    @track password = '';
    @track station  = '';
    @track webrtcEnabled = false;
    @track passwordVisible = false;
    passwordIcon = 'utility:preview';
    @track userData = {};
    @track isLoading = true;
    @track showLogin = true;

    @track showLogin = true;
    @track errorMessage = '';


    @wire(getUserDetails)
    wiredUser({ error, data }) {
        if (data) {
            noopLogger('User Data:', JSON.stringify(data));
            this.userData =  { ...data };
         
            noopLogger(this.userData);
            noopLogger(this.userData.Convox_User_Id__c);
            noopLogger(this.userData.Enable_WebRTC_Phone__c);
            noopLogger('User Data:', this.userData);

            if (this.userData.single_sign_on__c) {
                noopLogger("auto login function called");
                this.autoLogin();
            } else {
                this.showLogin = true;
            }
        } else if (error) {
            noopLogger('Error fetching user details:', error);
        }
        this.isLoading = false;
    }

    async autoLogin() {
        try {
            // Use server-side autoLoginUser method - password never exposed to client
            const response = await autoLoginUser();
           var  result=JSON.parse(response)
            noopLogger("response",result)
            noopLogger("response status",result.STATUS)
            if (result.STATUS === 'LI000') {
                sessionStorage.setItem('isLoggedIn', 'true');
                localStorage.setItem('isLoggedIn', 'true');
               
                sessionStorage.setItem('process', result.process);
                localStorage.setItem('process', result.process);
                sessionStorage.setItem('station', result.station);
                localStorage.setItem('station', result.station);
                sessionStorage.setItem('userId', result.userId);
                localStorage.setItem('userId', result.userId);
                sessionStorage.setItem('agentStatus','FIRSTLOGIN');
                localStorage.setItem('agentStatus','FIRSTLOGIN');
                this.dispatchEvent(new CustomEvent('login_success'));
                this.isLoggedIn = true;
                this.showLogin = false;
            } else {
                this.errorMessage = 'Auto-login failed. Please login manually.';
                this.showLogin = true;
            }
        } catch (err) {
            noopLogger('Auto-login error:', err);
            this.errorMessage = 'Auto-login error. Try again.';
        }
    }




    // Assign logo URL
    logoUrl = logo; // This will now be used in your HTML file

    // Handle input change
    handleInputChange(event) {
        const field = event.target.dataset.field;
        this[field] = event.target.value;
    }

    // Handle WebRTC toggle switch
    handleWebrtcToggle(event) {
        this.webrtcEnabled = event.target.checked;
      //  this.resizeUtilityBar();
    }


    // resizeUtilityBar() {
    //     const workspaceAPI = this.template.querySelector("lightning-primitive-workspace-api");
    //     if (workspaceAPI && workspaceAPI.isUtility) {
    //         workspaceAPI.resize();
    //     }
    // }

    // Toggle password visibility
    togglePasswordVisibility() {
        this.passwordVisible = !this.passwordVisible;
        const passwordField = this.template.querySelector('input[data-field="password"]');
        passwordField.type = this.passwordVisible ? 'text' : 'password';
        this.passwordIcon = this.passwordVisible ? 'utility:hide' : 'utility:preview';
    }

    // Handle Login with validation
  async  handleLogin() {
        if (!this.username.trim() || !this.password.trim() || (!this.webrtcEnabled && !this.station.trim())) {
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
    
            // Parse the response if it's a string
            let result;
            if (typeof response === 'string') {
                const trimmed = response.trim();
                if (!trimmed.startsWith('{') && !trimmed.startsWith('[')) {
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Error',
                        message: trimmed,
                        variant: 'error'
                    }));
                    return;
                }
                result = JSON.parse(trimmed);
            } else {
                result = response;
            }
    
            noopLogger('Login response:', result);
    
            if (result.STATUS === 'LI000') {
                sessionStorage.setItem('isLoggedIn', 'true');
                localStorage.setItem('isLoggedIn', 'true');
               
                sessionStorage.setItem('process', result.process);
                localStorage.setItem('process', result.process);
                sessionStorage.setItem('station', result.station);
                localStorage.setItem('station', result.station);
                sessionStorage.setItem('userId', result.userId);
                localStorage.setItem('userId', result.userId);
                sessionStorage.setItem('agentStatus','FIRSTLOGIN');
                localStorage.setItem('agentStatus','FIRSTLOGIN');
               
                this.dispatchEvent(new CustomEvent('login_success'));
                this.isLoggedIn = true;
                this.showLogin = false;
            } else {
                // Failure
                let errorMsg = result.MESSAGE || 'Login failed. Please try again.';
                if (result.ERRORS) {
                    // If ERRORS is an object, join its values
                    if (typeof result.ERRORS === 'object') {
                        errorMsg += '\n' + Object.values(result.ERRORS).join('\n');
                    } else {
                        errorMsg += '\n' + result.ERRORS;
                    }
                }
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error',
                    message: errorMsg,
                    variant: 'error'
                }));
            }
        } catch (err) {
            noopLogger('Login error:', err);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Something went wrong. Please contact support.',
                variant: 'error'
            }));
        }       
       
    }
}