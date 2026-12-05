import fs from 'node:fs';
import {createSnowCoatCoverage} from '../js/combat-snow-coats.mjs';
const k=createSnowCoatCoverage(),n=32;
const p=(x,y)=>({x,y});
const cells=new Map([['0,0',{triangles:[{a:p(0,0),b:p(n,0),c:p(n,n)},{a:p(0,0),b:p(n,n),c:p(0,n)}]}]]);
k.configure([0,0,n,n],n,n,cells);k.setExposureField(1,()=>1);
let seed=8276;const random=()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296;};
const frames=[];
for(let j=0;j<20000;j++){
 const i=j%(n*n);k.deposit({x:i%n+.5,y:Math.floor(i/n)+.5},random);
 if([999,4999,19999].includes(j)){const s=k.exportDepositState();frames.push({deposits:j+1,bytes:Array.from(s.first).flatMap((v,i)=>[v,s.second[i],s.depth[i]]),missing:[s.total-s.counts[0],s.total-s.counts[1]]});}
}
fs.writeFileSync('native/godot/generated/snow-deposit-source.json',JSON.stringify({n,frames}));console.log('BROWSER_DEPOSIT_FIXTURE',frames.map(f=>f.missing));
