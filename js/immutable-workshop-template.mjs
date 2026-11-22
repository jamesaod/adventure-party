// Only validated, privately cloned runtime templates enter this pool.
const templates=new WeakSet();
const identities=new WeakMap();let nextIdentity=0;
// Session-local appearance caches consume only these validated, frozen objects.
// Replacements get a fresh identity even when the published MOB ID is unchanged.
export const workshopTemplateIdentity=value=>identities.get(value);
export function sealWorkshopTemplate(value){const seen=new WeakSet();function freeze(o){if(!o||typeof o!=='object'||seen.has(o))return;seen.add(o);for(const v of Object.values(o))freeze(v);Object.freeze(o);}freeze(value);templates.add(value);if(!identities.has(value))identities.set(value,`runtime-workshop-${++nextIdentity}`);return value;}
export const isSharedWorkshopTemplate=value=>!!value&&templates.has(value);
