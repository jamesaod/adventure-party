import fs from 'node:fs';
import path from 'node:path';
import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {verifyToolchain,developmentProject,developmentRoot} from './godotjs-battlefield/development.mjs';
const repo=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
verifyToolchain();
const stamp=new Date().toISOString().replace(/[:.]/g,'-');
const results=[];
for(let pass=1;pass<=2;pass++){
 const cache=path.resolve(developmentProject,'.godot');
 const saved=path.resolve(developmentRoot,'checkpoints',`cold-export-${stamp}-${pass}`);
 if(cache!==path.resolve('C:/Users/james/Tools/GodotJS-development/battlefield/.godot')||!saved.startsWith(path.resolve(developmentRoot,'checkpoints')+path.sep)||fs.existsSync(saved))throw Error('Unsafe cache checkpoint path');
 if(fs.existsSync(cache))fs.renameSync(cache,saved);
 const start=Date.now();
 const result=spawnSync(process.execPath,['scripts/run-godot.mjs','package'],{cwd:repo,encoding:'utf8',windowsHide:true,maxBuffer:32*1024*1024,timeout:300000});
 const log=(result.stdout||'')+(result.stderr||'');
 const file=path.join(repo,'.local',`cold-export-${stamp}-${pass}.log`);fs.writeFileSync(file,log);
 if(result.error||result.status!==0||/ERROR:|SCRIPT ERROR|WARNING:|Uncaught Error|CrashHandlerException/.test(log))throw Error('Cold export failed: '+file);
 const exportLog=fs.readFileSync(path.join(developmentRoot,'dist/export.log'),'utf8');
 if(/ERROR:|SCRIPT ERROR|WARNING:|Uncaught Error|CrashHandlerException/.test(exportLog))throw Error('Export diagnostic failure');
 const classes=fs.readFileSync(path.join(cache,'global_script_class_cache.cfg'),'utf8');
 if(!classes.includes('WorkshopLogic')||!classes.includes('workshop_logic.js'))throw Error('Workshop class not discovered');
 const savedLog=file.replace('.log','-editor.log');fs.writeFileSync(savedLog,exportLog);
 results.push({pass,milliseconds:Date.now()-start,log:savedLog});console.log('PASS cold export',pass,results.at(-1).milliseconds+' ms');
}
fs.writeFileSync(path.join(repo,'.local/godotjs-cold-export-results.json'),JSON.stringify(results,null,2));
