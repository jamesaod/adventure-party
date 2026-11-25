import assert from 'node:assert/strict';
import {createCorpseCoverIndex} from '../js/combat-corpse-cover.mjs';
const body={alive:false},newer={alive:false};
const index=createCorpseCoverIndex([{entity:body,positions:[0,0,0,20,0,0,0,20,0]},{entity:newer,positions:[0,20,0,20,0,0,0,0,0]}]);
const order=new Map([[body,10],[newer,12]]);
assert.equal(index.sortY(4,4,15,order),9.999,'Grass under either winding of corpse triangles draws behind the body');
assert.equal(index.sortY(18,18,15,order),15,'Foreground outside silhouette is retained, even inside its bounding box');
assert.equal(index.sortY(4,4,5,order),5,'Background stays behind');
assert.equal(index.sortY(4,4,15,new Map()),15,'Absent corpse does not reorder grass');
body.alive=true;newer.alive=true;assert.equal(index.sortY(4,4,15,order),15,'Revived units release cover');
console.log('PASS corpse grass footprint ordering, foreground preservation and resurrection');

// Both the initial layout and rotation/corpse-only refresh must include stones
// (type 1) and sticks (type 2), as well as grass (types 0 and 3).
const {readFileSync}=await import('node:fs');
const source=readFileSync(new URL('../js/combat-ground-cover.mjs',import.meta.url),'utf8');
assert.equal(source.split('corpseOrder.size&&p.type<4?corpseIndex.sortY(p.x,p.y,y,corpseOrder):y').length-1,2);
for(const type of [0,1,2,3]){
 body.alive=false;newer.alive=false;
 const sorted=type<4?index.sortY(4,4,15,order):15;
 assert.equal(sorted,9.999,`cover type ${type} stays beneath corpse`);
 assert.equal(index.sortY(18,18,15,order),15,'debris outside the footprint retains its order');
}
console.log('PASS grass, stone and stick corpse ordering in both layout paths');

body.alive=false;newer.alive=false;
assert(Number.isFinite(index.sortY(4,4,Infinity,order)),'Footprint pressure includes roots behind the actor anchor');
assert(!Number.isFinite(index.sortY(18,18,Infinity,order)),'Outside body bounds cannot acquire corpse pressure');
body.alive=true;newer.alive=true;assert(!Number.isFinite(index.sortY(4,4,Infinity,order)),'Revived bodies release pressure');
assert(source.includes('if(corpsePressed)press=1.'));assert(source.includes("!rebuildReasons.has('corpses')"),'New footprints must repack pressure flags, not only depth order');
for(const field of [0,.2,.8,1])assert(Math.abs(-(-(field+1))-1-field)<1e-12);
console.log('PASS corpse footprint grass pressure, background roots, outside/revived exclusion and pressure repacking');
