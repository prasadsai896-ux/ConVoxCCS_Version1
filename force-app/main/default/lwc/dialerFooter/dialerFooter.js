import { LightningElement ,api} from 'lwc';

export default class DialerFooter extends LightningElement {
    @api dispositions;
    @api breakOptions;
    @api processSettings;
    @api selectedSection;
    
    
    // activeSection = 'phone'; // Default active section

    get phoneTabClass() {
        return `footer-section ${this.selectedSection === 'phone' ? 'active' : ''}`;
    }

    get generalInfoTabClass() {
        return `footer-section ${this.selectedSection === 'generalinfo' ? 'active' : ''}`;
    }

    handlePhoneClick() {
        this.dispatchEvent(new CustomEvent('sectionselect', {
            detail: { section: 'phone' }
        }));
    }

    handleGeneralInfoClick() {
        this.dispatchEvent(new CustomEvent('sectionselect', {
            detail: { section: 'generalinfo' }
        }));
    }
}