import { LightningElement, wire } from 'lwc';
import logo from '@salesforce/resourceUrl/convox_logo';
import salesforceLogo from '@salesforce/resourceUrl/salesforce_logo';
import runChecks from '@salesforce/apex/ConvoxSetupDiagnosticsController.runChecks';
import testConnection from '@salesforce/apex/ConvoxSetupDiagnosticsController.testConnection';
import getOperationalLogs from '@salesforce/apex/ConvoxSetupDiagnosticsController.getOperationalLogs';
import timeZone from '@salesforce/i18n/timeZone';
import { refreshApex } from '@salesforce/apex';

const DEFINITIONS = [
    ['access', 'Package & access', 'Install and assign permissions'],
    ['trust', 'Network & phone security', 'Remote Site, CSP, microphone'],
    ['site', 'Salesforce Site & lookup', 'Guest access and phone fields'],
    ['connection', 'Connection settings', 'ConVox and Salesforce URLs'],
    ['mapping', 'Routing setup', 'Processes, queues and IVR'],
    ['cti', 'Users & calling', 'Map agents and choose phone'],
    ['test', 'Test & handover', 'Call, Task and optional features']
];
const LOG_COLUMNS = [
    { label: 'Time', fieldName: 'eventTime', type: 'date', typeAttributes: { year:'numeric', month:'short', day:'2-digit', hour:'2-digit', minute:'2-digit', second:'2-digit', timeZone }, sortable:true },
    { label: 'Module', fieldName: 'module' }, { label: 'Operation', fieldName: 'operation' },
    { label: 'Status', fieldName: 'status' }, { label: 'HTTP', fieldName: 'httpStatus', type: 'number' }, { label: 'Agent / User', fieldName: 'agent' },
    { label: 'Batch / Call Reference', fieldName: 'reference' }, { label: 'Message', fieldName: 'message', wrapText:true },
    { type: 'button', typeAttributes: { label: 'Request / response', name: 'viewApiLog', disabled: { fieldName: 'noApiDetails' } } }
];

export default class SfdcSetupGuide extends LightningElement {
    logoUrl = logo;
    salesforceLogoUrl = salesforceLogo;
    // The packaged label is frozen at build time and can become stale after an
    // upgrade. Salesforce Installed Packages is the source of truth at runtime.
    packageVersion = 'shown in Installed Packages';
    section = 'guide';
    step = 'access';
    completed = false;
    diagnostics;
    diagnosticsError;
    wiredResult;
    wiredLogsResult;
    operationalLogs = [];
    selectedApiLog;
    logsError;
    logSearch = '';
    logModule = '';
    logStatus = '';
    logAgent = '';
    logFrom = '';
    logTo = '';
    logColumns = LOG_COLUMNS;
    connection;
    testingConnection = false;

