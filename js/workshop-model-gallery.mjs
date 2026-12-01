import {addSunnyCombatLighting,prepareSunnyCombatMaterials} from './workshop-sunny-lighting.mjs?v=uniform-sun-preview2';
import * as THREE from 'three';
import {applyModelUpAxis} from './workshop-model-axis.mjs';

// One offscreen renderer and a serial queue; cards contain static images, not live scenes.
export function createModelGallery({entries,parseModel,root,onSelect,getSelected}){
 const strip=document.getElementById('modelGalleryStrip'),message=document.getElementById('modelGallerySelection');
 const cards=new Map(),queue=[],queued=new Set();let renderer=null,running=false,closed=false;
 function select(id){onSelect(id);refresh();}
 function refresh(){for(const [id,card] of cards)card.setAttribute('aria-pressed',String(id===getSelected()));const entry=entries.find(e=>e.id===getSelected());message.textContent=entry?entry.label+' selected. Use Load selected model to open it.':'Select a model, then load it.';}
 function dispose(scene){const textures=new Set(),materials=new Set(),geometry=new Set();scene?.traverse(o=>{if(o.geometry)geometry.add(o.geometry);for(const m of [o.material].flat().filter(Boolean)){materials.add(m);for(const t of Object.values(m))if(t?.isTexture)textures.add(t);}});for(const t of textures)t.dispose();for(const m of materials)m.dispose();for(const g of geometry)g.dispose();}
 async function thumbnail(entry){
  let model;
  try{
   const response=await fetch(new URL(entry.file,root));if(!response.ok)throw Error('Model unavailable: '+response.status);
   const loaded=await parseModel(await response.arrayBuffer(),entry.file,new URL('.',new URL(entry.file,root)).href);model=loaded.scene;
   if(closed)return;
   renderer??=new THREE.WebGLRenderer({antialias:true,alpha:false});renderer.setSize(240,280,false);renderer.setPixelRatio(1);renderer.outputColorSpace=THREE.SRGBColorSpace;renderer.toneMapping=THREE.ACESFilmicToneMapping;renderer.toneMappingExposure=1.15;
   const scene=new THREE.Scene();scene.background=new THREE.Color('#182c43');
   addSunnyCombatLighting(scene);prepareSunnyCombatMaterials(model);
   const holder=new THREE.Group();holder.add(model);applyModelUpAxis(THREE,holder,entry.upAxis||'Y');scene.add(holder);holder.updateMatrixWorld(true);
   const box=new THREE.Box3().setFromObject(holder,true),size=box.getSize(new THREE.Vector3()),center=box.getCenter(new THREE.Vector3());
   if(!Number.isFinite(size.y)||size.y<=0)throw Error('No visible model geometry');
   const half=Math.max(size.y/2,size.x/2/(240/280)) * 1.12;
   const camera=new THREE.OrthographicCamera(-half*240/280,half*240/280,half,-half,.01,Math.max(100,size.length()*10));
   camera.position.set(center.x,center.y,box.max.z+size.length()*2+1);camera.lookAt(center);camera.updateProjectionMatrix();
   renderer.render(scene,camera);
   const card=cards.get(entry.id),image=card.querySelector('img');image.src=renderer.domElement.toDataURL('image/png');image.hidden=false;card.querySelector('.model-thumbnail-status').hidden=true;
  }catch(error){const card=cards.get(entry.id);card.querySelector('.model-thumbnail-status').textContent='Preview unavailable';card.title=entry.label+' — '+error.message;}
  finally{dispose(model);renderer?.renderLists.dispose();}
 }
 async function pump(){if(running||closed)return;running=true;try{while(queue.length&&!closed){const entry=queue.shift();await thumbnail(entry);await new Promise(resolve=>setTimeout(resolve,0));}}finally{running=false;}}
 const observer=new IntersectionObserver(records=>{for(const record of records)if(record.isIntersecting){const entry=entries.find(e=>e.id===record.target.dataset.modelId);if(!queued.has(entry.id)){queued.add(entry.id);queue.push(entry);}observer.unobserve(record.target);}pump();},{root:strip,rootMargin:'0px 240px'});
 strip.replaceChildren();for(const entry of entries){const card=document.createElement('button');card.type='button';card.className='model-gallery-card';card.dataset.modelId=entry.id;card.setAttribute('aria-label','Select '+entry.label);card.setAttribute('aria-pressed','false');
  const picture=document.createElement('div');picture.className='model-thumbnail';const img=document.createElement('img');img.alt=entry.label+' — front view';img.hidden=true;img.draggable=false;img.width=240;img.height=280;
  const pending=document.createElement('span');pending.className='model-thumbnail-status';pending.textContent='Loading preview…';picture.append(img,pending);
  const label=document.createElement('span');label.className='model-gallery-label';label.textContent=entry.label;card.append(picture,label);card.onclick=()=>select(entry.id);cards.set(entry.id,card);strip.append(card);observer.observe(card);
 }
 let pointer=null,startX=0,startScroll=0,dragged=false;
 strip.addEventListener('pointerdown',event=>{if(event.button!==0||event.pointerType==='touch')return;pointer=event.pointerId;startX=event.clientX;startScroll=strip.scrollLeft;dragged=false;});
 strip.addEventListener('pointermove',event=>{if(pointer!==event.pointerId)return;const dx=event.clientX-startX;if(Math.abs(dx)>5&&!dragged){dragged=true;strip.setPointerCapture(pointer);strip.classList.add('dragging');}if(dragged){strip.scrollLeft=startScroll-dx;event.preventDefault();}});
 const end=()=>{pointer=null;strip.classList.remove('dragging');};strip.addEventListener('pointerup',end);strip.addEventListener('pointercancel',()=>{end();dragged=false;});strip.addEventListener('lostpointercapture',end);
 strip.addEventListener('click',event=>{if(dragged){event.preventDefault();event.stopPropagation();dragged=false;}},true);
 strip.addEventListener('dragstart',event=>event.preventDefault());
 strip.addEventListener('keydown',event=>{if(!['ArrowLeft','ArrowRight','Home','End'].includes(event.key))return;const list=[...cards.values()],index=list.indexOf(document.activeElement);const next=event.key==='Home'?0:event.key==='End'?list.length-1:Math.max(0,Math.min(list.length-1,index+(event.key==='ArrowRight'?1:-1)));event.preventDefault();list[next]?.focus();});
 document.getElementById('modelGalleryPrevious').onclick=()=>strip.scrollBy({left:-480,behavior:'smooth'});
 document.getElementById('modelGalleryNext').onclick=()=>strip.scrollBy({left:480,behavior:'smooth'});
 window.addEventListener('pagehide',()=>{closed=true;observer.disconnect();renderer?.dispose();},{once:true});
 refresh();return {refresh};
}
