import { LightningElement , track ,wire} from 'lwc';
import getDispositionsByProcess from '@salesforce/apex/FetchProcessDetails.getDispositionsByProcess';
import getBreaksByProcess from '@salesforce/apex/FetchProcessDetails.getBreaksByProcess';
import getProcessSettings from '@salesforce/apex/FetchProcessDetails.getProcessSettings';   
import makeOutboundCall from '@salesforce/apex/CallControlHandler.makeOutboundCall';
import getUserSettings from '@salesforce/apex/FetchProcessDetails.getUserSettings';
import endCall from '@salesforce/apex/CallControlHandler.endCall';
import { subscribe, unsubscribe, onError, setDebugFlag } from 'lightning/empApi';
import getSessionData from '@salesforce/apex/FetchProcessDetails.getSessionData';
import searchByPhoneNumber from '@salesforce/apex/PhoneNumberSearchController.searchByPhoneNumber';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import { CurrentPageReference } from 'lightning/navigation';
import { stripNs, parseApiResponse } from 'c/convoxNs';
import { createRecord } from 'lightning/uiRecordApi';


const noopLogger = () => {};
export default class DialerWidget extends NavigationMixin(LightningElement) {

       @track dispositions = [];
       @track breakOptions = [];
       @track processSettings;
       @track userSettings;
       @track callHitReferenceNo;
       @track activeCallNumber;
       @track userSettings;
       @track  onBreak;
       @track holdFlag;  
       @track muteFlag;
       @track  breakName;
       @track   callMode;
       @track   lastUpdatedTime;

        @track _agentStatus = null;
        pageRef;
        subscription = null;
        subscriptions = [];
        channelNames = ['/event/ConVoxCCS__AgentStatusUpdate__e', '/event/AgentStatusUpdate__e'];

        @wire(CurrentPageReference)
        setCurrentPageReference(pageRef) {
            this.pageRef = pageRef;
        }

        set agentStatus(value) {
            noopLogger('DialerWidget: Setting agent status to:', value);
            this._agentStatus = value;
            sessionStorage.setItem('agentStatus', value || '');
            const headerComponent = this.template.querySelector('c-dialer-header');
            if (headerComponent) {
                headerComponent.agentStatus = value;
            }
        }
        get agentStatus() {
            return this._agentStatus;
        }

