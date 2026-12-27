import assert from 'node:assert/strict';
import {Scene,Vector3} from '../assets/vendor/three/three.module.min.js';
import {meadow,timberHome} from '../js/timber-home.mjs';
import {loadHomes,placeHomes} from '../js/house-mesh.mjs';
import {terrainForEdgeEncounter} from '../js/exploration-encounters.mjs';
import {parsePack,seedPack} from '../js/exploration-authoring.mjs';
const near=(a,b)=>assert(Math.abs(a-b)<1e-5,a+' != '+b);
for(const front of 'senw'){
 const vertical='sn'.includes(front),axis=vertical?'z':'x',sign='se'.includes(front)?1:-1;
 let map=meadow('row','Row');
 for(let i=0;i<4;i++){
  const x=2+(vertical?i*3:0),z=2+(vertical?0:i*3);
  map=timberHome(map,{x,z},{x:x+2,z:z+2},front,'auto','slate',2,['stone','brick','oak','timber'][i]);
  map.timberHomes.at(-1).setbackCm=[0,45,15,30][i];
 }
 map=parsePack(JSON.stringify(seedPack(map))).maps[0];
 const groups=await loadHomes(map),scene=new Scene(),doors=new Map();
 assert.equal(placeHomes(scene,groups,3,3.5,false,doors),4);
 scene.updateMatrixWorld();
 const roofs=scene.children.filter(c=>c.name==='GenerateHouse roof');
 assert.equal(doors.size,4);
 const terrain=terrainForEdgeEncounter(map,{x:0,z:0},new Set());
 for(const [i,h] of map.timberHomes.entries()){
  const offset=h.setbackCm/100;
  near(roofs[i].position[axis],9-sign*offset/2);
  const d=terrain.doors.find(d=>Math.floor(((vertical?d.x:d.z)-2)/3)===i);
  const p=doors.get(d.id).getWorldPosition(new Vector3());
  near(p[axis],9+sign*(4.5-offset));
  near(p[axis],3*(vertical?d.center.y/terrain.cellH:d.center.x/terrain.cellW));
 }
}
console.log('PASS four setback depths, four orientations, mixed adjoining houses, reload, roof positions and combat door alignment');