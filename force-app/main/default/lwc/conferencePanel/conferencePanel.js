import { LightningElement, track ,api} from 'lwc';

const noopLogger = () => {};
const CALL_STATUS = {
    IDLE: 'IDLE',
    ONCALL: 'ONCALL',
    HOLD: 'HOLD'
};

export default class ConferencePanel extends LightningElement {
    @api dispositions;
    @api breakOptions;
    @api processSettings;
    @track lines = [
        { id: 1, status: CALL_STATUS.ONCALL, type: 'external', phoneNumber: '9302720562', isExpanded: true },
        { id: 2, status: CALL_STATUS.IDLE, type: 'external', phoneNumber: '', isExpanded: false },
        { id: 3, status: CALL_STATUS.IDLE, type: 'external', phoneNumber: '', isExpanded: false },
        { id: 4, status: CALL_STATUS.IDLE, type: 'external', phoneNumber: '', isExpanded: false },
        { id: 5, status: CALL_STATUS.IDLE, type: 'external', phoneNumber: '', isExpanded: false },
    ];

    handleRefresh() {
        noopLogger('Refreshing conference panel');
    }

    handleClose() {
        noopLogger('Closing conference panel');
    }

    handleConference() {
        noopLogger('Starting conference');
    }

    handleExitConference() {
        noopLogger('Exiting conference');
    }

    handleTransfer() {
        noopLogger('Initiating transfer');
    }

    // toggleLineExpansion(event) {
    //     const lineId = parseInt(event.currentTarget.dataset.id, 10);
    //     this.lines = this.lines.map(line => ({
    //         ...line,
    //         isExpanded: line.id === lineId
    //     }));
    // }

    toggleLineExpansion(event) {
        const lineId = parseInt(event.currentTarget.dataset.id, 10);
        this.lines = this.lines.map(line =>
            line.id === lineId
                ? { ...line, isExpanded: !line.isExpanded }
                : line
        );
    }
    
    
    
    

    handleAnswerCall(lineId) {
        this.lines = this.lines.map(line =>
            line.id === lineId
                ? { ...line, status: CALL_STATUS.ONCALL }
                : line
        );
    }

    handleHoldCall(lineId) {
        this.lines = this.lines.map(line =>
            line.id === lineId
                ? {
                    ...line,
                    status: line.status === CALL_STATUS.HOLD ? CALL_STATUS.ONCALL : CALL_STATUS.HOLD
                }
                : line
        );
    }

    handleHangupCall(lineId) {
        this.lines = this.lines.map(line =>
            line.id === lineId
                ? { ...line, status: CALL_STATUS.IDLE, phoneNumber: '' }
                : line
        );
    }

    handleTransferCall(lineId) {
        noopLogger('Transferring call on line', lineId);
    }

    handleTypeChange(event) {
        const lineId = parseInt(event.target.dataset.id, 10);
        const type = event.target.value;
        this.lines = this.lines.map(line =>
            line.id === lineId
                ? { ...line, type }
                : line
        );
    }

    handlePhoneNumberChange(event) {
        const lineId = parseInt(event.target.dataset.id, 10);
        const phoneNumber = event.target.value;
        this.lines = this.lines.map(line =>
            line.id === lineId
                ? { ...line, phoneNumber }
                : line
        );
    }

    endAllCalls() {
        this.lines = this.lines.map(line => ({
            ...line,
            status: CALL_STATUS.IDLE,
            phoneNumber: ''
        }));
    }

    get formattedLines() {
        return this.lines.map(line => ({
            ...line,
            itemClass: `slds-line-item ${line.status.toLowerCase()}`,
            statusClass: `slds-line-item__status ${line.status.toLowerCase()}`,
            expandIcon: line.isExpanded ? 'utility:chevrondown' : 'utility:chevronright',
            radioName: `type-${line.id}`,
            isInternal: line.type === 'internal',
            isExternal: line.type === 'external',
            isIdle: line.status === CALL_STATUS.IDLE,
            isOnCall: line.status === CALL_STATUS.ONCALL,
            isHold: line.status === CALL_STATUS.HOLD
        }));
    }
}