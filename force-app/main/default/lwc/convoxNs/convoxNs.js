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
