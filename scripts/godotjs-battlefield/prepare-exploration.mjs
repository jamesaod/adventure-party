import fs from 'node:fs';
import path from 'node:path';
import {createExplorationState,act,FACINGS} from '../../js/exploration-core.mjs';
import {SCENE_STYLE,torchPlacement} from '../../js/exploration-scene-style.mjs';

export function prepareExploration(repo,target){
 const map=JSON.parse(fs.readFileSync(path.join(repo,'data/exploration/old-tollhouse.json')));
 const start=createExplorationState(map);
 const routes={};
 // A v1 door occupies one square. Both outcomes depend only on the square ahead.
 for(let z=0;z<map.height;z++)for(let x=0;x<map.width;x++){
  if(map.grid[z][x]==='#')continue;
  for(let facing=0;facing<4;facing++){
   const state={...start,x,z,facing,openDoors:new Set(map.doors.map(d=>d.x+','+d.z))};
   const result=act(map,state,'forward');
   if(result.moved)routes[[x,z,facing]]=[state.x,state.z];
  }
 }
 const dir=path.join(target,'exploration');
 fs.mkdirSync(dir,{recursive:true});
 fs.writeFileSync(path.join(dir,'walk.json'),JSON.stringify({map,routes,style:SCENE_STYLE,facings:FACINGS,lights:map.torches.map(t=>torchPlacement(map,t))}));
 for(const name of ['floor','wall','door','wood-ceiling','wall-normal']){
  fs.copyFileSync(path.join(repo,'assets/textures/exploration',name+'.png'),path.join(dir,name+'.bin'));
 }
}
