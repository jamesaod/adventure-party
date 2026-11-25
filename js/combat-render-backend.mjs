// Backend selection belongs to the existing combat entry, not a second game.
export function combatRenderBackend(search=''){
 const value=new URLSearchParams(search).get('combatRenderer');
 if(value!==null&&value!=='webgl'&&value!=='webgpu')throw Error(`Unknown combat renderer: ${value}`);
 return value||'webgl';
}
export function combatRendererModule(backend){
 if(backend==='webgl')return './combat-webgl.mjs?v=scroll-pacing1';
 if(backend==='webgpu')return './combat-webgpu.mjs?v=port1';
 throw Error(`Unknown combat renderer: ${backend}`);
}
export function combatBackendEntry(href,backend){
 combatRendererModule(backend);
 const url=new URL(href);url.pathname=url.pathname.replace(/[^/]*$/,'index.html');
 url.searchParams.set('combatRenderer',backend);url.searchParams.set('combatSetup','1');url.hash='';return url.href;
}
