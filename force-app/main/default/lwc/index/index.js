import { LightningElement, track } from 'lwc';

export default class Index extends LightningElement {
    @track isLoggedIn = false;
    userId;

    handleLoginSuccess(event) {
        this.userId = event.detail && event.detail.userId;
        this.isLoggedIn = Boolean(this.userId);
    }

    handleLogout() {
        this.userId = undefined;
        this.isLoggedIn = false;
    }
}
