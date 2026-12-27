import assert from 'node:assert/strict';
import map from '../data/exploration/alderwick.json' with {type:'json'};
import {homeLayout} from '../js/home-layout.mjs';
import {act,createExplorationState,walkable} from '../js/exploration-core.mjs';
import {edgeAtSide,edgeKey} from '../js/exploration-edges.mjs';
const state=createExplorationState(map);
const {rooms,blocked}=homeLayout(map);
assert.equal(rooms.length,67);
let total=0;
for(const room of rooms){
 const {doors,free,items,h}=room;
 for(const door of doors){
  const side=door.sides.find(s=>map.doors.some(d=>d.edgeId===edgeKey(edgeAtSide(door.x,door.z,s))));
  const dir='nesw'.indexOf(side);assert(dir>=0);
  const actor={...state,openDoors:new Set(),x:door.x+[0,1,0,-1][dir],z:door.z+[-1,0,1,0][dir],facing:(dir+2)%4};
  assert(act(map,actor,'door').open,door.id);
  assert(act(map,actor,'forward').moved,door.id);
  actor.facing=dir;assert.equal(act(map,actor,'door').open,false);
  assert.equal(act(map,actor,'forward').changed,false);
  const queue=[actor],seen=new Set([door.id]);
  for(const pos of queue)for(let facing=0;facing<4;facing++){
   const next={...pos,facing};
   if(!act(map,next,'forward').moved)continue;
   const id=next.x+','+next.z;
   assert(free.has(id),id);
   if(!seen.has(id)){seen.add(id);queue.push(next)}
  }
  assert.deepEqual(seen,free);total+=seen.size;
 }
 for(const c of items){
  assert(blocked.has(c.id)&&!walkable(map,state,c.x,c.z));
  assert(!c.door);
  assert([[1,0],[-1,0],[0,1],[0,-1]].some(([dx,dz])=>free.has((c.x+dx)+','+(c.z+dz))),c.id);
 }
}
console.log(rooms.length,'interiors passed door, reachability and collision checks,',total,'walkable squares');

