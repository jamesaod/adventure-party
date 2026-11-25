import {combatRenderBackend,combatBackendEntry} from './combat-render-backend.mjs';
const backend=combatRenderBackend(location.search);
await window.adventurePartyGameStartup.ready;
if(backend==='webgpu'){
 document.title='Combat WebGPU Test — Adventure Party';
 const heading=document.querySelector('#combatConditionsScreen h1');
 heading.textContent='Combat Conditions — WebGPU Test';
 const note=document.createElement('p');note.id='combatWebgpuMigrationStatus';note.setAttribute('role','status');
 note.textContent='WebGPU test build. Uses the original combat system; visual differences and unfinished rendering features remain.';
 const back=document.createElement('a');back.href=combatBackendEntry(location.href,'webgl');back.textContent='Open WebGL combat';
 note.append(' ',back);heading.after(note);
}
if(new URLSearchParams(location.search).get('combatSetup')==='1')window.adventurePartySpriteSets.openSetup();
