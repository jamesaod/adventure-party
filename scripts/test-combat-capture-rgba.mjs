import assert from 'node:assert/strict';
import {packNativeCaptureRgba} from '../js/combat-capture-rgba.mjs';
for(const [width,height] of [[1,1],[1,3],[63,2],[64,3],[65,4],[93,101],[320,400]]){
 const row=width*4,stride=Math.ceil(row/256)*256,input=new Uint8Array((height-1)*stride+row).fill(251);
 for(let y=0;y<height;y++)for(let x=0;x<row;x++)input[y*stride+x]=(x+y*19)%249;
 const output=packNativeCaptureRgba(input,width,height);assert.equal(output.length,row*height);
 for(let y=0;y<height;y++)for(let x=0;x<row;x++)assert.equal(output[(height-1-y)*row+x],(x+y*19)%249);
 assert.notEqual(output.buffer,input.buffer,'Capture owns packed bytes independently of readback lifetime');
}
assert.throws(()=>packNativeCaptureRgba(new Uint8Array(8),1,2),/layout/);
assert.throws(()=>packNativeCaptureRgba(new Uint8Array(0),0,1),/dimensions/);
assert.throws(()=>packNativeCaptureRgba(new Float32Array(4),1,1),/layout/);
console.log('Native capture row alignment, orientation and dimensions passed.');
