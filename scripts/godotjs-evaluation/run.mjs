import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {spawnSync} from 'node:child_process';
const here=path.dirname(fileURLToPath(import.meta.url));
const mode=process.argv[2]||'controls';
if(!['lab','sparse','controls'].includes(mode))throw Error('Expected lab, sparse or controls');
const tools='C:/Users/james/Tools/GodotJS-evaluation';
const dest=path.join(tools,'replay-'+mode);fs.mkdirSync(dest,{recursive:true});
for(const n of fs.readdirSync(path.join(here,mode))){let content=fs.readFileSync(path.join(here,mode,n),'utf8');if(n==='sustained.mjs')content=content.replace('../../../js/combat-snow-coats.mjs',path.resolve(here,'../../js/combat-snow-coats.mjs').replaceAll('\\','/'));fs.writeFileSync(path.join(dest,n),content);}
let r=spawnSync(path.join(tools,'package/esbuild.exe'),[path.join(dest,'sustained.mjs'),'--bundle','--platform=neutral','--format=cjs','--outfile='+path.join(dest,'sustained.js')],{stdio:'inherit'});if(r.status!==0)process.exit(r.status||1);
r=spawnSync(path.join(tools,'editor/windows-editor-4.6.1-v8/godot.windows.editor.x86_64.exe'),['--path',dest,'--rendering-method','mobile','--resolution','640x480','--max-fps','120','--log-file',path.join(dest,'sustained-results.log')],{stdio:'inherit'});if(r.status!==0)process.exit(r.status||1);
r=spawnSync(process.execPath,[path.join(here,'verify.mjs'),dest],{stdio:'inherit'});process.exit(r.status||0);
