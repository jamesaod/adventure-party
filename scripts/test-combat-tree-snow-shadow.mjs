import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
const source=fs.readFileSync(new URL('../js/combat-fir-trees.mjs',import.meta.url),'utf8');
const passes=[...source.matchAll(/model\.traverse\(mesh=>\{if\(mesh\.isMesh\)\{originals\.push[\s\S]*?mesh\.castShadow=false;\}\}\);/g)];
assert.equal(passes.length,2,'Direct and standalone shadow paths tested');
for(const [pass] of passes){
 const branch={isMesh:true,visible:true,castShadow:true,userData:{winterBranchShadow:true},material:{userData:{},map:{}}};
 const shell={isMesh:true,visible:true,castShadow:false,userData:{},material:{userData:{combatFirSnowCap:{}}}};
 const originals=[],meshes=[branch,shell],materials=meshes.map(m=>m.material);
 vm.runInNewContext(pass,{model:{traverse:fn=>meshes.forEach(fn)},originals,groundShadowMaterial:()=>({shadow:true})});
 assert.equal(branch.visible,true,'Underlying cutout branch still casts');assert.equal(shell.visible,false,'Decorative snow cards cannot cast filled rectangles');
 for(const [mesh,material,castShadow,visible]of originals)Object.assign(mesh,{material,castShadow,visible});
 assert.equal(shell.visible,true,'Visible snow restored after shadow pass');assert.equal(shell.castShadow,false);assert.equal(branch.material,materials[0]);assert.equal(shell.material,materials[1]);
}
console.log('PASS both tree shadow paths exclude snow cards and restore visible materials');