    @wire(runChecks)
    wiredDiagnostics(result) {
        this.wiredResult = result;
        if (result.data) {
            this.diagnostics = result.data;
            this.diagnosticsError = undefined;
        } else if (result.error) {
            this.diagnosticsError = 'Checks could not run. Assign Convox_setup_page and refresh.';
        }
    }
    @wire(getOperationalLogs)
    wiredLogs(result) {
        this.wiredLogsResult = result;
        if (result.data) {
            this.operationalLogs = result.data.map(row => ({ ...row, noApiDetails: !row.apiDetails }));
            this.logsError = undefined;
        } else if (result.error) {
            this.logsError = result.error?.body?.message || 'System Logs could not be loaded.';
        }
    }
    get logModuleOptions() { return this.optionsFor('module'); }
    get logStatusOptions() { return this.optionsFor('status'); }
    get logAgentOptions() { return this.optionsFor('agent'); }
    get filteredOperationalLogs() {
        const search = this.logSearch.trim().toLowerCase();
        return this.operationalLogs.filter((row) => {
            if (this.logModule && row.module !== this.logModule) return false;
            if (this.logStatus && row.status !== this.logStatus) return false;
            if (this.logAgent && row.agent !== this.logAgent) return false;
            const day = this.eventDay(row.eventTime);
            if (this.logFrom && (!day || day < this.logFrom)) return false;
            if (this.logTo && (!day || day > this.logTo)) return false;
            if (!search) return true;
            return [row.module, row.operation, row.status, row.agent, row.reference, row.message, row.apiDetails?.endpoint, row.apiDetails?.requestBody, row.apiDetails?.responseBody]
                .join(' ').toLowerCase().includes(search);
        });
    }
    get logCountLabel() { return `${this.filteredOperationalLogs.length} event${this.filteredOperationalLogs.length === 1 ? '' : 's'}`; }
    get noLogsToDownload() { return this.filteredOperationalLogs.length === 0; }
    optionsFor(field) {
        const values = [...new Set(this.operationalLogs.map((row) => row[field]).filter(Boolean))].sort();
        return [{ label: 'All', value: '' }, ...values.map((value) => ({ label: value, value }))];
    }
    eventDay(value) {
        if (!value) return '';
        return new Intl.DateTimeFormat('en-CA', { timeZone, year: 'numeric', month: '2-digit', day: '2-digit' }).format(new Date(value));
    }
    formatLogTime(value) {
        if (!value) return '';
        return new Intl.DateTimeFormat('en-IN', {
            timeZone, year: 'numeric', month: 'short', day: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit'
        }).format(new Date(value));
    }

