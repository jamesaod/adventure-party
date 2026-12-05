import assert from 'node:assert/strict';
import {createSharedResourceOwner} from '../js/combat-shared-resource-owner.mjs';
let collect;const tokens=new Map();
class Finalizer{constructor(fn){collect=fn;}register(target,token){tokens.set(target,token);}unregister(token){for(const [target,t]of tokens)if(t===token)tokens.delete(target);}}
const owner=createSharedResourceOwner({Finalizer}),make=()=>({calls:0,dispose(){this.calls++;}});
const geometry=make(),material=make(),texture=make(),external=make(),a={},b={};
owner.track(a,{owned:[geometry,geometry,material,texture],borrowed:[external]});
owner.track(b,{owned:[geometry,material],borrowed:[texture,external]});
owner.track(a,{owned:[geometry]});assert.deepEqual(owner.snapshot(),{leases:2,resources:4});
const first=tokens.get(a);owner.release(a);assert.equal(geometry.calls,0);assert.equal(texture.calls,0,'Borrower keeps texture alive after original owner is released');
collect(first);assert.equal(geometry.calls,0,'Late finalizer cannot release twice');
collect(tokens.get(b));assert.equal(geometry.calls,1);assert.equal(material.calls,1);assert.equal(texture.calls,1);assert.equal(external.calls,0,'Externally owned texture is never disposed');
assert.deepEqual(owner.snapshot(),{leases:0,resources:0});owner.release(b);assert.equal(texture.calls,1);
const noGc=createSharedResourceOwner({Finalizer:null}),c={},resource=make();noGc.track(c,{owned:[resource]});noGc.release(c);assert.equal(resource.calls,1);
assert.throws(()=>noGc.track({}, {owned:[{}]}),/Invalid owned/);assert.deepEqual(noGc.snapshot(),{leases:0,resources:0});
console.log('PASS shared geometry/material disposal, owned and borrowed texture lifetimes, duplicate tracking, late finalization and explicit release');
