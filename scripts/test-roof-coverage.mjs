import assert from 'node:assert/strict';
import {upperFloors} from '../js/house-upper.mjs';
for(const [width,depth] of [[2,2],[3,5],[5,3],[4,4]]){
 const roof=upperFloors({width,depth,x:7,z:4}).roof;
 // Top-down projection of main tiles only. Exclude dormers and backing faces.
 const tiles=roof.parts.filter(([tone,,,,,,,yaw])=>tone>=13&&yaw===0);
 const span=width+.25/Math.sqrt(3);
 for(let i=0;i<=200;i++){
  const x=span*(i/100-1);
  const intervals=tiles.filter(([,u,,,w,,, ,angle])=>Math.abs(x-u)<=w*Math.cos(angle)/2)
    .map(([,,v,,,d])=>[v-d/2,v+d/2]).sort((a,b)=>a[0]-b[0]);
  let end=-depth;
  for(const [a,b] of intervals)if(a<=end)end=Math.max(end,b);
  assert.ok(end>=depth,'Uncovered strip at '+x+' '+end);
 }
 console.log('PASS roof coverage',width,depth);
}
