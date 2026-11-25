import assert from 'node:assert/strict';
import {createDirectFrameHandle,loadBrowserFrameImage} from '../js/combat-frame-handle.mjs';
const spec={src:'data:image/svg+xml,test',width:320,height:400};
const a=createDirectFrameHandle(spec),b=createDirectFrameHandle(spec);
assert.notEqual(a,b);assert.equal(a.naturalWidth,320);assert.equal(a.naturalHeight,400);
assert.equal(a.complete,true);assert.deepEqual(structuredClone(a),a);
const saved=globalThis.Image;
try{
 globalThis.Image=class {set src(value){this.source=value;queueMicrotask(()=>this.onload());}};
 const image=await loadBrowserFrameImage(spec);assert(image instanceof Image);assert.equal(image.source,spec.src);
 globalThis.Image=class {set src(value){queueMicrotask(()=>this.onerror());}};
 await assert.rejects(loadBrowserFrameImage(spec),/Cannot initialize direct model frame handle/);
}finally{if(saved===undefined)delete globalThis.Image;else globalThis.Image=saved;}
console.log('PASS direct worker identities/dimensions and original browser Image success/failure');
