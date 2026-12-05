import fs from 'node:fs';
import assert from 'node:assert/strict';
import {configureSnowShelter,snowExposureAt} from '../../js/combat-snow-shelter.mjs';
import {canopyExposure} from './snow_js_shelter.mjs';
const bounds=[-10,-10,20,20],sets=[[{x:0,y:0,radius:3,core:.12,irregular:true},{x:2,y:1,radius:2,core:.2,irregular:true}],[],[{x:-9,y:9,radius:4,core:.2,irregular:true}]];
let checked=0;
for(const size of [128,4096])for(let id=0;id<sets.length;id++){
 const trees=sets[id],actual=canopyExposure(size,bounds,trees);configureSnowShelter(trees,bounds,1,1);
 const expected=new Uint8Array(size*size);
 for(let y=0;y<size;y++)for(let x=0;x<size;x++)expected[y*size+x]=Math.round(255*snowExposureAt(bounds[0]+(x+.5)*bounds[2]/size,bounds[1]+(y+.5)*bounds[3]/size));
 assert.deepEqual(actual,expected);checked+=actual.length;
 if(size===128)fs.writeFileSync(`C:/Users/james/Tools/GodotJS-evaluation/battlefield/generated/canopy-${id}.bin`,expected);
}
console.log('CANOPY_SOURCE_PARITY_PASS samples='+checked+' resolution=1024 interpolation=original byte_adapter=round');
