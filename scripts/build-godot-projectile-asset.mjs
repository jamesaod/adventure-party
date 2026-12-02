import fs from 'node:fs';
import {ARROW_MESH} from '../assets/models/weapons/meshy-1/arrow-runtime.mjs';
import {ARROW_VISUAL} from '../js/arrow-visual-profile.mjs';
const out='native/godot/generated';
fs.writeFileSync(out+'/projectile-arrow.json',JSON.stringify({schema:1,length:ARROW_VISUAL.lengthMetres,meshes:ARROW_MESH.meshes,texture:'projectile-arrow.png'})+'\n');
fs.copyFileSync('assets/models/weapons/meshy-1/'+ARROW_MESH.texture,out+'/projectile-arrow.png');
console.log('Exported source arrow geometry, texture and length');
