import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import vm from 'node:vm';
import {loadGameScripts,scriptRequestUrl,loadGameModule} from '../js/game-script-loader.mjs';
const root=new URL('../',import.meta.url);
// Reproduce an asynchronously initialized registry: later classic engine code
// must not execute while module evaluation is still suspended.
let releaseRegistry,registryReady=false;
const pendingRegistry=new Promise(resolve=>{releaseRegistry=()=>{registryReady=true;resolve({canTest:()=>true});};});
const loaded=[];
const ordered=loadGameScripts([{type:'module',src:'registry'},{type:'classic',src:'engine'}],{loadScript:async entry=>{
  if(entry.type==='module')await loadGameModule(entry.src,{importModule:()=>pendingRegistry});
  else assert.equal(registryReady,true);
  loaded.push(entry.src);
}});
await new Promise(resolve=>setImmediate(resolve));assert.deepEqual(loaded,[]);
releaseRegistry();await ordered;assert.deepEqual(loaded,['registry','engine']);
const evaluated=await loadGameModule('data:text/javascript,'+encodeURIComponent('await new Promise(r=>setTimeout(r,10));export const ready=true;'));
assert.equal(evaluated.ready,true);
await assert.rejects(loadGameModule('broken',{importModule:async()=>{throw Error('registry unavailable');}}),/registry unavailable/);
await assert.rejects(loadGameModule('stalled',{importModule:()=>new Promise(()=>{}),timeoutMs:5}),/timed out/);
const read=path=>{const text=readFileSync(new URL(path,root),'utf8');return path!=='js/combat-services.js'&&text.includes('AdventurePartyCombatServices.')?readFileSync(new URL('js/combat-services.js',root),'utf8')+'\n'+text:text;};
const html=read('index.html');
const entries=[...html.matchAll(/<script src="([^"]+)" type="text\/plain" data-game-script="(classic|module)"><\/script>/g)]
  .map(([,src,type])=>({src,type}));
