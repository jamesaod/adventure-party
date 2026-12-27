import {upperFloors} from '../js/house-upper.mjs';
import fs from 'node:fs';
const ref=JSON.parse(fs.readFileSync('.local/upper-windows.json'));
const v=upperFloors({width:3,depth:3,x:7,z:4}).sides.flatMap((s,i)=>s.windows.map(({a,b,high,low})=>[i,(a+b)/2,(high+low)/2,(b-a)*(high-low)]));
if(ref.length!==v.length||!ref.every(r=>v.some(p=>p.every((x,i)=>Math.abs(x-r[i])<.0001))))throw Error('Window geometry differs from HouseOne');
console.log('PASS',ref.length,'Blender upper windows: face, centers and glass areas');
