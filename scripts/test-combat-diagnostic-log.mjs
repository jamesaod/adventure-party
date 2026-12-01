import assert from 'node:assert/strict';
import {createDiagnosticLog} from '../js/combat-diagnostic-log.mjs';
let now=0;const log=createDiagnosticLog({now:()=>now,limit:4});const end=log.begin('walk',{unit:'carl'});assert.equal(log.snapshot().active.length,1);now=650;end();end();assert.equal(log.snapshot().active.length,0);assert.equal(log.snapshot().entries.at(-1).detail.ms,650);
log.error(new Error('example'),'test');assert.match(log.snapshot().entries.at(-1).detail.stack,/example/);
for(let i=0;i<10;i++)log.record('sample',{i});assert.equal(log.snapshot().entries.length,4);assert.equal(log.snapshot().entries[0].detail.i,6);
const circular={};circular.self=circular;log.record('bad',circular);assert.doesNotThrow(()=>JSON.stringify(log.snapshot()));
log.record('large',{text:'a'.repeat(20000)});assert.equal(log.snapshot().entries.at(-1).detail.text.length,1200);
console.log('PASS bounded log, unfinished spans, duration, errors, serialization and size limits');
