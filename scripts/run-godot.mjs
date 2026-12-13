// Main development entry. Browser source and the legacy engine remain preserved.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';import {spawnSync} from 'node:child_process';
import {verifyToolchain,toolsRoot,developmentProject,developmentEngine} from './godotjs-battlefield/development.mjs';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const config=JSON.parse(fs.readFileSync(path.join(root,'.local/godot.json'))),mode=process.argv[2]||'play';
function run(exe,args,options={}){const result=spawnSync(exe,args,{cwd:root,stdio:'inherit',windowsHide:true,...options});if(result.error)throw result.error;if(result.status!==0)throw Error('Command failed: '+exe+' ('+result.status+')');return result;}
if(mode==='legacy'){run(process.execPath,['scripts/run-godot-legacy.mjs',...process.argv.slice(3)]);process.exit(0);}
const lock=verifyToolchain();
if(config.backend!=='godotjs'||path.resolve(config.project)!==path.resolve(developmentProject))throw Error('Development configuration mismatch');
if(path.resolve(config.executable)!==path.resolve(developmentEngine('editor',true)))throw Error('Use the pinned engine executable');
if(!['play','graph','baseline-trial','gpu-trial','editor','fallback','prepare','verify','package','test','test-gpu','script','assets'].includes(mode))throw Error('Use play, editor, fallback, prepare, verify, package, test, test-gpu, script <resource>, assets, or legacy <mode>');
console.log('DEV-JS-24.106 | Godot '+lock.godot+' / GodotJS '+lock.godotJS+' | '+config.project);
if(mode==='verify')process.exit(0);
if(mode==='assets'){run(process.execPath,['scripts/build-godot-assets.mjs']);run(process.execPath,['scripts/godotjs-battlefield/prepare.mjs','--development']);process.exit(0);}
if(mode==='package'){run(process.execPath,['scripts/godotjs-battlefield/package.mjs','--development']);process.exit(0);}
run(process.execPath,['scripts/godotjs-battlefield/prepare.mjs','--development']);
if(mode==='prepare')process.exit(0);
const env={...process.env,ADVENTURE_SNOW_NODE:config.node};
if(mode==='test'||mode==='test-gpu'){
 for(const [script,marker] of [['combat_camera_test.gd','COMBAT_CAMERA_PASS'],['snow_js_parity_test.gd','SNOW_GODOTJS_PARITY_PASS'],['snow_source_parity_test.gd','SNOW_SOURCE_PARITY_PASS'],['snow_regression_test.gd','SNOW_REGRESSION_PASS'],['combat_timing_test.gd','TIMING_GATE_PASS']]){
  const result=run(config.executable,['--path',config.project,'--script','res://'+script],{env,stdio:'pipe',encoding:'utf8',timeout:180000,maxBuffer:8*1024*1024});
  const log=result.stdout+result.stderr;process.stdout.write(log);if(!log.includes(marker)||/SCRIPT ERROR|ERROR:|WARNING:/.test(log))throw Error('Development gate failed: '+script);
 }
}else{
 const args=['--path',config.project];if(mode==='editor')args.push('--editor');
 if(mode==='script'){if(!process.argv[3])throw Error('Missing script resource');args.push('--script',process.argv[3]);if(process.argv.length>4)args.push('--',...process.argv.slice(4));}
 if(mode==='graph')args.push('--','--mob-graph');
 if(mode==='baseline-trial')args.push('--','--snow-baseline-trial');
 if(mode==='gpu-trial')args.push('--','--snow-gpu-authority-trial');
 if(mode==='fallback')args.push('--','--snow-node-comparison');
 run(config.executable,args,{env});
}