    sanitize(str) {
        return str ? str.replace(/[<>&'"/]/g, c => ({
            '<': '&lt;', '>': '&gt;', '&': '&amp;', '\'': '&#39;', '"': '&quot;', '/': '&#x2F;'
        }[c])) : '';
    }

  readStored(key) {
    return sessionStorage.getItem(key) || localStorage.getItem(key) || '';
  }

  async connectedCallback() {
    this.process = this.sanitize(this.readStored('process'));
    // Do not HTML-escape agent id — it is used on ConVox API callouts.
    this.userId = this.readStored('userId');
    await this.fetchProcessDetails();
    await this.fetchSessionData();
    this.registerErrorListener();
    this.subscribeToPlatformEvent();
    if (this._pollIntervalId) {
      clearInterval(this._pollIntervalId);
    }
    this._pollIntervalId = setInterval(() => {
      this.fetchSessionData();
    }, 8000);
    
    // Add global click event listener for phone numbers
    // document.addEventListener('click', this.handleGlobalClick.bind(this));

   
  }

  disconnectedCallback() {
    this.unsubscribeToPlatformEvent();
    // Remove global click event listener
    document.removeEventListener('click', this.handleGlobalClick.bind(this));
    // Clear polling interval
    if (this._pollIntervalId) {
      clearInterval(this._pollIntervalId);
      this._pollIntervalId = null;
    }
  }

  registerErrorListener() {
    onError(error => {
      noopLogger('Received error from platform event:', JSON.stringify(error));
    });
  }

  subscribeToPlatformEvent() {
    if (this.subscriptions && this.subscriptions.length) {
      return;
    }
    this.channelNames.forEach((channelName) => {
      subscribe(channelName, -1, (message) => {
        const payload = message && message.data ? message.data.payload : message;
        this.handleAgentStatusUpdate(payload);
      })
      .then(response => {
        this.subscription = response;
        this.subscriptions = [...(this.subscriptions || []), response];
      })
      .catch(() => {});
    });
  }

  unsubscribeToPlatformEvent() {
    (this.subscriptions || []).forEach((sub) => {
      unsubscribe(sub, () => {});
    });
    this.subscriptions = [];
    this.subscription = null;
  }

  applyAgentStatus(status, reason) {
    const nextStatus = status || '';
    this.agentStatus = nextStatus;
    this.onBreak = ['BREAK', 'MISSED', 'FIRSTLOGIN'].includes(nextStatus);
    if (nextStatus === 'BREAK') {
      this.breakName = reason;
    } else if (nextStatus === 'MISSED') {
      this.breakName = 'MISSED';
    } else if (nextStatus === 'FIRSTLOGIN') {
      this.breakName = 'FIRSTLOGIN';
    } else {
      this.breakName = reason;
    }
  }

  handleAgentReady(event) {
    const status = event && event.detail && event.detail.status ? event.detail.status : 'IDLE';
    const reason = event && event.detail ? event.detail.reason : '';
    this.applyAgentStatus(status, reason);
    if (status === 'IDLE') {
      this.onBreak = false;
      this.selectedSection = 'phone';
    }
  }

  handleAgentStatusUpdate(message) {
    const payload = stripNs(message || {});
    const incomingId = String(payload.Agent_Id__c || '');
    const currentId = String(sessionStorage.getItem('userId') || this.userId || '');
    if (!incomingId || incomingId !== currentId) {
      return;
    }

    this.applyAgentStatus(payload.Agent_Status__c, payload.Agent_Status_Reason__c);

    if (payload.Call_Hit_reference_Number__c) {
      sessionStorage.setItem('CallHitRefNumber', payload.Call_Hit_reference_Number__c);
      this.callHitReferenceNo = payload.Call_Hit_reference_Number__c;
    }
    if (payload.Call_Mode__c) {
      sessionStorage.setItem('CallMode', payload.Call_Mode__c);
      this.callMode = payload.Call_Mode__c;
    }
    if (payload.Mobile_Number__c) {
      sessionStorage.setItem('MobileNumber', payload.Mobile_Number__c);
      this.activeCallNumber = payload.Mobile_Number__c;
    }
    if (payload.Last_Updated_Time__c) {
      sessionStorage.setItem('LastUpdatedTime', payload.Last_Updated_Time__c);
      this.lastUpdatedTime = payload.Last_Updated_Time__c;
    }

    if (payload.Agent_Status__c === 'IDLE') {
      this.onBreak = false;
    }

    if (payload.Agent_Status__c === 'ONCALL' || payload.Agent_Status__c === 'RINGING' || payload.Agent_Status__c === 'DIALING' || payload.Agent_Status__c === 'WRAPUP') {
      if (payload.Agent_Status__c === 'RINGING') {
        this.handleSearch(payload.Mobile_Number__c);
      }
      this.callHitReferenceNo = payload.Call_Hit_reference_Number__c;
      this.activeCallNumber = payload.Mobile_Number__c;
      this.holdFlag = payload.Convox_Hold_Flag__c;
      this.muteFlag = payload.Convox_Mute_Flag__c;
      this.callMode = payload.Call_Mode__c;
      this.selectedSection = 'generalinfo';
    } else {
      this.selectedSection = 'phone';
    }
  }

  async fetchProcessDetails() {
    try {
      const [dispositions, breaks, settings, userSettings] = await Promise.all([
        getDispositionsByProcess({ processName: this.process }),
        getBreaksByProcess({ processName: this.process }),
        getProcessSettings({ processName: this.process }),
        getUserSettings({ userId: this.userId })
      ]);

      this.dispositions = stripNs(dispositions);
      this.breakOptions = stripNs(breaks);
      this.processSettings = stripNs(settings);
      this.userSettings = stripNs(userSettings);
    } catch (err) {
      noopLogger('Error fetching process details:', err);
    }
  }

  async fetchSessionData() {
    try {
      const sessionData = stripNs(await getSessionData({ userId: this.userId }));
      if (sessionData) {
        this.applyAgentStatus(sessionData.Agent_Status__c, sessionData.Agent_Status_Reason__c);
        this.callHitReferenceNo = sessionData.Convox_Call_Hit_Reference_No__c;
        this.activeCallNumber = sessionData.Convox_Customer_Number__c;
        this.holdFlag = sessionData.Convox_Hold_Flag__c;
        this.muteFlag = sessionData.Convox_Mute_Flag__c;
        this.callMode = sessionData.Convox_Call_Mode__c;

        if (sessionData.Agent_Status__c === 'ONCALL' ||
            sessionData.Agent_Status__c === 'RINGING' ||
            sessionData.Agent_Status__c === 'DIALING' ||
            sessionData.Agent_Status__c === 'WRAPUP') {
          this.selectedSection = 'generalinfo';
        } else {
          this.selectedSection = 'phone';
        }

        if (sessionData.Convox_Call_Hit_Reference_No__c) {
          sessionStorage.setItem('CallHitRefNumber', sessionData.Convox_Call_Hit_Reference_No__c);
        }
        if (sessionData.Convox_Call_Mode__c) {
          sessionStorage.setItem('CallMode', sessionData.Convox_Call_Mode__c);
        }
        if (sessionData.Convox_Customer_Number__c) {
          sessionStorage.setItem('MobileNumber', sessionData.Convox_Customer_Number__c);
        }
        if (sessionData.Convox_Process_Name__c) {
          sessionStorage.setItem('process', sessionData.Convox_Process_Name__c);
          localStorage.setItem('process', sessionData.Convox_Process_Name__c);
          this.process = this.sanitize(sessionData.Convox_Process_Name__c);
        }
        if (sessionData.Convox_Last_Updated_Time__c) {
          sessionStorage.setItem('LastUpdatedTime', sessionData.Convox_Last_Updated_Time__c);
          this.lastUpdatedTime = sessionData.Convox_Last_Updated_Time__c;
        }
      }
    } catch (err) {
      noopLogger('Error fetching session data:', err);
    }
  }

    selectedSection = 'phone'; // default
   // is_conference_mode = false;
    handleFooterSelection(event) {
        const section = event && event.detail ? event.detail.section : null;
        if (section) {
            this.selectedSection = section;
        }
    }

    

    get isPhoneSelected() {
        return this.selectedSection === 'phone';
    }
    
    get isGeneralInfoSelected() {
        return this.selectedSection === 'generalinfo';
    }
    get isConferenceSelected() {
        return this.selectedSection === 'conference';
    }
