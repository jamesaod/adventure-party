import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
const source=fs.readFileSync(new URL('../js/adventure-party.js',import.meta.url),'utf8');
const body=source.slice(source.indexOf('function drawRainWeather('),source.indexOf('function drawSnowWeather('));
const seed=source.slice(source.indexOf('const rainStreakSeeds=[];'),source.indexOf('function rainStreakSprite('));
function run(cached){
 const calls=[];let hashes=0;const ctx=new Proxy({}, {get:(_,name)=>(...args)=>calls.push([name,...args]),set:(_,name,value)=>{calls.push([name,value]);return true;}});
 const sandbox={ctx,BATTLEFIELD_LOGICAL_WIDTH:1200,BATTLEFIELD_LOGICAL_HEIGHT:700,BATTLEFIELD_RENDER_DENSITY:1,weatherState:{amounts:{},windDirection:-1},weatherHash:n=>{hashes++;const x=Math.sin(n*12.9898+78.233)*43758.5453123;return x-Math.floor(x);},weatherWrap:(x,n)=>((x%n)+n)%n,rainStreakSprite:()=> 'sprite'};
 vm.createContext(sandbox);
 const original=body.replace('const {r0,r1,r2,glint}=rainStreakSeed(i);','const r0=weatherHash(i+11.3),r1=weatherHash(i+91.7),r2=weatherHash(i+213.1),glint=.7+.3*weatherHash(i+74.1);');
 vm.runInContext('let rainStreakLast=null,rainStreakDrift=0;'+(cached?seed:'')+(cached?body:original)+';for(const t of [0,33,1000])drawRainWeather(t,{intensity:1,windStrength:.6});',sandbox);
 return {calls:JSON.stringify(calls),hashes};
}
const before=run(false),after=run(true);assert.equal(after.calls,before.calls);assert.equal(before.hashes,7920);assert.equal(after.hashes,2640);
console.log('PASS identical animated rain draw commands, fixed hashes computed only once per streak');
