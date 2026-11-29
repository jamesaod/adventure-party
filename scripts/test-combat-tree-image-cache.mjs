import fs from 'node:fs';import vm from 'node:vm';import assert from 'node:assert/strict';
import {createUnitImageCache} from '../js/combat-unit-image-cache.mjs';
const source=fs.readFileSync('js/combat-fir-trees.mjs','utf8');const start=source.indexOf('cache:globalThis.adventurePartyTreeImageCacheEnabled'),end=source.indexOf(',particles:particlePass',start);assert(start>=0&&end>start);
const context=vm.createContext({direct:{center:{x:100,y:200},scale:1},falling:false,burning:false,motionStamp:null,localVariant:5,instanceKey:'tree-a',variant:5,stateKey:'sun-1',key:'shape-1',lightKey:'snow-0',rotation:0,burnt:false});const descriptor=()=>vm.runInContext('('+source.slice(start+6,end)+')',context);
const original=descriptor();assert.equal(original.kind,'tree');
for(const axis of ['x','y']){context.direct.center[axis]+=.001;assert.notEqual(descriptor().key,original.key,'Subpixel '+axis+' movement invalidates artwork');context.direct.center[axis]-=.001;}
context.direct.scale=2;assert.notEqual(descriptor().key,original.key);context.direct.scale=1;assert.equal(descriptor().key,original.key,'Stationary placement retains identical key');
for(const [key,value]of [['falling',true],['burning',true],['motionStamp',10],['localVariant',6]]){const old=context[key];context[key]=value;assert.equal(descriptor(),null,key+' bypasses retention');context[key]=old;}
for(const key of ['stateKey','lightKey','rotation','burnt']){const old=context[key];context[key]='changed';assert.notEqual(descriptor().key,original.key);context[key]=old;}
context.adventurePartyTreeImageCacheEnabled=false;assert.equal(descriptor(),null);delete context.adventurePartyTreeImageCacheEnabled;
let disposed=0;const cache=createUnitImageCache(()=>({dispose(){disposed++;}}),{maxBytes:64*1024,maxEntries:2});let a=cache.get(original.owner,original.key,16,16,2);a.ready=true;assert.strictEqual(cache.get(original.owner,original.key,16,16,2),a);context.lightKey='new snow';a=cache.get(original.owner,descriptor().key,16,16,2);assert.equal(a.ready,false);cache.get('b','b',16,16,2);cache.get('c','c',16,16,2);assert.equal(cache.stats().entries,2);assert(disposed>0);cache.clear();assert.equal(cache.stats().bytes,0);
console.log('PASS production tree cache motion/fire/fall/leaves bypass, lighting/snow/state invalidation, reuse, bounded eviction and disposal');
