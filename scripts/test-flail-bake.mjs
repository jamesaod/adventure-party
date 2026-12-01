import assert from 'node:assert/strict';
import {bakeFlail} from '../js/flail-bake.mjs';
for(const plane of ['horizontal','vertical'])for(const length of [.25,.65,1.2])for(const duration of [.5,1.2,2.5]){
 const b=bakeFlail({plane,length,duration});assert.deepEqual(b,bakeFlail({plane,length,duration}));
 for(const f of b.frames){assert.ok([...f.tip,...f.ball].every(Number.isFinite));assert.ok(Math.hypot(...f.ball.map((v,i)=>v-f.tip[i]))<=length+1e-9)}
 for(const f of b.frames.filter(f=>f.t<.75))assert.ok(Math.hypot(...f.ball.map((v,i)=>v-b.frames[0].ball[i]))<1e-9);
}
console.log('PASS: 18 bakes deterministic, finite, chain constrained, ready motionless');
