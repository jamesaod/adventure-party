// Resolve saved grips with production code offline; native actors own the sockets.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import {normalizeFlailTuning} from '../js/flail-tuning.mjs';
export async function prepareEquipment({repo,out,THREE,GLTFLoader,model,draft,bindBounds}){
 const load=p=>import(new URL('../'+p,import.meta.url));
 const {studioWeapon,findWeaponHand,findLeftHand:findWeaponLeftHand,createWeaponAttachment,normalizeOffHandEquipment}=await load('js/studio-equipment.mjs');
 const {findHumanoidBone}=await load('js/humanoid-rig.mjs');
 const {ARROW_VISUAL}=await load('js/arrow-visual-profile.mjs');
 const {backItem,createBackAttachment}=await load('js/studio-back-equipment.mjs');
 const {savedFit}=await load('js/mob-workshop-fit-store.mjs');
 const {studioShield,findLeftHand,createShieldAttachment}=await load('js/studio-shield.mjs');
 const descriptors=[],live=[];
 const metresToWorld=bindBounds.getSize(new THREE.Vector3()).y/draft.height;
 model.userData.workshopPhysicalEquipment=true;model.userData.workshopEquipmentMetresToWorld=metresToWorld;
 async function asset(file){
  const bytes=fs.readFileSync(path.join(repo,file));const hash=crypto.createHash('sha256').update(bytes).digest('hex');const filename='eq-'+hash.slice(0,16)+'.glb';
  // Godot extracts embedded images into file names. Short labels avoid Windows
  // path-length failures; preserve every original buffer byte and visual property.
  const length=bytes.readUInt32LE(12),json=JSON.parse(bytes.subarray(20,20+length));
  (json.images||[]).forEach((image,i)=>{image.name='image'+i;});
  let text=Buffer.from(JSON.stringify(json));text=Buffer.concat([text,Buffer.alloc((4-text.length%4)%4,32)]);
  const header=Buffer.from(bytes.subarray(0,20)),tail=bytes.subarray(20+length);header.writeUInt32LE(20+text.length+tail.length,8);header.writeUInt32LE(text.length,12);const output=Buffer.concat([header,text,tail]);
  fs.writeFileSync(path.join(out,filename),output);
  const g=await new GLTFLoader().register(()=>({name:'headless',loadMaterial:()=>Promise.resolve(new THREE.MeshStandardMaterial())})).parseAsync(bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength),'');return {root:g.scene,source:file,sha256:hash,generatedSha256:crypto.createHash('sha256').update(output).digest('hex'),file:filename};
 }
 function register(slot,item,source,bone,attachment){
  model.updateMatrixWorld(true);source.root.updateWorldMatrix(true,true);
  const matrix=bone.matrixWorld.clone().invert().multiply(source.root.matrixWorld);
  const hidden=[];source.root.traverse(n=>{if(!n.visible)hidden.push(n.name);});
  const descriptor={slot,item,file:source.file,source:source.source,sha256:source.sha256,generatedSha256:source.generatedSha256,bone:bone.name,matrix:matrix.toArray(),hidden,restStrings:[]};
  if(attachment.socket)descriptor.contactMatrix=source.root.matrixWorld.clone().invert().multiply(attachment.socket.matrixWorld).toArray();
  source.root.traverse(n=>{if(n.name==='ProceduralBowString'){n.updateWorldMatrix(true,false);descriptor.restStrings.push(source.root.matrixWorld.clone().invert().multiply(n.matrixWorld).toArray());}});
  descriptors.push(descriptor);live.push({root:source.root,bone,attachment});
 }
 for(const slot of ['main','off']){
 const weapon=studioWeapon(draft.equipment[slot]);
 if(!weapon)continue;
 const source=await asset(weapon.file),hand=slot==='off'?findWeaponLeftHand(model):findWeaponHand(model,weapon);
 const settings=savedFit(draft,slot)||draft.equipment.grips[slot];
 if(!settings)throw Error('No saved '+slot+' fit');
 if(slot==='off'&&normalizeOffHandEquipment(settings).rightHand!==weapon.id)throw Error('Unsupported off-hand weapon');
 const attachment=createWeaponAttachment(THREE,hand,source.root,{...settings,rightHand:weapon.id},{attachmentHand:slot==='off'?'left':weapon.attachmentHand});
 register(slot,weapon.id,source,hand,attachment);
 }
 if(draft.equipment.shield&&draft.equipment.shield!=='none'){
  const shield=studioShield(draft.equipment.shield);if(!shield)throw Error('Unknown shield');
  const source=await asset(shield.file),hand=findLeftHand(model);
  const attachment=createShieldAttachment(THREE,hand,source.root,savedFit(draft,'shield')||{leftHandShield:shield.id});
  register('shield',shield.id,source,hand,attachment);
 }
 const back=backItem(draft.equipment.back);
 if(back){const source=await asset(back.file);const fit=savedFit(draft,'back')||draft.equipment.grips.back;const attachment=createBackAttachment(THREE,model,source.root,{...fit,item:back.id},{metresToWorld});register('back',back.id,source,attachment.anchor.parent,attachment);}
 const flailEntries=live.filter(a=>a.attachment?.flail);
 let flailContacts=null;
 if(flailEntries.length){const {createFlailBodyContacts}=await load('js/flail-contact.mjs');flailContacts=createFlailBodyContacts(THREE,model,{toPoint:p=>model.worldToLocal(p).divideScalar(metresToWorld),height:draft.height,radiusScales:normalizeFlailTuning(draft.flailPhysics?.tuning).bodyScales});}
 return {descriptors,attachments:()=>Object.fromEntries(live.map((entry,i)=>[descriptors[i].slot,entry.attachment])),sockets:()=>Object.fromEntries(live.map((entry,i)=>[descriptors[i].slot,entry.attachment?.socket||entry.attachment?.anchor])),async bakeFlail(mixer,a,slot){
  for(const flailEntry of flailEntries){
  const {bakeFlailLoop}=await load('js/flail-loop.mjs');const {resolveFlailContacts}=await load('js/flail-contact.mjs');const {settleFlailBall}=await load('js/combat-flail-settle.mjs');const {normalizeFlailTuning}=await load('js/flail-tuning.mjs');
  const tuning=normalizeFlailTuning(draft.flailPhysics?.tuning),duration=Math.max(1/60,(a.end-a.start)/a.speed);
  const poseAt=t=>{mixer.setTime(a.start+Math.min(a.end-a.start,t*a.speed));model.updateMatrixWorld(true);const tip=model.worldToLocal(flailEntry.attachment.flail.tip()).divideScalar(metresToWorld).toArray();return {hand:tip,tip};};
  const baked=bakeFlailLoop({seconds:duration,poseAt,loop:!!a.loop&&a.mode!=='pose',recover:!a.loop&&['one-handed-swing','one-handed-shield','hit','flail'].includes(slot),groundY:0,ballRadius:tuning.radius,collidersAt:()=>flailContacts(),length:tuning.length,mass:tuning.mass,damping:tuning.damping,fps:60});
  const d=descriptors[live.indexOf(flailEntry)];d.flail??={length:tuning.length,radius:tuning.radius,metresToModel:metresToWorld,frames:{}};
  d.flail.frames[slot]=baked.frames.map(f=>{poseAt(f.t);const idle=slot==='idle'||slot.endsWith('-idle')||a.mode==='pose';const base=idle?resolveFlailContacts([f.tip[0],f.tip[1]-tuning.length,f.tip[2]],f.tip,tuning.length,{groundY:0,ballRadius:tuning.radius,capsules:flailContacts()}).ball:f.ball;const ball=(slot==='death'||slot.startsWith('death__variant_'))?settleFlailBall(f.ball,f.tip,tuning.length,{assignment:a,time:a.start+f.t*a.speed},{groundY:0,ballRadius:tuning.radius,capsules:flailContacts()}):base;return {t:f.t,offset:ball.map((n,i)=>n-f.tip[i]),...(draft._flailDebug?{capsules:flailContacts()}: {})};});
  }
 },captureProjectileSocket(){
  for(let i=0;i<live.length;i++){
   const a=live[i];if(descriptors[i].slot!=='main')continue;
   a.attachment.setDrawn?.(true);model.updateMatrixWorld(true);
   a.root.traverse(node=>{if(node.userData.drawnArrow&&node.visible){
    const point=node.localToWorld(new THREE.Vector3(0,1,0));a.bone.worldToLocal(point);
    descriptors[i].projectileSocket={schema:1,bone:a.bone.name,position:point.toArray(),source:'workshop-drawn-arrow-tip'};
   }});
   if(!descriptors[i].projectileSocket&&/bow/.test(descriptors[i].item)){
    const nock=findHumanoidBone(model,'rightIndex1')||findHumanoidBone(model,'rightHand');
    if(!nock)throw Error('Missing authored bow nock hand');
    const tail=nock.getWorldPosition(new THREE.Vector3()),grip=a.bone.getWorldPosition(new THREE.Vector3());
    const direction=grip.sub(tail).normalize();
    const tip=tail.addScaledVector(direction,ARROW_VISUAL.lengthMetres*metresToWorld);
    a.bone.worldToLocal(tip);
    descriptors[i].projectileSocket={schema:1,bone:a.bone.name,position:tip.toArray(),source:'procedural-bow-string-tip-formula'};
   }
   a.attachment.setDrawn?.(false);
  }
 },references(){model.updateMatrixWorld(true);return live.map((a,i)=>({slot:descriptors[i].slot,matrix:a.root.matrixWorld.toArray()}));},dispose(){for(const a of live)a.attachment.detach();}};
}
