import { createRecord, updateRecord, deleteRecord } from 'lightning/uiRecordApi';
import SESSION_OBJECT from '@salesforce/schema/Convox_User_Session__c';
import SESSION_HISTORY_OBJECT from '@salesforce/schema/Convox_User_Session_History__c';

const NS = 'ConVoxCCS__';

function isPlainObject(value) {
    return value !== null && typeof value === 'object' && !Array.isArray(value);
}

export function stripNs(value) {
    if (Array.isArray(value)) {
        return value.map((item) => stripNs(item));
    }
    if (!isPlainObject(value)) {
        return value;
    }
    const out = {};
    for (const [key, nested] of Object.entries(value)) {
        const localKey = key.startsWith(NS) ? key.substring(NS.length) : key;
        out[localKey] = stripNs(nested);
    }
    return out;
}

export function localField(record, apiName) {
    if (!record) {
        return undefined;
    }
    if (record[apiName] !== undefined && record[apiName] !== null) {
        return record[apiName];
    }
    return record[NS + apiName];
}

export function localApiName(apiName) {
    if (!apiName) {
        return apiName;
    }
    return apiName.startsWith(NS) ? apiName.substring(NS.length) : apiName;
}

export function parseApiResponse(result) {
    if (result == null) {
        return null;
    }
    if (typeof result === 'object') {
        return result;
    }
    const text = String(result).trim();
    if (!text) {
        return null;
    }
    if (!text.startsWith('{') && !text.startsWith('[')) {
        return { STATUS: 'ERROR', MESSAGE: text };
    }
    try {
        return JSON.parse(text);
    } catch (e) {
        return { STATUS: 'ERROR', MESSAGE: text };
    }
}

export function namespacedPayload(objectApiName, localValues, schemaFields) {
    const out = {};
    if (objectApiName) {
        out.sobjectType = objectApiName;
    }
    if (!localValues) {
        return out;
    }
    if (localValues.Id) {
        out.Id = localValues.Id;
    }
    if (Object.prototype.hasOwnProperty.call(localValues, 'Name')) {
        out.Name = localValues.Name;
    }
    for (const field of schemaFields || []) {
        const api = field && field.fieldApiName;
        if (!api) {
            continue;
        }
        const local = localApiName(api);
        if (Object.prototype.hasOwnProperty.call(localValues, local)) {
            out[api] = localValues[local];
        } else if (Object.prototype.hasOwnProperty.call(localValues, api)) {
            out[api] = localValues[api];
        }
    }
    return out;
}

export function toNamespacedUiFields(localValues) {
    const fields = {};
    if (!localValues) {
        return fields;
    }
    for (const [key, value] of Object.entries(localValues)) {
        if (value === undefined || value === null) {
            continue;
        }
        if (key === 'Id' || key === 'Name' || key.startsWith(NS)) {
            fields[key] = value;
        } else {
            fields[NS + key] = value;
        }
    }
    return fields;
}

export async function upsertUiRecord(objectApiName, fields) {
    const payload = { ...fields };
    delete payload.sobjectType;
    const recordId = payload.Id;
    delete payload.Id;
    if (recordId) {
        await updateRecord({ fields: { Id: recordId, ...payload } });
        return recordId;
    }
    const created = await createRecord({ apiName: objectApiName, fields: payload });
    return created.id;
}

export async function applyLoginSessionWrites(writes) {
    if (!writes) {
        return;
    }
    const archive = writes.archive || [];
    for (const item of archive) {
        if (item.history) {
            await createRecord({
                apiName: SESSION_HISTORY_OBJECT.objectApiName,
                fields: toNamespacedUiFields(item.history)
            });
        }
        if (item.sessionId) {
            await deleteRecord(item.sessionId);
        }
    }
    if (writes.newSession) {
        await createRecord({
            apiName: SESSION_OBJECT.objectApiName,
            fields: toNamespacedUiFields(writes.newSession)
        });
    }
}

export async function applyLogoutSessionWrites(writes) {
    if (!writes) {
        return;
    }
    if (writes.history) {
        await createRecord({
            apiName: SESSION_HISTORY_OBJECT.objectApiName,
            fields: toNamespacedUiFields(writes.history)
        });
    }
    if (writes.sessionId) {
        await deleteRecord(writes.sessionId);
    }
}

export async function patchSession(sessionId, localFields) {
    if (!sessionId) {
        throw new Error('Session Id is missing');
    }
    await updateRecord({ fields: { Id: sessionId, ...toNamespacedUiFields(localFields) } });
}
