import fs from 'node:fs';
import path from 'node:path';
import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {verifyToolchain,developmentProject,developmentEngine} from './godotjs-battlefield/development.mjs';
const repo=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const out='C:/Users/james/Tools/GodotJS-development/reaction-lab-03';
verifyToolchain();
const processes=spawnSync('powershell.exe',['-NoProfile','-Command','Get-CimInstance Win32_Process | Where-Object { $_.ExecutablePath } | Select-Object -ExpandProperty ExecutablePath'],{encoding:'utf8',windowsHide:true});
if(processes.status!==0)throw Error('Cannot check running executables');
if(processes.stdout.split(/\r?\n/).some(p=>p.trim().replaceAll('\\','/').toLowerCase().startsWith(out.toLowerCase()+'/')))throw Error('Close the running reaction lab before repackaging');
function run(exe,args){const r=spawnSync(exe,args,{cwd:repo,windowsHide:true,encoding:'utf8',maxBuffer:32*1024*1024});if(r.status!==0)throw Error(r.stdout+r.stderr);return (r.stdout||'')+(r.stderr||'');}
if(!process.argv.includes('--skip-assets'))run(process.execPath,['scripts/build-native-reaction-lab.mjs']);
run(process.execPath,['scripts/run-godot.mjs','prepare']);
fs.mkdirSync(out,{recursive:true});
const config=path.join(developmentProject,'project.godot'),original=fs.readFileSync(config,'utf8');
let log;
try{
 let test=original.replace('run/main_scene="res://package_entry.tscn"','run/main_scene="res://reaction_lab.tscn"').replace(/config\/name="[^"\n]+"/,'config/name="Reaction Animation Lab - RIG-03"');
 fs.writeFileSync(config,test);
 log=run(developmentEngine(),['--headless','--path',developmentProject,'--export-release','Windows GodotJS Development',out+'/ReactionAnimationLab.exe']);
}finally{fs.writeFileSync(config,original);}
fs.writeFileSync(out+'/export.log',log);
if(/ERROR:|SCRIPT ERROR|WARNING:/.test(log))throw Error('Export diagnostics: '+out+'/export.log');
fs.copyFileSync(developmentEngine('template_release',true),out+'/ReactionAnimationLab.console.exe');
fs.cpSync(path.join(repo,'native/godot/generated/reaction-lab'),out+'/reaction-assets',{recursive:true,filter:p=>!p.endsWith('.import')});
fs.writeFileSync(out+'/rig-build.json',JSON.stringify({build:'RIG-03',date:'2026-12-07',standalone:true,models:['orc-warrior','wood-elf-archer','hill-giant'],clipsPerModel:18},null,2));
for(const [source,name] of [['LICENSE.txt','GODOT-LICENSE.txt'],['modules/GodotJS/LICENSE','GODOTJS-LICENSE.txt']])fs.copyFileSync('C:/Users/james/Tools/GodotJS-evaluation/build/godot/'+source,out+'/'+name);
console.log('REACTION_LAB_EXPORT_PASS '+out+'/ReactionAnimationLab.exe');
