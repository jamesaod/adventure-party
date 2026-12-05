import assert from 'node:assert/strict';
import * as T from '../assets/vendor/three/three.module.min.js';
import {createFlailVisual} from '../js/flail-visual.mjs';
import {settleFlailBall} from '../js/combat-flail-settle.mjs';
const group=new T.Group(),hand=new T.Group(),model=new T.Group();group.add(hand);hand.add(model);hand.position.set(.4,1.4,.1);hand.rotation.z=.3;
const handle=new T.Mesh(new T.CylinderGeometry(.03,.03,.47),new T.MeshBasicMaterial());handle.position.y=.235;model.add(handle);
for(const [name,g]of [['FlailHead',new T.SphereGeometry(.15)],['FlailChain',new T.CylinderGeometry(.02,.02,.365)]]){const mesh=new T.Mesh(g,new T.MeshBasicMaterial());mesh.name=name;model.add(mesh);}
const visual=createFlailVisual(T,model),parent=model.parent;
const contact={groundY:0,ballRadius:.15,capsules:[]},selected={assignment:{start:0,end:2},time:2};
const ball=settleFlailBall([.5,.8,0],[0,.2,0],.5,selected,contact);assert(Math.abs(ball[1]-.15)<1e-6,'Ball settles to ground instead of sticking upward');
const suspended=settleFlailBall([.5,2,0],[0,2,0],.5,selected,contact);assert.equal(suspended[1],1.5,'High handle lets ball hang downward without stretching');
hand.position.set(0,.1,0);hand.rotation.set(0,0,Math.PI/2);group.updateMatrixWorld(true);const tip=visual.tip(),rest=tip.clone().add(new T.Vector3(.1,-.05,0));
visual.showFlexible(rest,{length:.5,groundY:0});assert.equal(model.parent,parent,'Handle remains attached');
const chain=model.getObjectByName('FlailChain'),bent=chain.geometry.attributes.position.array.slice();visual.restoreChain();assert.notDeepEqual(chain.geometry.attributes.position.array,bent,'Slack geometry restored for living actor');
visual.showFlexible(rest,{length:.5,groundY:0});assert.deepEqual(chain.geometry.attributes.position.array,bent,'Deterministic across rendering passes');
assert.deepEqual(settleFlailBall([.5,.8,0],[0,.2,0],.5,selected,contact),ball);
console.log('PASS attached handle, downward ball settling, slack chain, deterministic sampling and living restoration');
