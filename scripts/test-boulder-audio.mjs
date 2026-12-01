import assert from 'node:assert/strict';
import fs from 'node:fs';import vm from 'node:vm';
const source=fs.readFileSync(new URL('../js/giant-rock-test-driver.js',import.meta.url),'utf8');
const audio=source.slice(source.indexOf(' function silence()'),source.indexOf(' function buttons()'));
let clock=0,id=0;const pending=new Map(),made=[];
const settings={flightVolume:.8,impactVolume:.6,flightDelay:0,impactDelay:0};
class FakeAudio{constructor(){this.volume=1;made.push(this);}play(){this.played=true;return Promise.resolve();}pause(){this.paused=true;}}
const c=vm.createContext({Audio:FakeAudio,parent:{rockSettings:()=>settings},$:()=>({checked:true}),status:()=>{},files:{flight:'f',impact:'i'},timers:new Set(),voices:new Set(),audioEvents:[],setTimeout:(f,delay)=>{pending.set(++id,{f,time:clock+delay});return id;},clearTimeout:id=>pending.delete(id)});
vm.runInContext(audio,c);function tick(ms){const end=clock+ms;while(true){const entry=[...pending].sort((a,b)=>a[1].time-b[1].time)[0];if(!entry||entry[1].time>end)break;clock=entry[1].time;pending.delete(entry[0]);entry[1].f();}clock=end;}
for(const d of [0,2,3])c.cue('flight',{distanceHexes:d});assert.equal(made.length,0);
c.cue('flight',{distanceHexes:4.5});tick(0);assert.equal(made.at(-1).volume,.4);await Promise.resolve();
c.cue('flight',{distanceHexes:6});tick(0);assert.equal(made.at(-1).volume,.8);await Promise.resolve();
const flights=[...made];settings.impactDelay=2;c.cue('impact');tick(100);assert.ok(flights.every(a=>a.paused&&a.volume===0));tick(1900);assert.equal(made.at(-1).volume,.6);assert.ok(made.at(-1).played);
settings.flightDelay=2;c.cue('flight',{distanceHexes:10});const delayed=made.at(-1);c.cue('impact');tick(2500);assert.ok(!delayed.played);c.silence();assert.equal(pending.size,0);
console.log('PASS short suppression, distance volume ramp, impact volume, fade, delayed-flight cancellation and cleanup');
