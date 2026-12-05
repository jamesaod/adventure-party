import assert from 'node:assert/strict';import path from 'node:path';import {randomUUID} from 'node:crypto';import {request} from './native-workshop-rpc.mjs';
const library=path.resolve('.local/workshop-flail-'+randomUUID()),id='orc-warrior';const call=r=>request({library,id,...r});
let p=await call({op:'open'});p=await call({op:'equipment',revision:p.revision,draft:p.pack.draft,fits:p.fits,slot:'main',item:'flail'});
p.pack.draft.flailPhysics={version:1,tuning:{length:.6,mass:2},bakes:{}};
p=await call({op:'save',revision:p.revision,draft:p.pack.draft,fits:p.fits});
const authored=await call({op:'flail-bake',revision:p.revision,draft:p.pack.draft,fits:p.fits});
assert(authored.rows.every(r=>r.state==='Baked · review'));
assert(Object.values(authored.physics.bakes).every(b=>b.space==='workshop-world-metres'&&b.frames.length>1&&b.frames.every(f=>f.ball.every(Number.isFinite))));
assert.equal((await call({op:'open'})).revision,p.revision,'Baking must not save implicitly');
p.pack.draft.flailPhysics=authored.physics;
p=await call({op:'save',revision:p.revision,draft:p.pack.draft,fits:p.fits});
const status=await call({op:'flail-status',revision:p.revision,draft:p.pack.draft,fits:p.fits});assert(status.rows.every(r=>r.state==='Baked · review'));
const result=await call({op:'activate'}),flail=result.build.definition.equipment.find(e=>e.item==='flail').flail;
assert.equal(flail.length,.6);assert(Object.keys(flail.frames).length>=5);
for(const frames of Object.values(flail.frames)){assert(frames.length>1);assert(frames.every(f=>f.offset.every(Number.isFinite)));}
console.log('NATIVE_WORKSHOP_FLAIL_PASS: saved tuning -> original loop/contact bake -> native equipped flail, '+Object.keys(flail.frames).length+' actions');
