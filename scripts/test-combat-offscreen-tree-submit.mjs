import fs from 'node:fs';import vm from 'node:vm';import assert from 'node:assert/strict';
import {modelPixelCrop} from '../js/combat-model-crop.mjs';
const source=fs.readFileSync('js/combat-webgl.mjs','utf8'),start=source.indexOf('if(lost||disposed||!frameOpen)return null;',source.indexOf('treeScene(callback,')),end=source.indexOf('const clearColor=',start);
let flushes=0,skips=0;const ctx=vm.createContext({lost:false,disposed:false,frameOpen:true,unit:false,firOutline:false,woodMask:null,bounds:{x:2000,y:2000,width:100,height:100},view:{width:800,height:600,anchor:{x:400,y:300},zoom:1},canvas:{width:800,height:600},modelPixelCrop,perf:{count:()=>skips++},flush:()=>flushes++});
const fn=vm.runInContext('(function(){'+source.slice(start,end)+'})',ctx);assert.equal(fn(),true);assert.equal(flushes,0);assert.equal(skips,1);
ctx.bounds={x:100,y:100,width:50,height:80};fn();assert.equal(flushes,1,'Visible work retains its flush');
ctx.unit=true;ctx.bounds={x:2000,y:2000,width:50,height:80};assert.equal(fn(),true);assert.equal(flushes,1);
console.log('PASS production offscreen tree/unit rejection before flush and renderer state access, visible flush retained');
