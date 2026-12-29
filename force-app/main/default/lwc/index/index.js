import { LightningElement, track } from 'lwc';
import checkActiveSession from '@salesforce/apex/loginController.checkActiveSession';
import logo from '@salesforce/resourceUrl/convox_logo';

const noopLogger = () => {};
export default class Index extends LightningElement {
    @track isLoggedIn = false;
    @track isDataReady = false;  // controls rendering
    userId;

    handleLoginSuccess() {
        this.isLoggedIn = true;
    }

    handleLogout() {
        this.isLoggedIn = false;
    }

    renderedCallback() {
        const logos = document.querySelectorAll('.slds-global-header__logo');
        logos.forEach((el) => {
            el.style.backgroundImage = 'url(' + logo + ')';
            el.style.backgroundSize = 'contain';
            el.style.backgroundRepeat = 'no-repeat';
            el.style.backgroundPosition = 'left center';
        });
    }

    connectedCallback() {
        noopLogger('=== Index ===');
        this.userId = sessionStorage.getItem('userId');
        if (this.userId) {
            checkActiveSession({ userId: this.userId })
                .then(result => {
                    noopLogger('Active session check result:', result);
                    if (result.hasActiveSession) {
                        this.isLoggedIn = true;
                        noopLogger('Active session details:', result.sessionDetails);
                    } else {
                        this.isLoggedIn = false;
                        noopLogger('No active session found.');
                    }
                    this.isDataReady = true;
                })
                .catch(error => {
                    noopLogger('Error checking active session:', error);
                    this.isDataReady = true;
                });
        } else {
            this.isDataReady = true; // no userId, proceed rendering
        }
    }
}