import { LightningElement, track ,api} from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class ContactDialer extends LightningElement {
  @track phoneNumber = '';
  @track showPopup = false;
  @track popupMessage = '';
  @api agentStatus;
  @api dispositions;
  @api breakOptions;
  @api processSettings;

  buttons = [
    { label: '1', value: '1' },
    { label: '2', value: '2' },
    { label: '3', value: '3' },
    { label: '4', value: '4' },
    { label: '5', value: '5' },
    { label: '6', value: '6' },
    { label: '7', value: '7' },
    { label: '8', value: '8' },
    { label: '9', value: '9' },
    { label: '⌫', value: 'backspace' },
    { label: '0', value: '0' },
    { label: '🗑️', value: 'clear' }
  ];

  handleButtonClick(event) {
    const value = event.currentTarget.dataset.value;
    if (!value) {
      return;
    }

    if (value === 'backspace') {
      this.phoneNumber = this.phoneNumber.slice(0, -1);
    } else if (value === 'clear') {
      this.phoneNumber = '';
    } else if (this.phoneNumber.length < 10) {
      this.phoneNumber += value;
    } else {
      this.showPopupMessage('You can only enter a maximum of 10 digits.');
    }
  }

  handleInputChange(event) {
    const input = event.target.value.replace(/\D/g, '');

    if (input.length > 10) {
      this.showPopupMessage('You can only enter a maximum of 10 digits.');
    } else {
      this.phoneNumber = input;
    }
  }

  triggerMakeCall() {
    const status = this.agentStatus || sessionStorage.getItem('agentStatus');
    if (status !== 'IDLE') {
      this.dispatchEvent(new ShowToastEvent({
        title: 'Error',
        message: 'Call can\'t be placed. Agent is not in IDLE mode.',
        variant: 'error'
      }));
      return;
    }

    if (this.phoneNumber.length === 10) {
      this.dispatchEvent(new CustomEvent('makecall', {
        detail: {
          phoneNumber: this.phoneNumber
        }
      }));
    } else {
      this.dispatchEvent(new ShowToastEvent({
        title: 'Error',
        message: 'Please enter a valid 10-digit phone number.',
        variant: 'error'
      }));
    }
  }

  // Shows a popup message
  showPopupMessage(message) {
    this.popupMessage = message;
    this.showPopup = true;

    setTimeout(() => {
      this.showPopup = false;
      this.popupMessage = '';
    }, 3000);
  }

  // Prevents non-numeric input in the input field
  renderedCallback() {
    const input = this.template.querySelector('.phone-input');
    if (input && !input._keydownListenerAttached) {
      input.addEventListener('keydown', (event) => {
        // Allow: Backspace, Delete, Tab, Escape, Enter, and Arrow keys
        if (
          ['Backspace', 'Delete', 'Tab', 'Escape', 'Enter', 'ArrowLeft', 'ArrowRight'].includes(event.key)
        ) {
          return;
        }

        // Block non-digit keys
        if (!/^\d$/.test(event.key)) {
          event.preventDefault();
        }
      });
      input._keydownListenerAttached = true; // Prevent duplicate listeners
    }
  }
}