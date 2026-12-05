// Explicit source-asset rebuild; ordinary play does not regenerate unchanged assets.
import path from 'node:path';import {fileURLToPath} from 'node:url';import {spawnSync} from 'node:child_process';
import {verifyToolchain,toolsRoot} from './godotjs-battlefield/development.mjs';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');verifyToolchain();
const executable=toolsRoot+'/build/godot/bin/godot.windows.editor.x86_64.console.exe';
function run(program,args){const r=spawnSync(program,args,{cwd:root,encoding:'utf8',windowsHide:true,timeout:600000,maxBuffer:16*1024*1024});if(r.error)throw r.error;if(r.status!==0||/SCRIPT ERROR|ERROR:/.test(r.stdout+r.stderr))throw Error(r.stdout+r.stderr);return r;}
process.stdout.write(run(process.execPath,['scripts/build-godot-slice.mjs',root]).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-flail-chain.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-movement-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-walk-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-trail-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-corpse-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-audio.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-attack-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-timing-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-budget-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/test-godot-weapon-switch.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-projectile-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-projectile-asset.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-map.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-outdoor.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-snow.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-snow-surface.mjs']).stdout);
process.stdout.write(run(executable,['--headless','--path','native/godot','--script','res://build_snow_surface.gd']).stdout);
