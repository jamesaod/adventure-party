import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
import {verifyToolchain,toolsRoot,developmentProject} from './godotjs-battlefield/development.mjs';
verifyToolchain();const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),dir=path.join(root,'.local');fs.mkdirSync(dir,{recursive:true});
const file=path.join(dir,'godot.json'),legacy=path.join(dir,'godot-legacy.json');
if(fs.existsSync(file)&&JSON.parse(fs.readFileSync(file)).backend!=='godotjs'){
 if(fs.existsSync(legacy))throw Error('Legacy config already exists; refusing to overwrite it');fs.copyFileSync(file,legacy);
}
fs.writeFileSync(file,JSON.stringify({backend:'godotjs',revision:'DEV-JS-18',executable:toolsRoot+'/build/godot/bin/godot.windows.editor.x86_64.console.exe',node:toolsRoot+'/templates/node/node-v24.23.0-win-x64/node.exe',project:developmentProject,legacyConfig:'.local/godot-legacy.json'},null,2));
console.log('Configured main GodotJS development path; legacy configuration preserved.');