    get steps() {
        const active = DEFINITIONS.findIndex((item) => item[0] === this.step);
        return DEFINITIONS.map((item, index) => ({
            key: item[0], label: item[1], detail: item[2],
            marker: index < active || this.completed ? '✓' : String(index + 1),
            className: `step-button${!this.completed && this.step === item[0] ? ' selected' : ''}`
        }));
    }
    get guide() { return this.section === 'guide'; }
    get showLogs() { return !this.guide; }
    get guideTabClass() { return `mode-button${this.guide ? ' active' : ''}`; }
    get diagnosticsTabClass() { return `mode-button${this.guide ? '' : ' active'}`; }
    get s0() { return !this.completed && this.step === 'access'; }
    get s1() { return !this.completed && this.step === 'trust'; }
    get s2() { return !this.completed && this.step === 'site'; }
    get s3() { return !this.completed && this.step === 'connection'; }
    get s4() { return !this.completed && this.step === 'mapping'; }
    get s5() { return !this.completed && this.step === 'cti'; }
    get s6() { return !this.completed && this.step === 'test'; }
    get finishLabel() { return this.step === 'test' ? 'Finish setup →' : 'Next step →'; }
    get connectionClass() { return `result ${this.connection && this.connection.success ? 'success' : 'failure'}`; }
    get connectionStatus() {
        if (!this.connection) return '';
        const code = this.connection.statusCode ? `HTTP ${this.connection.statusCode} · ` : '';
        return `${code}${this.connection.elapsedMs} ms · ${this.connection.host || 'Host unavailable'} · ${this.connection.message}`;
    }
    showGuide() { this.section = 'guide'; }
    showDiagnostics() { this.section = 'diagnostics'; }
    handleLogRowAction(event) {
        if (event.detail.action.name !== 'viewApiLog' || !event.detail.row.apiDetails) return;
        this.selectedApiLog = event.detail.row.apiDetails;
        this.logDetailsTrigger = event.target;
        this.focusLogDetails = true;
    }
    renderedCallback() {
        if (this.focusLogDetails) {
            this.template.querySelector('[data-close-api-log]')?.focus();
            this.focusLogDetails = false;
        }
    }
    closeLogDetails() { this.selectedApiLog = undefined; this.logDetailsTrigger?.focus(); }
    handleLogDetailsKey(event) { if (event.key === 'Escape') this.closeLogDetails(); }
    selectStep(event) { this.completed = false; this.step = event.currentTarget.dataset.step; }
    nextStep() {
        const index = DEFINITIONS.findIndex((item) => item[0] === this.step);
        if (index === DEFINITIONS.length - 1) this.completed = true;
        else this.step = DEFINITIONS[index + 1][0];
    }
    navigateConvox(event) {
        this.dispatchEvent(new CustomEvent('navigatesetup', { detail: event.currentTarget.dataset.tab, bubbles: true, composed: true }));
    }
    refresh() { return Promise.all([refreshApex(this.wiredResult), this.wiredLogsResult ? refreshApex(this.wiredLogsResult) : null]); }
    handleLogFilter(event) {
        const field = event.target.dataset.field;
        if (!field) return;
        this[field] = event.detail?.value ?? event.target.value ?? '';
    }
    downloadLogs() {
        const header = ['Time', 'Module', 'Operation', 'Status', 'Agent', 'Batch / Call Reference', 'Message', 'Direction', 'Method', 'Endpoint', 'HTTP Status', 'Elapsed ms', 'Request Headers', 'Request JSON', 'Response Headers', 'Response Body', 'Error'];
        const lines = [header, ...this.filteredOperationalLogs.map((row) => [
            this.formatLogTime(row.eventTime), row.module, row.operation, row.status, row.agent, row.reference, row.message,
            row.apiDetails?.direction, row.apiDetails?.method, row.apiDetails?.endpoint, row.httpStatus, row.apiDetails?.elapsedMs,
            row.apiDetails?.requestHeaders, row.apiDetails?.requestBody, row.apiDetails?.responseHeaders, row.apiDetails?.responseBody, row.apiDetails?.error
        ].map((value) => {
            let text = value == null ? '' : String(value);
            if (/^[\s]*[=+@-]/.test(text)) text = `'${text}`;
            return /[",\r\n]/.test(text) ? `"${text.replace(/"/g, '""')}"` : text;
        }))];
        const anchor = document.createElement('a');
        anchor.href = `data:text/csv;charset=utf-8,${encodeURIComponent(lines.map((line) => line.join(',')).join('\r\n'))}`;
        anchor.download = `ConVox-System-Logs-${new Date().toISOString().slice(0, 10)}.csv`;
        anchor.click();
    }
    async runConnectionTest() {
        this.testingConnection = true;
        this.connection = undefined;
        try { this.connection = await testConnection(); }
        catch (error) { this.connection = { success: false, elapsedMs: 0, message: 'Test could not run. Verify permissions and configuration.' }; }
        finally { this.testingConnection = false; }
    }
    downloadReport() {
        const d = this.diagnostics || {};
        const report = [
            'ConVox SFDC Readiness Report', `Generated: ${new Date().toISOString()}`, `Package: ${this.packageVersion}`,
            `ConVox URL configured: ${Boolean(d.settingsConfigured)}`, `Access token configured: ${Boolean(d.tokenConfigured)} (value redacted)`,
            `Connection health: ${this.connection ? this.connectionStatus : 'Not tested'}`,
            `Processes: ${d.processCount || 0}`, `Queues: ${d.queueCount || 0}`, `Active agents: ${d.activeAgentCount || 0}`,
            `Mapped agents: ${d.mappedAgentCount || 0}`, `Synchronized calls: ${d.synchronizedCallCount || 0}`,
            'Secrets and customer phone numbers: REDACTED', '', 'Client Approver: ____________________',
            'Approval Date: ____________________', 'Support Owner: ____________________', 'Notes: ____________________'
        ].join('\r\n');
        const anchor = document.createElement('a');
        anchor.href = `data:text/plain;charset=utf-8,${encodeURIComponent(report)}`;
        anchor.download = `ConVox-SFDC-Readiness-${new Date().toISOString().slice(0, 10)}.txt`;
        anchor.click();
    }
}