makeCall(event){
    this.activeCallNumber = event.detail.phoneNumber;
    makeOutboundCall({
      userId: this.userId,
      phoneNumber: this.activeCallNumber
  }).then(result => {
      const parsedResult = parseApiResponse(result);
      if (parsedResult?.STATUS?.trim() === 'CL000') {
          this.callHitReferenceNo = parsedResult.convoxid;
          this.selectedSection = 'generalinfo';
      } else {
          let message = parsedResult?.MESSAGE || parsedResult?.message || 'Could not place the call';
          if (parsedResult?.ERRORS && typeof parsedResult.ERRORS === 'object') {
              message += ' ' + Object.values(parsedResult.ERRORS).join(' ');
          }
          this.showToast('Call failed', String(message).substring(0, 250), 'error');
      }
  }).catch(error => {
      this.showToast('Call failed', error?.body?.message || 'Could not place the call', 'error');
  });
}



endCall(event){
    noopLogger('endCall');
    const callData = (event && event.detail && event.detail.callData) ? event.detail.callData : {};
    const followupHour = callData.followupHour;
    const selectedBreak = callData.selectedBreak || '';
    // Split the time into hours and minutes
    const [hours, minutes] = followupHour ? followupHour.split(':') : ['00', '00'];
    const followupRequired = callData.followupRequired;
    const setFollowUp = followupRequired === true
        || followupRequired === 'true'
        || followupRequired === 'Yes'
        || followupRequired === 'Y';
    const userId = this.readStored('userId') || this.userId || '';
    const processName = this.readStored('process') || this.readStored('Process') || this.process || '';
    const callReferenceId = callData.callHitReferenceNo || this.callHitReferenceNo || '';
    const mobileNumber = callData.customerNumber || this.activeCallNumber || '';
  
    endCall({
        req: {
            userId,
            processName,
            callReferenceId,
            disposition: callData.disposition || 'AUTOWRAPUP',
            setFollowUp,
            callbackDate: callData.followupDate || '',
            callbackHrs: hours,
            callbackMins: minutes,
            mobileNumber
        }
    }).then(result => {
      const parsedResult = parseApiResponse(result);
      if (parsedResult?.STATUS?.trim() === 'EC000') {
            this.selectedSection = 'phone';
            this.callHitReferenceNo = '';
            this.activeCallNumber = '';
            if(selectedBreak !='')
            {
                noopLogger('selectedBreak'+selectedBreak);
                
                const child = this.template.querySelector('c-dialer-header');
                if (child) {

                    child.selectBreak(selectedBreak); 
                } else {
                    noopLogger('Child component not found');
                }
                
            }
            const today = new Date();
            const formattedDate = today.toISOString().split('T')[0]
            const sfObjectId=sessionStorage.getItem('sfObjectId');

            const taskData = {
              entityAPIName: 'Task',
              Subject: this.callMode == 'inbound' ? 'Inbound call' : 'Outbound call',
              Status: 'Completed',
              Activitydate:formattedDate,
              Priority: 'Normal',
              Description: callData.comment,
              // CallObject: '2025-05-28 12:22:22',
              Phone: mobileNumber,
              WhoId: sfObjectId,
              // OwnerId: this.userId,
              CallDisposition: callData.disposition,
          };
          sessionStorage.setItem('sfObjectId','');

          if(sfObjectId)
          {
            this.handleCreateTask(taskData);
          }
          else
          {

            const pageRef = this.pageRef;
        if (pageRef && pageRef.attributes && pageRef.attributes.recordId) {
            this.recordId = pageRef.attributes.recordId;
            noopLogger('Record ID from URL:', this.recordId);

           
             taskData.WhoId = this.recordId;
               
            
            this.handleCreateTask(taskData);
        } else {
            noopLogger('No recordId found in URL.');
        }

        

          }
          

            
        }else{
            let message = parsedResult?.MESSAGE || parsedResult?.message || 'Could not end the call';
            if (parsedResult?.ERRORS && typeof parsedResult.ERRORS === 'object') {
                message += ' ' + Object.values(parsedResult.ERRORS).join(' ');
            }
            this.showToast('End call failed', String(message).substring(0, 250), 'error');
        }
    }).catch(error => {
        const message = error?.body?.message || error?.message || 'Could not end the call';
        this.showToast('End call failed', message, 'error');
    });

}