// Validate dependency order without hard-coding positions for unrelated extensions.
const pathOf=entry=>entry.src.split('?')[0];
assert.ok(entries.length>40,'The complete existing engine runs behind the startup gate');
assert.equal(pathOf(entries[0]),'js/priest-spells.js');
assert.equal(pathOf(entries[1]),'js/repository-mobs.mjs');
assert.equal(pathOf(entries[2]),'js/combat-services.js');
assert(entries.some(e=>pathOf(e)==='js/adventure-party.js'));
assert(entries.findIndex(e=>pathOf(e)==='js/combat-render-frame.js')<entries.findIndex(e=>pathOf(e)==='js/adventure-party.js'));
assert.equal(pathOf(entries[3]),'js/combat-turn-flow.js');
assert(pathOf(entries.find(e=>pathOf(e)==='js/combat-missile-actions.js')));
assert(entries.some(e=>pathOf(e)==='js/combat-spell-actions.js'));
const tail=['sprite-set-runtime.mjs','combat-result-panel.js','combat-spell-results.js','combat-lighting-hooks.js','combat-environment-actions.js','combat-runtime.js','exploration-combat-hooks.js','low-poly-weapon-test.mjs','combat-diagnostics-browser.mjs','combat-diagnostic-hooks.js'];
for(let i=1;i<tail.length;i++)assert(entries.findIndex(e=>pathOf(e)==='js/'+tail[i-1])<entries.findIndex(e=>pathOf(e)==='js/'+tail[i]),'Ordered startup dependency '+tail[i]);
assert.equal(entries.find(e=>pathOf(e)==='js/sprite-set-runtime.mjs').type,'module');
const activeSources=[...html.matchAll(/<script\b([^>]*src="[^"]+"[^>]*)>/g)]
  .filter(([,attributes])=>!attributes.includes('type="text/plain"'));
const bootstraps=['js/combat-diagnostics-browser.mjs','js/game-script-loader.mjs','js/combat-backend-entry.mjs'];
assert.equal(activeSources.length,bootstraps.length,'Only the declared bootstraps bypass the ordered game gate');
for(const [,attributes]of activeSources)assert(bootstraps.some(file=>attributes.includes(file)));
const version=JSON.parse(read('js/runtime-version-manifest.json')).version;
for(const entry of entries){
  assert.equal(new URL(entry.src,'https://game.test/').searchParams.get('build'),version,'Each entry belongs to the generated runtime graph');
  if(entry.type==='classic')new vm.Script(read(pathOf(entry)),{filename:pathOf(entry)});
}

const helpers='js/r226-level3-helpers.js',systems='js/r226-level3-systems.js',casts='js/r226-level3-casts-a.js';
function spellContext(){
  const context={game:{round:1},allUnits:()=>[],getUnitEffect:()=>null,
    removeUnitEffect:()=>false,breakInvisibility:()=>false};
  for(const [,name] of read(systems).matchAll(/const r226Base\w+=AdventurePartyCombatServices.current\('([^']+)'\);/g))context[name]=()=>{};
  return vm.createContext(context);
}
// Reproduce the screenshot's exact failure using the real expiry hook and a
// missing casts-a file, rather than a substitute cleanup implementation.
const broken=spellContext();
vm.runInContext(read(helpers),broken);vm.runInContext(read(systems),broken);
assert.throws(()=>vm.runInContext('expireTimedUnitEffects()',broken),
  /r226CleanupRadiusInvisibility is not defined/);

const sequence=entries.filter(entry=>[helpers,systems,casts].includes(pathOf(entry)));
const repaired=spellContext(),attempts=[];
await loadGameScripts(sequence,{loadScript:async(entry,attempt)=>{
  const path=pathOf(entry);attempts.push([path,attempt]);
  if(path===casts&&!attempt)throw Object.assign(new Error('Simulated network failure'),{retryable:true});
  vm.runInContext(read(path),repaired,{filename:path});
}});
assert.deepEqual(attempts,[[helpers,0],[systems,0],[casts,0],[casts,1]]);
assert.doesNotThrow(()=>vm.runInContext('expireTimedUnitEffects()',repaired));
assert.equal(vm.runInContext('typeof r226CleanupRadiusInvisibility',repaired),'function');
assert.equal(vm.runInContext('typeof r226ResolveBlinkAtTurnStart',repaired),'function');

// The recovery preserves the actual radius rules (no missing-function no-op).
const source={id:'caster',alive:true},near={id:'near'},far={id:'far'},removed=[];
repaired.allUnits=()=>[source,near,far];
repaired.getUnitEffect=()=>({data:{radiusSourceUnitId:'caster'}});
repaired.getUnitById=()=>source;
repaired.unitDistance=(_source,unit)=>unit===far?2:1;
repaired.removeUnitEffect=(unit,id)=>removed.push([unit.id,id]);
repaired.log=()=>{};
vm.runInContext('r226CleanupRadiusInvisibility()',repaired);
assert.deepEqual(removed,[['far','invisibility']]);

for(const retryable of [true,false]){
  const started=[];
  await assert.rejects(loadGameScripts(sequence,{loadScript:async(entry,attempt)=>{
    const path=pathOf(entry);started.push([path,attempt]);
    if(path===systems)throw Object.assign(new Error('Cannot initialize'),{retryable});
  }}),/Cannot initialize/);
  assert.ok(!started.some(([path])=>path===casts),'No later wrapper runs after a failed prerequisite');
  assert.equal(started.filter(([path])=>path===systems).length,retryable?2:1,
    'Do not replay partially evaluated global scripts');
}
const base='https://example.test/candidate/index.html?model=blond-scale-mail-woman';
const src='js/r226-level3-casts-a.js?v=R238C171';
assert.equal(scriptRequestUrl(src,base),'https://example.test/candidate/'+src);
assert.equal(new URL(scriptRequestUrl(src,base,{attempt:1,now:123})).searchParams.get('gameScriptRetry'),'retry-123');
assert.notEqual(scriptRequestUrl(src,base,{reloadToken:'456'}),
 scriptRequestUrl(src,base,{reloadToken:'456',attempt:1,now:789}),'A retry also bypasses a failed forced-reload request');
assert.ok(html.includes('id="gameStartupReload"')&&html.includes('id="gameStartup"'));
console.log('PASS ordered engine startup, exact missing-radius-hook reproduction, safe retry, failure stop and unchanged invisibility rules');

const game=read('js/adventure-party.js');
const gateStart=game.indexOf('function createStudioSpriteLoadingGate(');
const gateCode=game.slice(gateStart,game.indexOf('\n}',gateStart)+2);
let releaseStartup;const startupReady=new Promise(resolve=>{releaseStartup=resolve;});
const timers=[];const gateContext=vm.createContext({setTimeout:fn=>{timers.push(fn);return timers.length;},clearTimeout(){}});
vm.runInContext(gateCode,gateContext);
const waiting=gateContext.createStudioSpriteLoadingGate(15000,startupReady);
assert.equal(timers.length,0,'Script retries cannot exhaust the Studio draft timeout');
releaseStartup();await startupReady;
assert.equal(timers.length,1);assert.equal(waiting.state,'pending');
waiting.finish();timers[0]();assert.equal(waiting.state,'ready');
