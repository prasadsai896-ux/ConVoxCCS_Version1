import { LightningElement, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import getProcesses from '@salesforce/apex/ConvoxSetupController.getProcesses';
import deleteProcessRecord from '@salesforce/apex/ConvoxSetupController.deleteProcessRecord';
import getQueues from '@salesforce/apex/ConvoxSetupController.getQueues';
import deleteQueueRecord from '@salesforce/apex/ConvoxSetupController.deleteQueueRecord';
import getDispositions from '@salesforce/apex/ConvoxSetupController.getDispositions';
import deleteDispositionRecord from '@salesforce/apex/ConvoxSetupController.deleteDispositionRecord';
import getBreaks from '@salesforce/apex/ConvoxSetupController.getBreaks';
import deleteBreakRecord from '@salesforce/apex/ConvoxSetupController.deleteBreakRecord';
import getUsers from '@salesforce/apex/ConvoxSetupController.getUsers';
import deleteUserRecord from '@salesforce/apex/ConvoxSetupController.deleteUserRecord';
import getSettings from '@salesforce/apex/ConvoxSetupController.getSettings';
import hasPermission from '@salesforce/customPermission/Convox_Application';
import { stripNs } from 'c/convoxNs';

const noopLogger = () => {};
const processColumns = [
    { label: 'Process Name', fieldName: 'Name', type: 'text' },
    { label: 'Process Type', fieldName: 'Process_Type__c', type: 'text' },
    { label: 'Active', fieldName: 'Active__c', type: 'boolean' },
    {
        type: 'action',
        typeAttributes: { rowActions: [{ label: 'Edit', name: 'edit' }, { label: 'Delete', name: 'delete' }] },
    },
];

const queueColumns = [
    { label: 'Queue Name', fieldName: 'Name', type: 'text' },
    { label: 'Queue Type', fieldName: 'Queue_Type__c', type: 'text' },
    { label: 'Process', fieldName: 'ProcessName', type: 'text' },
    {
        type: 'action',
        typeAttributes: { rowActions: [{ label: 'Edit', name: 'edit' }, { label: 'Delete', name: 'delete' }] },
    },
];

const dispositionColumns = [
    { label: 'Disposition Code', fieldName: 'Disposition_Code__c', type: 'text' },
    { label: 'Disposition Name', fieldName: 'Name', type: 'text' },
    { label: 'Active', fieldName: 'Active__c', type: 'boolean' },
    { label: 'Process', fieldName: 'ProcessName', type: 'text' },
    {
        type: 'action',
        typeAttributes: { rowActions: [{ label: 'Edit', name: 'edit' }, { label: 'Delete', name: 'delete' }] },
    },
];

const breaksColumns = [
    { label: 'Break Name', fieldName: 'Name', type: 'text' },
    { label: 'Break Description', fieldName: 'Break_Description__c', type: 'text' },
    { label: 'Break Time (minutes)', fieldName: 'Break_Time__c', type: 'number' },
    { label: 'Process', fieldName: 'ProcessName', type: 'text' },
    {
        type: 'action',
        typeAttributes: { rowActions: [{ label: 'Edit', name: 'edit' }, { label: 'Delete', name: 'delete' }] },
    },
];

const usersColumns = [
    { label: 'User Name', fieldName: 'Name', type: 'text' },
    { label: 'Process', fieldName: 'Process__r.Name', type: 'text' },
    { label: 'Active', fieldName: 'Active__c', type: 'boolean' },
    {
        type: 'action',
        typeAttributes: { rowActions: [{ label: 'Edit', name: 'edit' }, { label: 'Delete', name: 'delete' }] },
    },
];

const settingsColumns = [
    { label: 'ConVox URL', fieldName: 'ConVox_URL__c', type: 'url' },
    { label: 'Platform Event Receiver URL', fieldName: 'Salesforce_Platform_Event_reciever_User__c', type: 'url' },
    { label: 'Last Modified Date', fieldName: 'LastModifiedDate', type: 'date' },
    { label: 'Last Modified By', fieldName: 'LastModifiedByName', type: 'text' }
];

export default class ConvoxSetupComponent extends LightningElement {
    @track activeTab = 'process';
    @track processes;
    @track error;
    processColumns = processColumns;
    wiredProcessResult; // To hold the wired result for refreshing

    // State variables for Process tab
    @track showProcessList = true;
    @track processRecordId = null;
    @track processSearchTerm = ''; // Property to store search term

    // State variables for Queue tab
    @track showQueueList = true;
    @track queueRecordId = null;
    @track queues;
    @track queueError;
    queueColumns = queueColumns;
    wiredQueueResult; // To hold the wired result for refreshing
    @track queueSearchTerm = ''; // Property to store search term

    // State variables for Disposition tab
    @track showDispositionList = true;
    @track dispositionRecordId = null;
    @track dispositions;
    @track dispositionError;
    dispositionColumns = dispositionColumns;
    wiredDispositionResult; // To hold the wired result for refreshing
    @track dispositionSearchTerm = ''; // Property to store search term

    // State variables for Breaks tab
    @track showBreaksList = true;
    @track breakRecordId = null;
    @track breaks;
    @track breakError;
    breaksColumns = breaksColumns;
    wiredBreakResult; // To hold the wired result for refreshing
    @track breakSearchTerm = ''; // Property to store search term

    // State variables for Users tab
    @track showUsersList = true;
    @track userRecordId = null;
    @track users;
    @track userError;
    usersColumns = usersColumns;
    wiredUserResult; // To hold the wired result for refreshing
    @track userSearchTerm = ''; // Property to store search term

    // State variables for Settings tab
    @track showSettingsList = true;
    @track settingsRecordId = null;
    @track settings;
    @track settingsError;
    settingsColumns = settingsColumns;
    wiredSettingsResult;

    // Permission control
    @track hasPermission = hasPermission;

    connectedCallback() {
        if (!hasPermission) {
            // Redirect unauthorized users
            window.location.replace('/lightning/page/home'); // or your app's home page
        }
    }

    @wire(getProcesses) wiredProcesses(result) {
        this.wiredProcessResult = result; // Store the wired result
        if (result.data) {
            const processes = stripNs(result.data);
            this.processes = processes.filter(process =>
                (process.Name || '').toLowerCase().includes(this.processSearchTerm.toLowerCase())
            );
            this.error = undefined;
        } else if (result.error) {
            this.error = result.error;
            this.processes = undefined;
            noopLogger('Error loading processes', result.error);
        }
    }

    @wire(getQueues)
    wiredQueues(result) {
        this.wiredQueueResult = result;
        if (result.data) {
            noopLogger('Raw queue data:', result.data);

            const enrichedQueues = stripNs(result.data).map(queue => ({
                ...queue,
                ProcessName: queue.Process__r?.Name || ''
            }));

            this.queues = enrichedQueues.filter(queue =>
                queue.Name.toLowerCase().includes(this.queueSearchTerm.toLowerCase())
            );
            this.queueError = undefined;
        } else if (result.error) {
            this.queueError = result.error;
            this.queues = undefined;
            noopLogger('Error loading queues', result.error);
        }
    }

    @wire(getDispositions)
    wiredDispositions(result) {
        this.wiredDispositionResult = result;
        if (result.data) {
            const flattenedDispositions = stripNs(result.data).map(d => ({
                ...d,
                ProcessName: d.Process__r?.Name || ''
            }));

            this.dispositions = flattenedDispositions.filter(d =>
                d.Name.toLowerCase().includes(this.dispositionSearchTerm.toLowerCase())
            );
            this.dispositionError = undefined;
        } else if (result.error) {
            this.dispositionError = result.error;
            this.dispositions = undefined;
            noopLogger('Error loading dispositions', result.error);
        }
    }

    @wire(getBreaks)
    wiredBreaks(result) {
        this.wiredBreakResult = result;
        if (result.data) {
            const flattenedBreaks = stripNs(result.data).map(b => {
                noopLogger('Break_Time__c value (ms):', b.Break_Time__c);

                let minutes = 0;
                if (b.Break_Time__c) {
                    minutes = Math.floor(b.Break_Time__c / 60000);
                }

                return {
                    ...b,
                    ProcessName: b.Process__r?.Name || '',
                    Break_Time__c: minutes
                };
            });

            this.breaks = flattenedBreaks.filter(b =>
                b.Name.toLowerCase().includes(this.breakSearchTerm.toLowerCase())
            );
            this.breakError = undefined;
        } else if (result.error) {
            this.breakError = result.error;
            this.breaks = undefined;
            noopLogger('Error loading breaks', result.error);
        }
    }

    @wire(getUsers) wiredUsers(result) {
        this.wiredUserResult = result; // Store the wired result
        if (result.data) {
            // Filter users based on search term
            this.users = stripNs(result.data).map(user => ({
                ...user,
                'Process__r.Name': user.Process__r && user.Process__r.Name ? user.Process__r.Name : 'N/A'
            })).filter(user =>
                (user.Name || '').toLowerCase().includes(this.userSearchTerm.toLowerCase())
            );
            this.userError = undefined;
        } else if (result.error) {
            this.userError = result.error;
            this.users = undefined;
            noopLogger('Error loading users', result.error);
        }
    }

    @wire(getSettings)
    wiredSettings(result) {
        this.wiredSettingsResult = result;
        if (result.data) {
            this.settings = stripNs(result.data).map((row) => ({
                ...row,
                LastModifiedByName: row.LastModifiedBy?.Name || ''
            }));
            this.settingsError = undefined;
        } else if (result.error) {
            this.settingsError = result.error;
            this.settings = undefined;
            noopLogger('Error loading settings', result.error);
        }
    }

    handleTabClick(event) {
        const newTab = event.target.dataset.tab;
        
        // Only proceed if actually changing tabs
        if (this.activeTab !== newTab) {
            this.activeTab = newTab;
            
            // Reset all list views and record IDs
            this.showProcessList = true;
            this.processRecordId = null;
            this.processSearchTerm = '';
            
            this.showQueueList = true;
            this.queueRecordId = null;
            this.queueSearchTerm = '';
            
            this.showDispositionList = true;
            this.dispositionRecordId = null;
            this.dispositionSearchTerm = '';
            
            this.showBreaksList = true;
            this.breakRecordId = null;
            this.breakSearchTerm = '';
            
            this.showUsersList = true;
            this.userRecordId = null;
            this.userSearchTerm = '';
            
            this.showSettingsList = true;
            this.settingsRecordId = null;
            
            // Refresh all data
            if (this.wiredProcessResult) refreshApex(this.wiredProcessResult);
            if (this.wiredQueueResult) refreshApex(this.wiredQueueResult);
            if (this.wiredDispositionResult) refreshApex(this.wiredDispositionResult);
            if (this.wiredBreakResult) refreshApex(this.wiredBreakResult);
            if (this.wiredUserResult) refreshApex(this.wiredUserResult);
            if (this.wiredSettingsResult) refreshApex(this.wiredSettingsResult);
        }
    }

    get isProcessActive() {
        return this.activeTab === 'process';
    }

    get isQueueActive() {
        return this.activeTab === 'queue';
    }

    get isDispositionActive() {
        return this.activeTab === 'disposition';
    }

    get isBreaksActive() {
        return this.activeTab === 'breaks';
    }

    get isUsersActive() {
        return this.activeTab === 'users';
    }

    get isSettingsActive() {
        return this.activeTab === 'settings';
    }

    handleNewProcess() {
        this.showProcessList = false;
        this.processRecordId = null; // Set to null for creation
    }

    async handleProcessRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;
        const recordId = row.Id;

        switch (actionName) {
            case 'edit':
                this.showProcessList = false;
                this.processRecordId = recordId; // Set recordId for editing
                break;
            case 'delete':
                // eslint-disable-next-line no-alert
                if (confirm('Are you sure you want to delete this process?')) {
                    try {
                        await deleteProcessRecord({ processId: recordId });
                        const toastEvent = new ShowToastEvent({
                            title: 'Success',
                            message: 'Process deleted successfully!',
                            variant: 'success',
                        });
                        this.dispatchEvent(toastEvent);
                        // Refresh the list
                        refreshApex(this.wiredProcessResult);
                    } catch (err) {
                        noopLogger('Error deleting process record:', err);
                        const toastEvent = new ShowToastEvent({
                            title: 'Error deleting record',
                            message: err.body ? err.body.message : err.message,
                            variant: 'error',
                        });
                        this.dispatchEvent(toastEvent);
                    }
                }
                break;
        }
    }

    handleProcessSaved() {
        // Handle process saved event from processFormComponent
        this.showProcessList = true; // Go back to the list view
        this.processRecordId = null; // Clear recordId
        // Refresh the list
        refreshApex(this.wiredProcessResult);
    }

    handleProcessCancel() {
        // Handle cancel event from processFormComponent
        this.showProcessList = true; // Go back to the list view
        this.processRecordId = null; // Clear recordId
    }

    handleProcessError(event) {
        this.showProcessList = true;
        this.processRecordId = null;
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error',
                message: event.detail,
                variant: 'error'
            })
        );
    }

    handleNewQueue() {
        this.showQueueList = false;
        this.queueRecordId = null; // Set to null for creation
    }

    async handleQueueRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;
        const recordId = row.Id;

        switch (actionName) {
            case 'edit':
                this.showQueueList = false;
                this.queueRecordId = recordId; // Set recordId for editing
                break;
            case 'delete':
                // eslint-disable-next-line no-alert
                if (confirm('Are you sure you want to delete this queue?')) {
                    try {
                        await deleteQueueRecord({ queueId: recordId });
                        const toastEvent = new ShowToastEvent({
                            title: 'Success',
                            message: 'Queue deleted successfully!',
                            variant: 'success',
                        });
                        this.dispatchEvent(toastEvent);
                        // Refresh the list
                        refreshApex(this.wiredQueueResult);
                    } catch (err) {
                        noopLogger('Error deleting queue record:', err);
                        const toastEvent = new ShowToastEvent({
                            title: 'Error deleting record',
                            message: err.body ? err.body.message : err.message,
                            variant: 'error',
                        });
                        this.dispatchEvent(toastEvent);
                    }
                }
                break;
        }
    }

    handleQueueSaved() {
        // Handle queue saved event from queueFormComponent
        this.showQueueList = true; // Go back to the list view
        this.queueRecordId = null; // Clear recordId
        // Refresh the list
        refreshApex(this.wiredQueueResult);
    }

    handleQueueCancel() {
        // Handle cancel event from queueFormComponent
        this.showQueueList = true; // Go back to the list view
        this.queueRecordId = null; // Clear recordId
    }

    handleQueueError(event) {
        this.showQueueList = true;
        this.queueRecordId = null;
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error',
                message: event.detail,
                variant: 'error'
            })
        );
    }

    handleNewDisposition() {
        this.showDispositionList = false;
        this.dispositionRecordId = null; // Set to null for creation
    }

    async handleDispositionRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;
        const recordId = row.Id;

        switch (actionName) {
            case 'edit':
                this.showDispositionList = false;
                this.dispositionRecordId = recordId; // Set recordId for editing
                break;
            case 'delete':
                // eslint-disable-next-line no-alert
                if (confirm('Are you sure you want to delete this disposition?')) {
                    try {
                        await deleteDispositionRecord({ dispositionId: recordId });
                        const toastEvent = new ShowToastEvent({
                            title: 'Success',
                            message: 'Disposition deleted successfully!',
                            variant: 'success',
                        });
                        this.dispatchEvent(toastEvent);
                        // Refresh the list
                        refreshApex(this.wiredDispositionResult);
                    } catch (err) {
                        noopLogger('Error deleting disposition record:', err);
                        const toastEvent = new ShowToastEvent({
                            title: 'Error deleting record',
                            message: err.body ? err.body.message : err.message,
                            variant: 'error',
                        });
                        this.dispatchEvent(toastEvent);
                    }
                }
                break;
        }
    }

    handleDispositionSaved() {
        // Handle disposition saved event from dispositionFormComponent
        this.showDispositionList = true; // Go back to the list view
        this.dispositionRecordId = null; // Clear recordId
        // Refresh the list
        refreshApex(this.wiredDispositionResult);
    }

    handleDispositionCancel() {
        // Handle cancel event from dispositionFormComponent
        this.showDispositionList = true; // Go back to the list view
        this.dispositionRecordId = null; // Clear recordId
    }

    handleDispositionError(event) {
        this.showDispositionList = true;
        this.dispositionRecordId = null;
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error',
                message: event.detail,
                variant: 'error'
            })
        );
    }

    handleNewBreak() {
        this.showBreaksList = false;
        this.breakRecordId = null; // Set to null for creation
    }

    async handleBreakRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;
        const recordId = row.Id;

        switch (actionName) {
            case 'edit':
                this.showBreaksList = false;
                this.breakRecordId = recordId; // Set recordId for editing
                break;
            case 'delete':
                // eslint-disable-next-line no-alert
                if (confirm('Are you sure you want to delete this break?')) {
                    try {
                        await deleteBreakRecord({ breakId: recordId });
                        const toastEvent = new ShowToastEvent({
                            title: 'Success',
                            message: 'Break deleted successfully!',
                            variant: 'success',
                        });
                        this.dispatchEvent(toastEvent);
                        // Refresh the list
                        refreshApex(this.wiredBreakResult);
                    } catch (err) {
                        noopLogger('Error deleting break record:', err);
                        const toastEvent = new ShowToastEvent({
                            title: 'Error deleting record',
                            message: err.body ? err.body.message : err.message,
                            variant: 'error',
                        });
                        this.dispatchEvent(toastEvent);
                    }
                }
                break;
        }
    }

    handleBreakSaved() {
        // Handle break saved event from breaksFormComponent
        this.showBreaksList = true; // Go back to the list view
        this.breakRecordId = null; // Clear recordId
        // Refresh the list
        refreshApex(this.wiredBreakResult);
    }

    handleBreakCancel() {
        // Handle cancel event from breaksFormComponent
        this.showBreaksList = true; // Go back to the list view
        this.breakRecordId = null; // Clear recordId
    }

    handleBreakError(event) {
        this.showBreaksList = true;
        this.breakRecordId = null;
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error',
                message: event.detail,
                variant: 'error'
            })
        );
    }

    get processTabClass() {
        return 'slds-tabs_scoped__item' + (this.activeTab === 'process' ? ' slds-is-active' : '');
    }

    get queueTabClass() {
        return 'slds-tabs_scoped__item' + (this.activeTab === 'queue' ? ' slds-is-active' : '');
    }

    get dispositionTabClass() {
        return 'slds-tabs_scoped__item' + (this.activeTab === 'disposition' ? ' slds-is-active' : '');
    }

    get breaksTabClass() {
        return 'slds-tabs_scoped__item' + (this.activeTab === 'breaks' ? ' slds-is-active' : '');
    }

    get usersTabClass() {
        return 'slds-tabs_scoped__item' + (this.activeTab === 'users' ? ' slds-is-active' : '');
    }

    get settingsTabClass() {
        return this.activeTab === 'settings' ? 'slds-is-active' : '';
    }

    handleProcessSearch(event) {
        this.processSearchTerm = event.target.value;
        // Re-filter the displayed processes whenever the search term changes
        if (this.wiredProcessResult && this.wiredProcessResult.data) {
            this.processes = this.wiredProcessResult.data.filter(process =>
                process.Name.toLowerCase().includes(this.processSearchTerm.toLowerCase())
            );
        }
    }

    handleQueueSearch(event) {
        this.queueSearchTerm = event.target.value;
        // Re-filter the displayed queues whenever the search term changes
        if (this.wiredQueueResult && this.wiredQueueResult.data) {
            this.queues = this.wiredQueueResult.data.filter(queue =>
                queue.Name.toLowerCase().includes(this.queueSearchTerm.toLowerCase())
            );
        }
    }

    handleDispositionSearch(event) {
        this.dispositionSearchTerm = event.target.value;
        // Re-filter the displayed dispositions whenever the search term changes
        if (this.wiredDispositionResult && this.wiredDispositionResult.data) {
            this.dispositions = this.wiredDispositionResult.data.filter(disposition =>
                disposition.Name.toLowerCase().includes(this.dispositionSearchTerm.toLowerCase())
            );
        }
    }

    handleBreaksSearch(event) {
        this.breakSearchTerm = event.target.value;
        // Re-filter the displayed breaks whenever the search term changes
        if (this.wiredBreakResult && this.wiredBreakResult.data) {
            this.breaks = this.wiredBreakResult.data.filter(item => // Using item to avoid conflict with component property
                item.Name.toLowerCase().includes(this.breakSearchTerm.toLowerCase())
            );
        }
    }

    handleUsersSearch(event) {
        this.userSearchTerm = event.target.value;
        // Re-filter the displayed users whenever the search term changes
        if (this.wiredUserResult && this.wiredUserResult.data) {
            this.users = this.wiredUserResult.data.filter(user =>
                user.Name.toLowerCase().includes(this.userSearchTerm.toLowerCase())
            );
        }
    }

    handleNewUser() {
        this.showUsersList = false;
        this.userRecordId = null; // Set to null for creation
    }

    async handleUserRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;
        const recordId = row.Id;

        switch (actionName) {
            case 'edit':
                this.showUsersList = false;
                this.userRecordId = recordId; // Set recordId for editing
                break;
            case 'delete':
                // eslint-disable-next-line no-alert
                if (confirm('Are you sure you want to delete this user?')) {
                    try {
                        await deleteUserRecord({ userId: recordId });
                        const toastEvent = new ShowToastEvent({
                            title: 'Success',
                            message: 'User deleted successfully!',
                            variant: 'success',
                        });
                        this.dispatchEvent(toastEvent);
                        // Refresh the list
                        refreshApex(this.wiredUserResult);
                    } catch (err) {
                        noopLogger('Error deleting user record:', err);
                        const toastEvent = new ShowToastEvent({
                            title: 'Error deleting record',
                            message: err.body ? err.body.message : err.message,
                            variant: 'error',
                        });
                        this.dispatchEvent(toastEvent);
                    }
                }
                break;
        }
    }

    handleUserSaved() {
        // Handle user saved event from userFormComponent
        this.showUsersList = true; // Go back to the list view
        this.userRecordId = null; // Clear recordId
        // Refresh the list
        refreshApex(this.wiredUserResult);
    }

    handleUserCancel() {
        // Handle cancel event from userFormComponent
        this.showUsersList = true; // Go back to the list view
        this.userRecordId = null; // Clear recordId
    }

    handleUserError(event) {
        // Handle error event from userFormComponent
        const error = event.detail;
        noopLogger('Error in user form:', error);
        const toastEvent = new ShowToastEvent({
            title: 'Error',
            message: error.body ? error.body.message : error.message,
            variant: 'error',
        });
        this.dispatchEvent(toastEvent);
    }

    handleEditSettings() {
        this.showSettingsList = false;
        this.settingsRecordId = this.settings[0].Id;
    }

    handleSettingsSaved(event) {
        const savedId = event?.detail?.recordId;
        if (savedId) {
            this.settingsRecordId = savedId;
        }
        refreshApex(this.wiredSettingsResult);
    }

    handleSettingsCancel() {
        this.showSettingsList = true;
        this.settingsRecordId = null;
    }

    handleSettingsError(event) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error',
                message: event.detail.body.message,
                variant: 'error'
            })
        );
    }

    get hasSettings() {
        return Array.isArray(this.settings) && this.settings.length > 0;
    }

    handleAddSettings() {
        this.showSettingsList = false;
        this.settingsRecordId = null;
    }
}