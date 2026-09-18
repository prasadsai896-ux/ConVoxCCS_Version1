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
