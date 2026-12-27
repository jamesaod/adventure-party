import {packageExploration} from './package-exploration.mjs';
import {packageWorkshop} from '../package-native-workshop.mjs';
import fs from 'node:fs';
import {developmentRoot,developmentProject,verifyToolchain,developmentEngine,engineRoot} from './development.mjs';
const development=process.argv.includes('--development');
if(development)verifyToolchain();
import path from 'node:path';
import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
const here=path.dirname(fileURLToPath(import.meta.url)),repo=path.resolve(here,'../..');
const root='C:/Users/james/Tools/GodotJS-evaluation';
// Development tests share the normal package. Never leave a copy per test.
const dist=development?developmentRoot+'/dist':root+'/dist';
const outputIndex=process.argv.indexOf('--output-dir');
if(outputIndex>=0&&path.resolve(process.argv[outputIndex+1]||'')!==path.resolve(dist)){
 throw Error('Use the standard package directory: '+dist+'. Per-test packages accumulate complete copies of the game.');
}
// Never replace resources that a running executable may still read lazily.
if(process.platform==='win32'){
 const check=spawnSync('powershell.exe',['-NoProfile','-Command',"Get-CimInstance Win32_Process | Where-Object { $_.ExecutablePath } | Select-Object -ExpandProperty ExecutablePath"],{encoding:'utf8',windowsHide:true});
 if(check.error||check.status!==0)throw Error('Cannot verify whether the packaged game is running; package left unchanged.');
 const directory=path.resolve(dist).toLowerCase()+path.sep;
 if(check.stdout.split(/\r?\n/).some(p=>p.trim()&&path.resolve(p.trim()).toLowerCase().startsWith(directory)))throw Error('Close the running packaged game before packaging. Its resources have not been replaced.');
}
function run(exe,args){const r=spawnSync(exe,args,{stdio:'inherit',cwd:repo});if(r.status!==0)throw Error(`Failed: ${exe} (${r.status})`);}
run(process.execPath,[here+'/prepare.mjs',...(development?['--development']:[])]);
fs.mkdirSync(dist+'/fallback',{recursive:true});
const node=root+'/templates/node/node-v24.23.0-win-x64';
fs.copyFileSync(node+'/node.exe',dist+'/fallback/node.exe');
// The integrated map editor uses the same bundled Node runtime for stream generation.
fs.copyFileSync(node+'/node.exe',dist+'/node.exe');fs.copyFileSync(node+'/LICENSE',dist+'/NODE-LICENSE.txt');fs.copyFileSync(node+'/LICENSE',dist+'/fallback/NODE-LICENSE.txt');
run(root+'/package/esbuild.exe',[repo+'/scripts/snow-v8-helper.mjs','--bundle','--platform=node','--format=esm','--outfile='+dist+'/fallback/snow-v8-helper.mjs']);
const contourTrial=process.argv.includes('--gentle-terrain');
if(contourTrial&&(!development||outputIndex<0))throw Error('Terrain trial requires a separate development output directory');
const projectFile=path.join(development?developmentProject:root+'/battlefield','project.godot');
const originalProject=fs.readFileSync(projectFile,'utf8');
let exported;
try{
 if(contourTrial)fs.writeFileSync(projectFile,originalProject+'\n[terrain_trial]\ngentle_contours=true\n');
 exported=spawnSync(development?developmentEngine():root+'/build/godot/bin/godot.windows.editor.x86_64.exe',['--headless','--path',development?developmentProject:root+'/battlefield','--export-release',development?'Windows GodotJS Development':'Windows GodotJS Evaluation',path.join(dist,development?'AdventureParty.exe':'GodotJS-Evaluation.exe')],{cwd:repo,encoding:'utf8',windowsHide:true,maxBuffer:32*1024*1024});
}finally{if(contourTrial)fs.writeFileSync(projectFile,originalProject);}
const exportLog=(exported.stdout||'')+(exported.stderr||'');
fs.writeFileSync(dist+'/export.log',exportLog);
if(exported.error||exported.status!==0||/ERROR:|SCRIPT ERROR|WARNING:|Uncaught Error|CrashHandlerException/.test(exportLog))throw Error('Godot export failed; see '+dist+'/export.log');
console.log('Godot export passed without errors; log: '+dist+'/export.log');
fs.copyFileSync(development?developmentEngine('template_release',true):root+'/build/godot/bin/godot.windows.template_release.x86_64.console.exe',dist+(development?'/AdventureParty.console.exe':'/GodotJS-Evaluation.console.exe'));
fs.writeFileSync(dist+'/Launch External Helper.cmd','@echo off\r\nstart "" "%~dp0GodotJS-Evaluation.exe" -- --snow-node-comparison\r\n');
fs.copyFileSync((development?engineRoot:root+'/build/godot')+'/LICENSE.txt',dist+'/GODOT-LICENSE.txt');
fs.copyFileSync((development?engineRoot:root+'/build/godot')+'/modules/GodotJS/LICENSE',dist+'/GODOTJS-LICENSE.txt');
if(development){const f=dist+'/Launch External Helper.cmd';fs.writeFileSync(f,fs.readFileSync(f,'utf8').replace('GodotJS-Evaluation.exe','AdventureParty.exe'));}
if(development)fs.writeFileSync(dist+'/Launch GPU Snow Trial.cmd','@echo off\r\nstart "" "%~dp0AdventureParty.exe" -- --snow-gpu-authority-trial\r\n');
packageWorkshop(repo,dist+'/workshop');
packageExploration(repo,dist);
console.log('Packaged '+(development?'development build':'separate evaluation')+' at',dist);

if(development)fs.writeFileSync(dist+'/Launch Snow Baseline Trial.cmd','@echo off\r\nstart "" "%~dp0AdventureParty.exe" -- --snow-baseline-trial\r\n');

if(development)fs.writeFileSync(dist+'/Launch Bare Tree Snow Trial.cmd','@echo off\r\nstart "" "%~dp0AdventureParty.exe" -- --snow-baseline-trial --bare-tree-snow-trial\r\n');

if(development)fs.writeFileSync(dist+'/Launch Branch Fork Snow Test.cmd','@echo off\r\nstart "" "%~dp0AdventureParty.exe" -- --snow-baseline-trial --branch-fork-prototype\r\n');

if(development)fs.writeFileSync(dist+'/Launch Four Snow Methods.cmd','@echo off\r\nstart "" "%~dp0AdventureParty.exe" -- --snow-baseline-trial --snow-methods\r\n');

if(development)fs.writeFileSync(dist+'/Launch MOB Graph Editor.cmd','@echo off\r\nstart "" "%~dp0AdventureParty.exe" -- --mob-graph\r\n');

