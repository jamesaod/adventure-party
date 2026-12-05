// Workshop catalogs and timeline models use JSON-compatible records only.
// Run before source modules that clone catalog records during initialization.
globalThis.structuredClone??=value=>value===undefined?undefined:JSON.parse(JSON.stringify(value));
