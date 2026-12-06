import {createFlailVisual} from './flail-visual.mjs?v=settle468';
import {settleFlailBall} from './combat-flail-settle.mjs';

import {isIdleSlot} from './workshop-action-slots.mjs';
import {createFlailBodyContacts,resolveFlailContacts} from './flail-contact.mjs?v=skin3';
import {bakeFlailLoop} from './flail-loop.mjs?v=loop1';
import {normalizeFlailTuning} from './flail-tuning.mjs';
// Bake on load from the fitted combat rig. Playback is stateless and render-pass safe.
export async function prepareCombatFlail(T,{equipment,group,mixer,actions,draft,hand,metresToWorld}){
 let visual=equipment.attachment?.flail;if(!visual)return null;
 // An already-loaded equipment module may have constructed the older visual API.
 // Rebuild its small chain visual before resources are registered, retaining the fitted model.
 if(typeof visual.restoreChain!=='function'||typeof visual.showFlexible!=='function'){
  equipment.attachment.model.getObjectByName('FlailChain')?.material?.dispose();
  visual=createFlailVisual(T,equipment.attachment.model);equipment.attachment.flail=visual;
 }
 const tuning=normalizeFlailTuning(draft.flailPhysics?.tuning),records=new Map(),scale=metresToWorld;
 const bodyContacts=createFlailBodyContacts(T,group,{toPoint:p=>group.worldToLocal(p).divideScalar(scale),height:draft.height,radiusScales:normalizeFlailTuning(draft.flailPhysics?.tuning).bodyScales});
 const key=a=>JSON.stringify([a.clipId,a.start,a.end,a.speed,a.mode,a.loop]);
 const sampleBody=(a,t)=>{hand.restore();mixer.stopAllAction();const action=actions.get(a.clipId);action.reset().setLoop(T.LoopOnce,1);action.clampWhenFinished=true;action.play();mixer.setTime(t);hand.apply(draft.equipment.primaryHandPose);group.updateMatrixWorld(true);};
 for(const [slot,list] of Object.entries(draft.assignments))for(const a of list){
  if(!a||records.has(key(a))||!actions.has(a.clipId))continue;
  const duration=Math.max(1/60,(a.end-a.start)/a.speed);if(duration>120)continue;
  const poseAt=t=>{sampleBody(a,a.start+Math.min(a.end-a.start,t*a.speed));const tip=group.worldToLocal(visual.tip()).divideScalar(scale).toArray();return {hand:tip,tip};};
  const baked=bakeFlailLoop({groundY:0,ballRadius:tuning.radius,collidersAt:()=>bodyContacts(),length:tuning.length,mass:tuning.mass,damping:tuning.damping,fps:60,seconds:duration,loop:!!a.loop&&a.mode!=='pose',recover:!a.loop&&['one-handed-swing','one-handed-shield','hit'].includes(slot),poseAt});
  records.set(key(a),baked.frames.map(f=>({t:f.t,offset:f.ball.map((n,i)=>n-f.tip[i])})));
  await new Promise(r=>setTimeout(r,0));
 }
 hand.restore();mixer.stopAllAction();group.updateMatrixWorld(true);
 return {records,restore:()=>visual.restoreChain(),sample(selected,entity){
 const dead=entity?.alive===false&&selected.slot==='death';
 const display=point=>{const world=group.localToWorld(new T.Vector3(...point).multiplyScalar(scale));if(dead)visual.showFlexible(world,{length:tuning.length*scale,groundY:group.localToWorld(new T.Vector3()).y});else visual.show(world);};
 const settle=(point,tip)=>dead?settleFlailBall(point,tip,tuning.length,selected,{groundY:0,ballRadius:tuning.radius,capsules:bodyContacts()}):point;
const a=selected.assignment,frames=a&&records.get(key(a));if(!frames||isIdleSlot(selected.slot)||a.mode==='pose'){const tip=group.worldToLocal(visual.tip()).divideScalar(scale).toArray();const p=resolveFlailContacts([tip[0],tip[1]-tuning.length,tip[2]],tip,tuning.length,{groundY:0,ballRadius:tuning.radius,capsules:bodyContacts()}).ball;display(settle(p,tip));return;}const t=Math.max(0,(selected.time-a.start)/a.speed),i=Math.min(frames.length-2,Math.floor(t/frames.at(-1).t*(frames.length-1))),f=frames[i],next=frames[i+1],w=Math.max(0,Math.min(1,(t-f.t)/(next.t-f.t))),offset=new T.Vector3(...f.offset.map((n,j)=>n+(next.offset[j]-n)*w)).multiplyScalar(scale);const tip=group.worldToLocal(visual.tip()).divideScalar(scale),candidate=tip.clone().add(offset.divideScalar(scale));const p=resolveFlailContacts(candidate.toArray(),tip.toArray(),tuning.length,{groundY:0,ballRadius:tuning.radius,capsules:bodyContacts()}).ball;display(settle(p,tip.toArray()));}};
}
