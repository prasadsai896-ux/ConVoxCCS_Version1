# ConVox Dialer configuration

Use this after the credential changes are deployed. Do not put the access header, JWT key, or database password in a screenshot, a ticket, or this file.

## 1. Open the app

1. Log in to the Salesforce org where the dialer is installed.
2. Open the App Launcher and select **ConvoxCCS**.
3. Open the **Convox Configuration** tab.

The user who configures the org needs the permission set **Convox_setup_page**. An agent who will take calls needs **Convox_User**. Both sets are assigned from Setup, Permission Sets, Manage Assignments.

After you install the updated `ConVox_Dialer` package version, assign those permission sets, refresh the browser, then search for **ConvoxCCS** in the App Launcher.

## 2. Integration settings

On Convox Configuration, open **Settings**.

| Field on screen | What to enter |
| --- | --- |
| ConVox URL | The ConVox base URL. Use `https` and a hostname, for example `https://convox.example.com`. A raw IP address is rejected by the form |
| Salesforce platform-event receiver user | The Salesforce user that should own status updates |
| Integration secret | The existing `sfdc_access_token` value from `/var/www/convox_sfdc.conf` on the ConVox server |

Save once with the integration secret filled in. After that save, the field is stored in the protected setting and encrypted. On later edits, leave **Integration secret** blank. A blank value keeps the secret already saved. A new settings record requires the secret.

The screen label is **Integration secret**. It is not shown again after save.

The server file and this Salesforce field must contain the same value. Do not generate a new value on only one side.

## 3. Process, queue, and user

Still on Convox Configuration:

1. Create or confirm the **Process**.
2. Create the **Queue** and attach it to that process.
3. Create the **Disposition** and **Break** values used by that process.
4. Create the **User**.
   - Map the ConVox agent to a Salesforce user.
   - Enter the agent password. Salesforce encrypts it before it is stored.
   - Assign the permission set **Convox_User** to that Salesforce user.
5. Save the user. The first successful add returns a raw agent credential from ConVox. Salesforce encrypts that value into `Agent_Credential__c`. You do not copy it into the browser.

If the agent was created before this change, open the user, save it again, and have the agent log in again. Until that login, calls from an old session fail because the session has no encrypted call credential.

## 4. Agent login

The agent opens ConvoxCCS and logs in with the ConVox user id, password, station, and WebRTC choice.

A successful login shows code **LI000**. Salesforce stores the call credential on the session in encrypted form. The browser does not receive the token.

Logout shows **LO000** when ConVox accepts the logout. Salesforce archives the session and removes it.

## 5. Agent-status receiver

ConVox posts agent status to the Salesforce Site. On the packaging org the Site is named **ConVox**, it has no path prefix, and the receiver is:

`https://deepijatelecompvtltd-dev-ed.develop.my.salesforce-sites.com/services/apexrest/ConVoxCCS/agent-status-update`

For any other org, build the URL the same way:

`https://<site-domain>/services/apexrest/ConVoxCCS/agent-status-update`

If the Site has a path prefix, put that prefix before `/services`.

The Site guest user must have the permission set **Convox_Status_Webhook_Site**. That set allows the Apex class, the custom permission `Convox_Status_Webhook`, and create/read on the platform event `AgentStatusUpdate__e`. It does not grant Edit or View All on agent or session records. The class updates the session in system mode after the permission check.

Put this URL in the ConVox Salesforce webhook setting. A post that reaches Salesforce and finds no active session returns HTTP 200 with a success message that no active session was found. HTTP 404 means the Site guest cannot reach the class, or the URL prefix is wrong.

## 6. What you do not configure in the UI

- Do not type an encryption key. The org generates it into the protected setting `Convox_Encryption_Key__c` the first time a secret is saved.
- Do not fill `ConvoxEncryptionConfig__mdt`. The Default record stays empty.
- Do not put the access header or the JWT key in a named credential or a custom label.
- Do not rotate the access header unless you change `/var/www/convox_sfdc.conf` and the Salesforce integration secret in the same step.

## 7. Scratch org and package update

| Item | Value |
| --- | --- |
| Org name | ConVoxCCS Dialer Scan |
| Alias | ConvoxScratch30 |
| Username | test-axi1qvnxfknx@example.com |
| URL | https://saas-agility-5822-dev-ed.scratch.my.salesforce.com |
| Org Id | 00DAw00000J9SAgMAN |
| Edition | Developer |
| Namespace | None |
| Status | Active |
| Created | 8 December 2026 |
| Expires | 7 January 2027 |
| Dev Hub | nithinkumar_s828@agentforce.com |

Current `force-app` and the live dialer setup are on this org. The login password was generated on 8 December 2026 and is not written here. To replace it, run `sf org generate password --target-org ConvoxScratch30`. `ConvoxScratchNew` expires on 9 December 2026. Do not use the old `ConvoxScratch` org.

Steps:

1. Open `https://saas-agility-5822-dev-ed.scratch.my.salesforce.com`.
2. Log in as `test-axi1qvnxfknx@example.com` with the generated password.
3. Open the App Launcher, select **ConvoxCCS**, then open **Convox Configuration**.
4. On Settings, confirm the ConVox URL is `https://h47.deepijatel.in`. Leave Integration secret blank so the copied token stays.
5. Open agent `saiprasad`, enter the agent password again, and save.
6. Log in to the dialer as `saiprasad` on process `SaiprasadDSA`.

For subscribers, still build a **new package version** of `ConVox_Dialer` from `fresh-main` (ancestor 1.4.0.1).
