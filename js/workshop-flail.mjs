import {createFlailChainGeometry} from './flail-chain.mjs';
import {createFlailBodyContacts,resolveFlailContacts} from './flail-contact.mjs?v=skin3';
import {bakeFlailLoop} from './flail-loop.mjs?v=loop1';
import {normalizeFlailTuning,readFlailTuning,writeFlailTuning,FLAIL_TUNING_KEY} from './flail-tuning.mjs';
import {clone} from 'three/addons/utils/SkeletonUtils.js';
import {assignedFlailRows,matchingFlailRow,animationRangeKey} from './workshop-animation-context.mjs';
export const flailRows=assignedFlailRows;
import {flailSignature} from './flail-bake-signature.mjs';
export {flailSignature};
export function createFlailPanel({THREE,host,getContext,resolve,choose,run,status,loadAsset}){
 const panel=document.createElement('details');panel.id='flailAnimations';panel.innerHTML='<summary>Flail animations — physics bakes</summary><p>Bakes every assigned animation slot and variation with the currently fitted flail. Select assignments in Model & Animations to review their baked motion. Bakes are saved with this Workshop draft. Collision bounds follow the animated body and modeled armor. Combat prepares its own bakes from the fitted rig.</p><div class="row"><button type="button" data-bake>Auto-generate flail animations</button><button type="button" data-lab>Open flail simulator lab</button><button type="button" data-tuning>Use lab settings</button></div><p data-settings></p><p data-status role="status"></p><div data-rows></div>';host.append(panel);
 const $=s=>panel.querySelector(s);let previewToken=0;let generation=0,selectedRow=null,activeRecord=null,visual=null,hiddenSocket=null,assets=null,baking=false,contactModel=null,contactHeight=null,liveContacts=null;
 const mat=new THREE.MeshStandardMaterial({color:0x9badb5,metalness:.6,roughness:.4});
 async function ensureVisual(){if(visual)return;const [h,b]=await Promise.all([loadAsset('assets/models/weapons/flail-pieces/handle-128.glb'),loadAsset('assets/models/weapons/flail-pieces/head-128.glb')]);visual=new THREE.Group();const handle=new THREE.Group();handle.add(h);const ball=new THREE.Group();ball.add(b);ball.scale.setScalar(.3);const chain=new THREE.Mesh(createFlailChainGeometry(THREE),mat);visual.add(handle,chain,ball);assets={handle,ball,chain};getContext().scene.add(visual);visual.visible=false;}
 function clear(){previewToken++;if(visual)visual.visible=false;if(hiddenSocket)hiddenSocket.visible=true;hiddenSocket=null;activeRecord=null;}
 async function preview(){
  const ctx=getContext(),row=matchingFlailRow(ctx.draft,resolve,ctx.previewAssignment);clear();const token=previewToken;
  const label=document.getElementById('weaponAnimationState');
  if(ctx.draft.equipment.main!=='flail'){if(label)label.textContent='Preview uses the equipped weapon and its hand constraints.';return;}
  if(!row){if(label)label.textContent='Flail: assign this exact animation range, then generate its bake.';return;}
  const record=ctx.draft.flailPhysics?.bakes?.[row.id],signature=await flailSignature(ctx.draft,row,tuning(ctx.draft),ctx.fit);
  if(token!==previewToken)return;
  if(!record||record.signature!==signature){if(label)label.textContent='Flail: '+(record?'needs rebake':'not baked')+' for '+row.slot+'.';return;}
  await ensureVisual();if(token!==previewToken||getContext().draft!==ctx.draft||getContext().draft.equipment.main!=='flail')return;
  selectedRow=row.id;activeRecord=record;hiddenSocket=ctx.socket;if(label)label.textContent='Baked flail preview: '+row.slot+' · '+row.clip.name;
 }
 function tuning(d){return normalizeFlailTuning(d.flailPhysics?.tuning||readFlailTuning())}
 async function refresh(){const token=++generation,{draft:d,model,fit}=getContext(),rows=flailRows(d,resolve),t=tuning(d);$('[data-settings]').textContent=`Chain ${t.length.toFixed(2)} m · head ${t.mass.toFixed(2)} kg`;$('[data-bake]').disabled=baking||!model||!rows.length||d.equipment.main!=='flail';$('[data-rows]').replaceChildren();if(!rows.length)$('[data-status]').textContent='Assign animations to the MOB to populate this list.';else if(d.equipment.main!=='flail')$('[data-status]').textContent='Equip Flail in the main hand to generate and preview its physics.';else if(!baking)$('[data-status]').textContent='Select a row to preview. Preview uses body collision bounds; review the result in motion.';
 for(const row of rows){const sig=await flailSignature(d,row,t,fit);if(token!==generation)return;const record=d.flailPhysics?.bakes?.[row.id],valid=record?.signature===sig;if(selectedRow===row.id&&activeRecord&&!valid)clear();const button=document.createElement('button');button.type='button';button.dataset.flailRow=row.id;button.style.display='block';button.style.width='100%';button.style.textAlign='left';button.textContent=`${row.slot}${row.source!==row.slot?' (fallback: '+row.source+')':''}: ${row.clip.name} — ${valid?'Baked · review':record?'Needs rebake':'Not baked'}`;button.onclick=run(async()=>{clear();selectedRow=row.id;choose(row.assignment.clipId,row.assignment);if(valid&&d.equipment.main==='flail'){await preview();status('Previewing baked flail: '+row.clip.name);}else status('Previewing character motion; generate its flail bake to see the simulated weapon.');});$('[data-rows]').append(button);}
 await preview();
 }
 function rod(mesh,a,b,width=1){const av=new THREE.Vector3(...a),bv=new THREE.Vector3(...b),v=bv.clone().sub(av);mesh.position.copy(av).add(bv).multiplyScalar(.5);mesh.scale.set(width,v.length(),width);mesh.quaternion.setFromUnitVectors(new THREE.Vector3(0,1,0),v.normalize())}
 function contacts(ctx){
  if(contactModel!==ctx.model||contactHeight!==JSON.stringify([ctx.draft.height,tuning(ctx.draft).bodyScales])){contactModel=ctx.model;contactHeight=JSON.stringify([ctx.draft.height,tuning(ctx.draft).bodyScales]);liveContacts=createFlailBodyContacts(THREE,ctx.model,{height:ctx.draft.height,radiusScales:tuning(ctx.draft).bodyScales});}
  ctx.model.updateWorldMatrix(true,true);return liveContacts();
 }
 function sample(time){if(!activeRecord||!assets)return;const ctx=getContext(),row=flailRows(ctx.draft,resolve).find(r=>r.id===selectedRow);if(!row||ctx.selected!==row.assignment.clipId||animationRangeKey(ctx.previewAssignment)!==animationRangeKey(row.assignment)||ctx.draft.equipment.main!=='flail'){clear();return;}const frames=activeRecord.frames,t=Math.max(0,Math.min(frames.at(-1).t,(row.assignment.mode==='pose'?0:time/(row.assignment.speed||1)))),index=frameIndex(frames,t),a=frames[index],b=frames[index+1],w=Math.max(0,Math.min(1,(t-a.t)/(b.t-a.t))),p=Object.fromEntries(['hand','tip','ball'].map(k=>[k,a[k].map((v,i)=>v+(b[k][i]-v)*w)]));const socket=ctx.socket;if(!socket){clear();return;}const live=liveFlailPose(THREE,socket,p);live.ball=resolveFlailContacts(live.ball,live.tip,tuning(ctx.draft).length,{groundY:0,ballRadius:tuning(ctx.draft).radius*live.scale,capsules:contacts(ctx)}).ball;visual.visible=true;if(hiddenSocket)hiddenSocket.visible=false;rod(assets.handle,live.hand,live.tip,.55*live.scale);const direction=new THREE.Vector3(...live.tip).sub(new THREE.Vector3(...live.ball)).normalize();assets.ball.scale.setScalar(.3*live.scale);assets.ball.position.fromArray(live.ball);assets.ball.quaternion.setFromUnitVectors(new THREE.Vector3(0,1,0),direction);rod(assets.chain,live.tip,new THREE.Vector3(...live.ball).addScaledVector(direction,.135*live.scale).toArray(),live.scale);}
 async function generate(){const ctx=getContext(),d=ctx.draft;if(!ctx.model||d.equipment.main!=='flail'||!ctx.socket)throw Error('Equip a flail on the model first.');clear();baking=true;try{const t=tuning(d);d.flailPhysics??={version:1,tuning:t,bakes:{}};d.flailPhysics.tuning=t;d.flailPhysics.bakes??={};const rows=flailRows(d,resolve);
 for(const [i,row] of rows.entries()){$('[data-status]').textContent=`Baking ${i+1}/${rows.length}: ${row.clip.name}`;await new Promise(r=>setTimeout(r,0));const signature=await flailSignature(d,row,t,ctx.fit);if(d.flailPhysics.bakes[row.id]?.signature===signature)continue;
 const root=clone(ctx.model),parent=new THREE.Group();ctx.model.parent.updateWorldMatrix(true,false);parent.matrix.copy(ctx.model.parent.matrixWorld);parent.matrixAutoUpdate=false;parent.add(root);const socket=root.getObjectByName(ctx.socket.name);if(!socket)throw Error('Flail hand socket missing');const mixer=new THREE.AnimationMixer(root),clip=ctx.bound(row.clip).clone();for(const track of clip.tracks){const dot=track.name.lastIndexOf('.'),id=track.name.slice(0,dot),original=ctx.model.getObjectByProperty('uuid',id);if(original)track.name=original.name+track.name.slice(dot);}
 const action=mixer.clipAction(clip);action.setLoop(THREE.LoopOnce,1);action.clampWhenFinished=true;action.play();const a=row.assignment,seconds=a.mode==='pose'?1:Math.max(1/60,(a.end-a.start)/a.speed);if(seconds>120)throw Error('Flail bake supports clips up to 120 seconds.');const looping=!!a.loop&&a.mode!=='pose',cycles=looping?3:1;
 const poseAt=time=>{action.time=a.mode==='pose'?a.start:a.start+Math.min(a.end-a.start-.000001,(looping?time%seconds:Math.min(time,seconds))*a.speed);mixer.update(0);parent.updateMatrixWorld(true);return {hand:socket.localToWorld(new THREE.Vector3(0,-.08,0)).toArray(),tip:socket.localToWorld(new THREE.Vector3(0,.47,0)).toArray()}};
 const bodyContacts=createFlailBodyContacts(THREE,root,{height:d.height,radiusScales:t.bodyScales}),ballRadius=t.radius*Math.abs(socket.getWorldScale(new THREE.Vector3()).x);const baked=bakeFlailLoop({groundY:0,ballRadius,collidersAt:()=>bodyContacts(),length:t.length,mass:t.mass,damping:t.damping,fps:60,poseAt,seconds,loop:looping,recover:!looping&&['one-handed-swing','one-handed-shield','hit'].includes(row.slot)});const frames=baked.frames;
 if(frames.length<2)throw Error('Animation is too short to bake');d.flailPhysics.bakes[row.id]={signature,clipId:row.clip.id,assignment:structuredClone(a),fps:60,space:'workshop-world-metres',frames,reviewRequired:true};mixer.stopAllAction();mixer.uncacheRoot(root);
 }
 const previewRow=rows.find(r=>r.assignment.clipId===ctx.selected)||rows.find(r=>r.id===selectedRow)||rows[0];
 if(previewRow){choose(previewRow.assignment.clipId,previewRow.assignment);selectedRow=previewRow.id;await preview();}
 status('Flail bakes generated and playing. Save draft or export to keep them.');}finally{baking=false;await refresh();}}
 $('[data-bake]').onclick=run(generate);$('[data-lab]').onclick=()=>{writeFlailTuning(tuning(getContext().draft));window.open('flail-test.html','flail-simulator','noopener');};$('[data-tuning]').onclick=()=>{const d=getContext().draft;d.flailPhysics??={version:1,bakes:{}};d.flailPhysics.tuning=readFlailTuning();clear();refresh();};window.addEventListener('storage',e=>{if(e.key===FLAIL_TUNING_KEY)$('[data-status]').textContent='Lab settings changed. Click “Use lab settings” to apply and rebake.'});panel.addEventListener('toggle',()=>{if(panel.open)refresh()});
 return {refresh,sample,clear,preview};
}

function frameIndex(frames,t){let lo=0,hi=frames.length-1;while(lo+1<hi){const mid=(lo+hi)>>1;if(frames[mid].t<=t)lo=mid;else hi=mid;}return Math.min(lo,frames.length-2);}

// Keep rigid handle placement live. Only the simulated tip-to-head displacement is baked.
export function liveFlailPose(T,socket,sample){
 socket.updateWorldMatrix(true,false);
 const hand=socket.localToWorld(new T.Vector3(0,-.08,0)),tip=socket.localToWorld(new T.Vector3(0,.47,0));
 const ball=tip.clone().add(new T.Vector3(...sample.ball).sub(new T.Vector3(...sample.tip)));
 return {hand:hand.toArray(),tip:tip.toArray(),ball:ball.toArray(),scale:Math.abs(socket.getWorldScale(new T.Vector3()).x)};
}
