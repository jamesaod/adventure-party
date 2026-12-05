// Explicit local experiment launcher: existing Node runtime, original repository modules.
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {spawn} from 'node:child_process';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const config=JSON.parse(fs.readFileSync(path.join(root,'.local/godot-legacy.json')));
const child=spawn(config.executable,['--path',path.join(root,'native/godot'),...(process.argv.includes('--verify')?['--quit-after','2']:[]),'--','--snow-v8'],{cwd:root,stdio:'inherit',windowsHide:true,env:{...process.env,ADVENTURE_SNOW_NODE:process.execPath}});
child.on('error',error=>{console.error(error);process.exitCode=1;});child.on('exit',code=>process.exitCode=code??1);