handleSearch(phoneNumber) {
  if (!phoneNumber) {
      this.showToast('Error', 'Please enter a phone number', 'error');
      return;
  }

  searchByPhoneNumber({ 
      phoneNumber: phoneNumber,
      objectTypes: ['Lead']
  })
  .then(result => {
      noopLogger('Search result:', result); // ✅ log result to console

      if (result.length === 0) {
       
          // Open the new Lead form
          this[NavigationMixin.Navigate]({
            type: 'standard__objectPage',
            attributes: {
                objectApiName: 'Lead',
                actionName: 'new'
            },
            state: {
                defaultFieldValues: `Phone=${encodeURIComponent(phoneNumber)}`
            }
        });
      } else {
        noopLogger("pavansai");
        noopLogger(result[0].Id);
        sessionStorage.setItem('sfObjectId', result[0].Id);
       
          this.navigateToRecord(result[0].Id);
          noopLogger("pavansai2");
      }
  })
  .catch(error => {
      noopLogger('Search error:', error); // ✅ log the full error object
      const message = error?.body?.message || 
                      error?.body?.[0]?.message || 
                      error?.message || 
                      'An unexpected error occurred while searching.';
      this.showToast('Error', message, 'error');
  });
}


navigateToRecord(recordId) {
  this[NavigationMixin.Navigate]({
      type: 'standard__recordPage',
      attributes: {
          recordId: recordId,
          objectApiName: 'Lead',
          actionName: 'view'
      }
  });
}

showToast(title, message, variant) {
  this.dispatchEvent(
      new ShowToastEvent({
          title: title,
          message: message,
          variant: variant
      })
  );
}
handleCreateTask(taskData) {

  noopLogger('Task Data', JSON.stringify(taskData));
  this.showToast('Task Data', taskData, 'info');
  const fields = {
      Subject: taskData.Subject,
      Description: taskData.Description,
      Status: taskData.Status,
      Priority: taskData.Priority || 'Normal',
      CallDisposition: taskData.CallDisposition
  };
  const whoId = taskData && taskData.WhoId ? String(taskData.WhoId) : '';
  if (whoId.startsWith('003') || whoId.startsWith('00Q')) {
      fields.WhoId = whoId;
  }
  if (taskData.ActivityDate) {
      fields.ActivityDate = taskData.ActivityDate;
  }
  createRecord({ apiName: 'Task', fields })
      .then(() => {
          this.showToast('Success', 'Task updated successfully', 'success');
      })
      .catch(error => {
          this.showToast('Error', error.body && error.body.message ? error.body.message : error.message, 'error');
      });
}

handleGlobalClick(event) {
    // Check if agent is in IDLE mode
    if (this.agentStatus !== 'IDLE') {
        return;
    }

    // Find the closest element with a phone number
    const phoneElement = event.target.closest('[data-phone-number]');
    if (!phoneElement) {
        return;
    }

    const phoneNumber = phoneElement.dataset.phoneNumber;
    if (phoneNumber) {
        noopLogger('Phone number clicked:', phoneNumber);
        this.initiateCall(phoneNumber);
    }
}

async initiateCall(phoneNumber) {
    try {
        noopLogger('Initiating call to:', phoneNumber);
        const result = await makeOutboundCall({
            userId: this.userId,
            phoneNumber: phoneNumber
        });

        noopLogger('Call initiation result:', result);
        const parsedResult = parseApiResponse(result);

        if (parsedResult && parsedResult.STATUS === 'CL000') {
            this.activeCallNumber = phoneNumber;
            this.callHitReferenceNo = parsedResult.CALL_HIT_REFERENCE_NO;
            this.selectedSection = 'generalinfo';
            
            // Show success toast
            this.showToast('Success', 'Call initiated successfully', 'success');
        } else {
            this.showToast('Error', parsedResult.MESSAGE || 'Failed to initiate call', 'error');
        }
    } catch (err) {
        noopLogger('Error initiating call:', err);
        this.showToast('Error', 'Failed to initiate call', 'error');
    }
}

}