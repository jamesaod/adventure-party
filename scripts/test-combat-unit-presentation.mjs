import assert from 'node:assert/strict';
import {captureUnitPresentation,captureCombatView} from '../js/combat-unit-presentation.mjs';
const actorA={id:'orc-a',alive:true},actorB={id:'orc-b',alive:true};
const requestMotionFrame=()=>{};
const options={entity:actorA,requestMotionFrame,x:3,y:4,width:80,height:120,
 anchor:{x:.5,y:1},walkSeconds:.75,stream:{water:.1,drop:0},
 solar:{daylight:.8,direction:{x:1,y:2,z:3}},
 localLights:[{position:[1,2,3],color:[1,.5,0],range:4,intensity:2}]};
const a=captureUnitPresentation(options),b=captureUnitPresentation({...options,entity:actorB});
options.anchor.x=0;options.stream.water=9;options.solar.direction.x=8;
options.localLights[0].position[0]=99;
assert.equal(a.data.anchor.x,.5);assert.equal(a.data.stream.water,.1);
assert.equal(a.data.solar.direction.x,1);assert.equal(a.data.localLights[0].position[0],1);
assert.deepEqual(structuredClone(a.data),a.data);
assert(!('entity' in a.data));assert(!('requestMotionFrame' in a.data));
assert.equal(a.local.entity,actorA);assert.equal(b.local.entity,actorB);
assert.equal(a.local.requestMotionFrame,requestMotionFrame);
actorA.alive=false;assert.equal(a.local.entity.alive,false);assert.equal(b.local.entity.alive,true);
assert.equal(a.data.walkSeconds,.75);
console.log('PASS transferable presentation values are detached; live actor owners remain distinct');

const view={width:1080,height:600,zoom:1,anchor:{x:540,y:300},matrix:[1,0,0,1,0,0]};
const captured=captureCombatView(view);view.anchor.x=0;view.matrix[0]=2;assert.equal(captured.anchor.x,540);assert.equal(captured.matrix[0],1);
