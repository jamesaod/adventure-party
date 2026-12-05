import assert from 'node:assert/strict';import fs from 'node:fs';import vm from 'node:vm';import * as T from '../assets/vendor/three/three.module.min.js';import {createGiantCorpseSettler,giantSettleProgress} from '../js/giant-corpse-settle.mjs';import {orderSurfaceActors} from '../js/combat-surface-lighting.mjs';
const text=fs.readFileSync('js/combat-environment-state.js','utf8'),source=text.slice(text.indexOf('function isGiantCorpse('),text.indexOf('function corpseGroundSlope('));const context=vm.createContext({});vm.runInContext(source,context);assert.equal(context.isGiantCorpse({heightInches:192}),true);assert.equal(context.isGiantCorpse({sizeCategory:'huge'}),true);assert.equal(context.isGiantCorpse({heightInches:72,sizeCategory:'medium'}),false);assert.equal(JSON.stringify(context.sampleCorpseOffset({heightInches:192})),JSON.stringify({x:0,y:0}),'giant never searches other corpses');
const model=new T.Group(),hips=new T.Bone(),neck=new T.Bone();hips.name='Hips';neck.name='Neck';neck.position.set(1,1,0);model.add(hips);hips.add(neck);model.updateMatrixWorld(true);const length=neck.position.length();createGiantCorpseSettler(T,model)(1);assert.ok(Math.abs(neck.getWorldPosition(new T.Vector3()).y)<1e-6);assert.equal(neck.position.length(),length,'settle preserves bone length');
const e={alive:false,corpseDropInPlace:true,deathPresentationStartedAt:100,deathAnimationDurationMs:1000};assert.equal(giantSettleProgress(e,100),0);assert.equal(giantSettleProgress(e,1100),0);assert.equal(giantSettleProgress(e,1325),.5);assert.equal(giantSettleProgress(e,1550),1);assert.equal(giantSettleProgress({...e,corpseDropInPlace:false},1100),0);
const old={id:'old',alive:false,x:30,y:0,deathPresentationStartedAt:1},giant={id:'giant',alive:false,x:0,y:0,deathPresentationStartedAt:2,corpseDropInPlace:true};const actors=[{entity:giant,sortY:0,sortX:0,groundCorpse:true,groundRadius:{x:60,y:60}},{entity:old,sortY:30,sortX:0,groundCorpse:true,groundRadius:{x:10,y:10}}];const before=JSON.stringify([old,giant]);const ordered=orderSurfaceActors(actors,p=>p,u=>u,u=>u);assert.equal(ordered[0].entity,old);assert.equal(ordered[1].entity,giant);assert.equal(JSON.stringify([old,giant]),before,'render order cannot move underlying corpse');console.log('Giant corpse: stationary landing, size policy, skeletal settling, and cover order passed');

const rolled=new T.Group(),pelvis=new T.Bone(),n=new T.Bone(),l=new T.Bone(),r=new T.Bone();pelvis.name='Hips';n.name='Neck';l.name='LeftArm';r.name='RightArm';n.position.set(0,0,2);l.position.set(-1,-1,1);r.position.set(1,1,1);rolled.add(pelvis);pelvis.add(n,l,r);rolled.updateMatrixWorld(true);createGiantCorpseSettler(T,rolled)(1,'back');assert.ok(Math.abs(l.getWorldPosition(new T.Vector3()).y-r.getWorldPosition(new T.Vector3()).y)<1e-6,'back profile levels shoulders');

const armRoot=new T.Group(),arm=new T.Bone(),elbow=new T.Bone(),wrist=new T.Bone();arm.name='LeftArm';elbow.name='LeftForeArm';wrist.name='LeftHand';arm.position.y=1;elbow.position.x=.7;wrist.position.x=.6;armRoot.add(arm);arm.add(elbow);elbow.add(wrist);armRoot.updateMatrixWorld(true);
createGiantCorpseSettler(T,armRoot)(1,'back',{floor:0,height:2});
assert(wrist.getWorldPosition(new T.Vector3()).y<.25,'Ground-aware settling lowers a raised hand');
assert.equal(elbow.position.length(),.7);assert.equal(wrist.position.length(),.6);
console.log('PASS ground-aware limb support preserves bone lengths');

const {sampleDirectPose}=await import('../js/combat-direct-units.mjs?v=outline-reuse2');
const oldProgress=globalThis.adventurePartyCorpseProgress;globalThis.adventurePartyCorpseProgress=()=>1;
const body=new T.Group();body.add(new T.Mesh(new T.BoxGeometry(1,1,1),new T.MeshStandardMaterial()));
const dying={alive:false,corpseDropInPlace:true,deathPresentationStartedAt:0,deathAnimationDurationMs:1000};
const asset={group:body,camera:new T.OrthographicCamera(-2,2,2,-2,.1,100),workshopSample:(unit,walk,now)=>giantSettleProgress(unit,now)<1},frame={asset,yaw:0};
assert.strictEqual(sampleDirectPose(frame,dying,undefined,1100).asset,asset,'Do not freeze the corpse during relaxation');
const frozen=sampleDirectPose(frame,dying,undefined,1450).asset;assert.notStrictEqual(frozen,asset);assert.equal(frozen.workshopPoseKey,'settled');
assert.strictEqual(sampleDirectPose(frame,dying,undefined,2000).asset,frozen,'Finished relaxation reuses the frozen corpse');
globalThis.adventurePartyCorpseProgress=oldProgress;
console.log('PASS finite relaxation completes before corpse capture and stays cached');
