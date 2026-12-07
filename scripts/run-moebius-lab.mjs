import fs from 'node:fs';
import {spawnSync} from 'node:child_process';
import {verifyToolchain} from './godotjs-battlefield/development.mjs';
verifyToolchain();
const {executable}=JSON.parse(fs.readFileSync(new URL('../.local/godot.json',import.meta.url)));
const project=new URL('../experiments/moebius-terrain/',import.meta.url);
const {fileURLToPath}=await import('node:url');
const result=spawnSync(executable,['--path',fileURLToPath(project),'--script','res://main.gd','--',...process.argv.slice(2)],{stdio:'inherit',windowsHide:true});
if(result.error)throw result.error;process.exitCode=result.status??1;
