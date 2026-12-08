# ConVox Dialer: what changed and how it was fixed

This note covers the Salesforce package, the packaging org, and the ConVox server at 192.168.0.184. It does not include live passwords, tokens, or encryption keys. The old scratch org is removed; a new `ConVox_Dialer` package version must be built from current source.

## What was wrong

Sensitive values were stored in normal Salesforce fields that an admin, a report, or a Lightning page could read. Those values included the ConVox access header, the session cookie, the agent password, and the call credential. Some of those values were also sent back to the browser. The agent-status receiver on the Salesforce Site returned 404 because the guest user could not run the Apex class. Several screens (call history, QA, live agents, BCT, DNC, IVR, incoming-call lookup) were still in the packaging org even though they are not used.

## How credentials are stored now

| Value | Where it lives now | How it is protected |
| --- | --- | --- |
| ConVox access header | Protected hierarchy setting `Convox_Encryption_Key__c.Access_Token__c` | Encrypted in Apex before save |
| Session cookie | `Convox_Encryption_Key__c.Session_Cookie__c` | Same |
| Encryption key | `Convox_Encryption_Key__c.Key__c` | Generated in that org. Not included in source |
| Optional key override | Protected custom metadata `ConvoxEncryptionConfig__mdt.Encryption_Key__c` | The Default record included in the package is empty. Apex reads it first and uses the setting when it is blank |
| Agent login secret | `Convox_User__c.Agent_Credential__c` (long text, 32,768) | Encrypted with AES-256. Prefix `v3:` |
| Call credential | `convox_user_session__c.Call_Credential__c` (long text, 32,768) | Same. Decrypted only when Apex places a call |
| Agent password | `Convox_User__c.Convox_Password__c` | Still reversible. Encrypted before save. The browser never receives the ciphertext |

Encryption uses `Crypto.encryptWithManagedIV` with AES-256. Older `v2:` values can still be decrypted. Apex decrypts a value only when it must call ConVox. Lightning components receive success codes and messages, not secrets.

The public fields below were deleted from source and from the packaging org:

- `ConvoxCustomConfig__c.ConvoxCCS_Access_token__c`
- `ConvoxCustomConfig__c.Session_Cookie__c`
- `Convox_User__c.convox_access_token__c`
- `convox_user_session__c.JWT_accesstoken__c`
- `Convox_User_Session_History__c.JWT_accesstoken__c`

The protected setting still has its own `Session_Cookie__c` and `Access_Token__c`. Those are not the deleted public fields.

Permission sets no longer grant the old secret fields. Neither setup admins nor agents can read `Agent_Credential__c` or `Call_Credential__c`. Setup can edit `Convox_Password__c` so the password save can run in user mode.

## Salesforce files that carry the fix

| Area | Files |
| --- | --- |
| Encryption | `force-app/main/default/classes/PasswordEncryptionUtil.cls` |
| Settings and header | `force-app/main/default/classes/ConvoxSettingsUtil.cls`, `ConvoxCustomSettingsTriggerHandler.cls` |
| Login and logout | `force-app/main/default/classes/loginController.cls` |
| Calls | `force-app/main/default/classes/CallControlHandler.cls` |
| Agent save | `force-app/main/default/classes/ConvoxUserController.cls`, `ConvoxSetupController.cls` |
| Settings screen | `force-app/main/default/lwc/settingsFormComponent/` |
| Agent screen | `force-app/main/default/lwc/userFormComponent/` |
| Protected setting | `force-app/main/default/objects/Convox_Encryption_Key__c/` |
| Metadata key | Removed. Apex does not read `ConvoxEncryptionConfig__mdt`. |
| Credential fields | `Convox_User__c.Agent_Credential__c`, `convox_user_session__c.Call_Credential__c` |
| Who can see them | `force-app/main/default/permissionsets/Convox_setup_page.permissionset-meta.xml` |
| Site guest | `force-app/main/default/permissionsets/Convox_Status_Webhook_Site.permissionset-meta.xml`, `AgentStatusUpdateResource.cls` |

Login writes the encrypted call credential in Apex and strips `auth_token` from the response. Logout strips `auth_token`, `access_token`, `password`, `token`, `jwtToken`, and `sessionKey` from the JSON that the browser sees. The ConVox HTTP body still sends the keys `password` and `access_token`, because that is the server API.

## Server changes

These files on 192.168.0.184 were updated and should not be reverted:

- `/var/www/convox_sfdc.conf` is mode 640, owner root, group www-data. It holds the access header, the JWT key, and `jwt_ttl`.
- PHP reads that file through `secret_config.php`. `TokenManager.php` issues a JWT that includes an expiry and compares the access header with `hash_equals`.
- New agent passwords are stored with bcrypt. An old stored hash still matches if Salesforce sends that same hash back.
- Add-user returns the raw credential once. Salesforce must encrypt that raw value and send the raw value again on the next login.
- The status webhook sends time as `yyyy-MM-dd HH:mm:ss`.
- Two Node processes run under PM2: `salesforce-agent-status-webhook` and `salesforce-incoming-call-lookup`.

The shared access-header value was not rotated. Salesforce and `convox_sfdc.conf` must stay on the same existing value.

## Database and org data

Salesforce:

- Existing settings were copied into the protected setting before the public secret fields were deleted.
- There were no ConVox agent rows in the packaging org, so no agent password was migrated. A real agent created before `Agent_Credential__c` must be saved again, then the agent must log in again. An old session cannot place a call until that login.
- The packaging org Site named ConVox is active and has no path prefix. A status post to that Site now returns HTTP 200. The guest user can run the webhook class and publish the platform event. The guest user is not given Edit or View All on business objects.

Server database:

- Agent password checks accept the existing bcrypt value.
- No live database password is written in this project.

## What was removed because it is not used

Removed from the packaging org, not from the ConVox server APIs that login and calling still need:

- `process_saving` and the unused process-create screens
- DNC upload, IVR controller, and saved-report controller
- Incoming-call lookup REST class
- Call history, reports, dashboard, missed calls, and lead-call screens
- QA object, QA controller, recording player, and the QA panel on the Task page
- Live agents
- BCT object, automation rule, trigger, tab, and the BCT test on the setup guide

The agent-status webhook still creates and updates the Salesforce Task. It no longer writes a QA result.

Click-to-call was left in place, including the incoming-lookup settings for Lead, Contact, and Account.

## Orgs

| Org | Role |
| --- | --- |
| Packaging org `PavanOrg` | Namespace `ConVoxCCS`. Source, field deletes, Site webhook, and unused-feature deletes were applied here |
| Package `ConVox_Dialer` | New package version must be built from current `force-app` on `fresh-main` (ancestor 1.4.0.1) |
| Scratch org `ConvoxScratch30` | Org ConVoxCCS Dialer Scan. No namespace. Username test-axi1qvnxfknx@example.com. URL https://saas-agility-5822-dev-ed.scratch.my.salesforce.com. Org Id 00DAw00000J9SAgMAN. Active. Created 8 December 2026. Expires 7 January 2027. Login password generated 8 December 2026 and not stored here. Replaces `ConvoxScratchNew`, which expires 9 December 2026 |
| Old scratch org `ConvoxScratch` | Do not use |

Subscriber orgs still have the old public secret fields until the new package version is built and installed.
