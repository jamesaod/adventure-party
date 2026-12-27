import {furnishHomes} from './furnish-homes.mjs';
import {streetDetails} from './alderwick-street.mjs';
import {placeMarket} from './alderwick-market.mjs';
import {placeGrass,grassDistance} from './exploration-grass.mjs';
import {placePaving,pavingCode} from './town-paving.mjs';
import {isCityPaving,SIDEWALK_HEIGHT} from './city-sidewalk.mjs';
import {createRoadTileBank} from './broken-stone-road.mjs';
import {loadExplorationSky} from './exploration-skies.mjs';
import {stoneReliefSwitch} from './exploration-wall-relief.mjs?v=R238C274';
import {accessibleFloor} from './exploration-accessibility.mjs?v=R238C274';
import {wallFaceMaterial,quarterOutsidePolygons,outsideSurface} from './wall-surfaces.mjs?v=R238C274';
import {quarterAt,quarterFloor,quarterSegments,ceilingKind} from './quarter-walls.mjs?v=R238C274';
import {placeGates,loadGate} from './gatehouse.mjs';
import {placeForts} from './fortifications.mjs';
import {loadHomes,placeHomes,houseBacking} from './house-mesh.mjs';
import {installPaintedAmbient} from './exploration-painted-ambient.mjs?v=R238C274';
import {createGroundTileBank} from './terrain-transition.mjs?v=R238C274';
import {hasOutdoorGrass,hasDirtGround,groundKind,grassNeighborMask} from './exploration-ground.mjs?v=R238C274';
import {torchAnimation} from './exploration-scene-style.mjs?v=R238C274';
import {isOutdoor,OUTDOOR_AMBIENT} from './exploration-environment.mjs?v=R238C262';
import {effectiveEdges,edgeGeometry,doorKey} from './exploration-edges.mjs?v=R238C274';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {wallFrameGeometry,explorationMaterials,explorationDoor,explorationDoorWidth,SCENE_STYLE,torchPlacement,CELL,HEIGHT} from './exploration-materials.mjs?v=R238C274';
import {FACINGS,cellKey,createExplorationState,act} from './exploration-core.mjs?v=R238C274';
import {explorationMapMarkup} from './exploration-map.mjs?v=R238C274';
import {discoveryKey,restoreDiscovery,revealDiscovery,saveDiscovery} from './exploration-discovery.mjs?v=R238C274';
import {testContext,testStateKey,exitUrl} from './exploration-test-context.mjs?v=R238C274';
import {createEncounterClient} from './exploration-encounter-client.mjs?v=R238C274';
const $=id=>document.getElementById(id),canvas=$('view'),viewport=$('viewport');
const EYE=SCENE_STYLE.eyeMetres,doors=new Map(),flames=[];
let encounterClient,returnMessage,context,spawn,discovery,renderer,map,state,camera,scene,motion=null,frame,resizeObserver;
const reduced=matchMedia('(prefers-reduced-motion: reduce)').matches;
function message(text){if(!text)return;const li=document.createElement('li');li.textContent=text;$('messages').append(li);while($('messages').children.length>3)$('messages').firstChild.remove();}
function status(){ revealDiscovery(map,state,discovery);try{const storage=context?sessionStorage:localStorage;storage.setItem(context?testStateKey(context,'discovery'):discoveryKey(map),saveDiscovery(discovery));if(context)storage.setItem(testStateKey(context,'doors'),JSON.stringify([...state.openDoors]));}catch{$('mapSaveStatus').textContent='Map remembered for this visit only (browser storage unavailable).';} $('areaMap').innerHTML=explorationMapMarkup(map,state,discovery);$('mapPosition').textContent=`Party: ${state.x+1}, ${state.z+1} · ${FACINGS[state.facing]}`; $('position').textContent=`Square ${state.x+1}, ${state.z+1} · ${state.steps} steps · ${state.visited.size} squares explored`;$('facing').textContent=FACINGS[state.facing];canvas.dataset.position=`${state.x},${state.z},${state.facing}`;const place=map.landmarks?.find(p=>p.x===state.x&&p.z===state.z);if(place)$('landmark').textContent=place.text;}
function box(w,h,d,material,x,y,z,parent=scene){const mesh=new THREE.Mesh((Array.isArray(material)&&material.some(m=>m.userData.cityWall))?wallFrameGeometry(w,h,d,x,y,z):new THREE.BoxGeometry(w,h,d),material);mesh.position.set(x,y,z);mesh.castShadow=true;mesh.receiveShadow=true;parent.add(mesh);return mesh;}
function resize(){
 const r=viewport.getBoundingClientRect();
 if(!r.width||!r.height)return;
 const pixel=$('pixelView').checked;
 const scale=(window.devicePixelRatio||1)*(pixel?.5:1);
 renderer.setSize(Math.max(1,Math.round(r.width*scale)),Math.max(1,Math.round(r.height*scale)),false);
 canvas.classList.toggle('pixel',pixel);
 camera.aspect=r.width/r.height;camera.updateProjectionMatrix();
}
function command(action){if(!state||motion||$('patrol')?.disabled)return;if(encounterClient?.defeated()){message('Carl is defeated. Restart the test to begin again.');return;}const previous={x:state.x,z:state.z,facing:state.facing};const old={x:camera.position.x,z:camera.position.z,yaw:camera.rotation.y};const result=act(map,state,action);message(result.message);if(!result.changed)return;status();if(result.moved&&encounterClient?.begin(state,previous)){motion={};return;}if(context&&result.moved){const url=exitUrl(context,state.x,state.z);if(url){motion={};location.assign(url);return;}}const yaw=old.yaw+(action==='left'?Math.PI/2:action==='right'?-Math.PI/2:0);motion={start:performance.now(),duration:reduced?1:190,old,x:state.x*CELL,z:state.z*CELL,yaw};}
const town=new URLSearchParams(location.search).get('town')==='alderwick';
const probe=town&&new URLSearchParams(location.search).has('probe');
async function start(){
 context=new URLSearchParams(location.search).get('test')==='1'?testContext(location.search,sessionStorage):null;
 if(context){map=context.map;spawn=context.spawn;$('returnLink').href='map-editor.html?map='+encodeURIComponent(context.map.id);$('returnLink').textContent='Return to editor';$('mapSaveStatus').textContent='Test discovery is separate from your saved design.';document.querySelector('.notes').hidden=true;document.querySelector('footer').textContent='Editor test - gold rings are exits - Esc returns to editor - design remains unchanged';}else{const response=await fetch(town?'data/exploration/alderwick.json':'data/exploration/old-tollhouse.json?v=R238C210');if(!response.ok)throw Error('Map could not load.');map=await response.json();spawn=map.start;}
 if(town){
  const notes=document.querySelector('.notes');
  notes.querySelector('h3').textContent='Alderwick';
  notes.querySelector('.muted').textContent='The west and east roads lead to the other two gates.';
  notes.querySelector('p').textContent='Follow the road north from the cottages. Face the south gate and press F to raise it. The cathedral overlooks the far side of the market.';
 }
 state=createExplorationState(map);Object.assign(state,spawn);state.visited=new Set([cellKey(state.x,state.z)]);let saved=null;try{saved=(context?sessionStorage:localStorage).getItem(context?testStateKey(context,'discovery'):discoveryKey(map));if(context){const opened=JSON.parse(sessionStorage.getItem(testStateKey(context,'doors'))||'null');if(Array.isArray(opened))state.openDoors=new Set(opened.filter(key=>map.doors.some(d=>doorKey(d)===key)));}}catch{}discovery=restoreDiscovery(map,saved);if(map.encounters?.length){encounterClient=createEncounterClient(map,context);returnMessage=encounterClient.restore(state);map.party=encounterClient.roster();}
 renderer=new THREE.WebGLRenderer({canvas,antialias:true});renderer.setPixelRatio(1);renderer.outputColorSpace=THREE.SRGBColorSpace;renderer.shadowMap.enabled=true;renderer.shadowMap.type=THREE.PCFSoftShadowMap;renderer.shadowMap.autoUpdate=false;renderer.shadowMap.needsUpdate=true;
 scene=new THREE.Scene();const skyCanvas=document.createElement('canvas');skyCanvas.width=512;skyCanvas.height=256;
 const skyContext=skyCanvas.getContext('2d'),skyGradient=skyContext.createLinearGradient(0,0,0,256);skyGradient.addColorStop(0,'#346da7');skyGradient.addColorStop(.5,'#9dc7e6');skyGradient.addColorStop(1,'#dbe3df');skyContext.fillStyle=skyGradient;skyContext.fillRect(0,0,512,256);
 skyContext.fillStyle='rgba(255,255,255,.25)';for(let i=0;i<16;i++){skyContext.beginPath();skyContext.ellipse((i*137)%512,35+(i*31)%85,35+i%4*8,7+i%3*3,0,0,Math.PI*2);skyContext.fill();}
 const skyTexture=new THREE.CanvasTexture(skyCanvas);skyTexture.colorSpace=THREE.SRGBColorSpace;scene.background=skyTexture;try{const chosenSky=await loadExplorationSky(THREE,map.skybox);if(chosenSky){skyTexture.dispose();scene.background=chosenSky;}}catch(error){console.warn('Sky image unavailable; using classic sky.',error);}canvas.dataset.skybox=map.skybox||'default';
 // Allow a view from one corner to the opposite roofline, including overhangs.
 const diagonal=Math.hypot(map.width,map.height)*CELL;
 const far=Math.max(65,diagonal+4*CELL);
 const wide=Math.max(map.width,map.height)>=32;
 scene.fog=wide?new THREE.FogExp2('#a2b7c8',.84/diagonal):new THREE.FogExp2('#24211c',.025);
 camera=new THREE.PerspectiveCamera(66,1,.05,far);camera.rotation.order='YXZ';camera.position.set(state.x*CELL,EYE,state.z*CELL);camera.rotation.y=-state.facing*Math.PI/2;scene.add(camera);
 const {cityFloors,cityWalls,woodFloor,wall,wallEnhanced,floor,grass,wood,woodWall,woodCeiling,ceiling,groundImages}=await explorationMaterials(renderer,{outdoor:hasOutdoorGrass(map),dirt:hasDirtGround(map),wallRelief:true});
 const [homes,gateParts]=await Promise.all([loadHomes(map),loadGate(map)]);
 const backing=houseBacking(homes);
 const gates=placeGates(scene,map,CELL,gateParts);
 function syncGates(instant){
  for(const [id,leaf] of gates){
   if(instant)leaf.userData.raised=state.openDoors.has(id);
   const target=state.openDoors.has(id)?4.05:0;
   if(leaf.position.y!==target){
    leaf.position.y=instant||reduced||Math.abs(leaf.position.y-target)<.005?target:THREE.MathUtils.lerp(leaf.position.y,target,.18);
    renderer.shadowMap.needsUpdate=true;scene.children.forEach(o=>{if(o.isDirectionalLight)o.shadow.needsUpdate=true});
   }
  }
 }
 canvas.dataset.forts=String(placeForts(scene,map,CELL,backing));

 const faceMaterials=(record,reverse=false)=>{

  const base=cityWalls[wallFaceMaterial(record)]||(wallFaceMaterial(record)==='wood'?woodWall:wall),a=cityWalls[wallFaceMaterial(record,'a')]||(wallFaceMaterial(record,'a')==='wood'?woodWall:wall),b=cityWalls[wallFaceMaterial(record,'b')]||(wallFaceMaterial(record,'b')==='wood'?woodWall:wall);return [base,base,base,base,reverse?b:a,reverse?a:b];};
 const {ambient,lantern:lamp,torch:torchLight}=SCENE_STYLE;
 scene.add(new THREE.HemisphereLight(ambient.sky,ambient.ground,ambient.intensity));
 const lantern=new THREE.PointLight(lamp.color,lamp.intensity,lamp.range,lamp.decay);lantern.position.set(0,lamp.height-EYE,lamp.offsetZ);lantern.castShadow=true;lantern.shadow.mapSize.set(lamp.shadowPixels,lamp.shadowPixels);lantern.shadow.bias=-.002;lantern.shadow.camera.near=lamp.shadowNear;camera.add(lantern);
 const accessibility=accessibleFloor(map,state);
 const wallCells=[],floorCells=[];for(let z=0;z<map.height;z++)for(let x=0;x<map.width;x++)(map.grid[z][x]==='#'?wallCells:floorCells).push({x,z});
 const tiles=(cells,height,y,material)=>{
  cells=cells.filter(p=>accessibility.at(p));
  const curved=cells.filter(p=>quarterAt(map,p.x,p.z)),flat=cells.filter(p=>!quarterAt(map,p.x,p.z));
  if(flat.length){const mesh=new THREE.InstancedMesh(new THREE.BoxGeometry(CELL,height,CELL),material,flat.length),matrix=new THREE.Matrix4();flat.forEach((p,i)=>mesh.setMatrixAt(i,matrix.makeTranslation(p.x*CELL,y,p.z*CELL)));mesh.instanceMatrix.needsUpdate=true;mesh.castShadow=true;mesh.receiveShadow=true;scene.add(mesh);}
  for(const p of curved){const poly=quarterFloor(quarterAt(map,p.x,p.z)),positions=[],uv=[],ceilingFace=y>0,surface=ceilingFace?y-height/2:y+height/2;
   for(let i=1;i<poly.length-1;i++)for(const q of ceilingFace?[poly[0],poly[i],poly[i+1]]:[poly[0],poly[i+1],poly[i]]){positions.push(q.x*CELL,surface,q.z*CELL);const rc=material.userData.roadCell;uv.push(...(rc?[q.x-rc.x+.5,1-(q.z-rc.z+.5)]:[q.x,q.z]));}
   const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(positions,3));g.setAttribute('uv',new THREE.Float32BufferAttribute(uv,2));g.computeVertexNormals();const mesh=new THREE.Mesh(g,material);mesh.receiveShadow=true;scene.add(mesh);
  }
 };
 if(map.version!==2)tiles(wallCells,HEIGHT,HEIGHT/2,wall);
 const beforeCeiling=scene.children.length;
 for(const kind of ['stone','wood'])tiles(floorCells.filter(p=>!isOutdoor(map,p.x,p.z)&&ceilingKind(map,p.x,p.z)===kind),.12,HEIGHT-.06,kind==='wood'?woodCeiling:ceiling);
 const ceilings=scene.children.slice(beforeCeiling);
 // Ground is independent of ceiling/sky. Both views use the same composed
 // alpha-mask tiles, with one repeat per authored square (never per hex).
 const sky=OUTDOOR_AMBIENT,bank=hasDirtGround(map)?createGroundTileBank(groundImages):null;
 const roads=createRoadTileBank({base:bank});
 const groundMaterials=new Map(),groundGroups=new Map();
 const groundMaterial=(kind,mask,outdoor,cell={x:0,z:0})=>{const key=`${kind}:${mask}:${outdoor}${isCityPaving(kind)||cityFloors[kind]?':'+cell.x+','+cell.z:''}`;
  if(!groundMaterials.has(key)){
   let material=pavingCode[kind]?new THREE.MeshStandardMaterial({color:0x605446}):(cityFloors[kind]||(kind==='grass'?grass:floor)).clone();
   if(outdoor&&kind==='grass'&&grass?.userData.meadow){material.onBeforeCompile=grass.onBeforeCompile;groundMaterials.set(key,material);groundGroups.set(key,[]);return key;}
   if(cityFloors[kind]){material.map=cityFloors[kind].map.clone();material.map.offset.set(cell.x*.5,-cell.z*.5);material.userData.roadCell=cell;}
   if(kind==='dirt'||isCityPaving(kind)){
    const texture=new THREE.CanvasTexture(isCityPaving(kind)?roads.get(map,cell.x,cell.z):bank.get(mask));texture.colorSpace=THREE.SRGBColorSpace;texture.wrapS=texture.wrapT=THREE.RepeatWrapping;texture.anisotropy=Math.min(4,renderer.capabilities.getMaxAnisotropy());
    material.map=texture;if(isCityPaving(kind)){material.dispose();material=new THREE.MeshStandardMaterial({map:texture,roughness:.98,metalness:0,normalMap:new THREE.CanvasTexture(roads.normal(map,cell.x,cell.z)),normalScale:new THREE.Vector2(1.3,1.3)});material.userData.roadCell=cell;material.userData.sidewalk=kind==='sidewalk';}
   }
   if(outdoor){material.emissive=new THREE.Color(sky.sky);material.emissiveIntensity=.28;material.emissiveMap=material.map;}
   groundMaterials.set(key,material);groundGroups.set(key,[]);
  }
  return key;
 };
 for(const p of floorCells){const key=groundMaterial(groundKind(map,p.x,p.z),grassNeighborMask(map,p.x,p.z),isOutdoor(map,p.x,p.z),p);groundGroups.get(key).push(p);}
 for(const [key,cells] of groundGroups)tiles(cells,groundMaterials.get(key).userData.sidewalk?.15:.12,groundMaterials.get(key).userData.sidewalk?.075:-.06,groundMaterials.get(key));
 for(const q of map.quarterWalls||[]){const outside=outsideSurface(map,q),material=groundMaterials.get(groundMaterial(outside.ground,grassNeighborMask(map,outside.cell.x,outside.cell.z),outside.environment==='outdoor',outside.cell));for(const poly of quarterOutsidePolygons(q)){const mid=poly.reduce((s,p)=>({x:s.x+p.x/3,z:s.z+p.z/3}),{x:0,z:0});if(!accessibility.at(mid))continue;const points=poly,g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(points.flatMap(p=>[p.x*CELL,0,p.z*CELL]),3));g.setAttribute('uv',new THREE.Float32BufferAttribute(points.flatMap(p=>{const rc=material.userData.roadCell;return rc?[p.x-rc.x+.5,1-(p.z-rc.z+.5)]:[p.x,p.z];}),2));g.computeVertexNormals();const mesh=new THREE.Mesh(g,material);mesh.receiveShadow=true;scene.add(mesh);}}
 $('mapDimensions').textContent=`${map.width} × ${map.height} · North up`;
 for(const d of map.doors){if(backing.has(d.id))continue;const {root,hinge}=explorationDoor(faceMaterials(d,d.axis==='x'),wood,state.openDoors.has(doorKey(d)),map.version===2?{width:explorationDoorWidth(d)*CELL,hinge:d.hinge}:{});root.position.set(d.x*CELL,0,d.z*CELL);root.rotation.y=d.axis==='x'?Math.PI/2:0;scene.add(root);doors.set(doorKey(d),hinge);}
 if(map.version===2)for(const edge of effectiveEdges(map)){
  if(edge.kind==='door'||backing.has(edge.id))continue;
  const g=edgeGeometry(edge),root=new THREE.Group(),material=faceMaterials(edge,g.axis==='x');
  root.position.set(g.center.x*CELL,0,g.center.z*CELL);root.rotation.y=g.axis==='x'?Math.PI/2:0;scene.add(root);
  if(edge.kind==='wall'){box(CELL,HEIGHT,SCENE_STYLE.wallDepthMetres,material,0,HEIGHT/2,0,root);continue;}
  const width=edge.width*CELL,sill=SCENE_STYLE.window.sill,height=SCENE_STYLE.window.height,side=(CELL-width)/2;
  for(const sign of [-1,1])box(side,HEIGHT,.18,material,sign*(width/2+side/2),HEIGHT/2,0,root);
  box(width,sill,.18,material,0,sill/2,0,root);box(width,HEIGHT-sill-height,.18,material,0,(HEIGHT+sill+height)/2,0,root);
  const glass=new THREE.MeshLambertMaterial({color:0x8eafb0,transparent:true,opacity:.28});box(width,height,.025,glass,0,sill+height/2,0,root).castShadow=false;
  for(const x of [-width/2,0,width/2])box(.055,height,.08,wood,x,sill+height/2,0,root);
 }
 for(const segment of quarterSegments(map)){
  const dx=(segment.b.x-segment.a.x)*CELL,dz=(segment.b.z-segment.a.z)*CELL,length=Math.hypot(dx,dz),g=new THREE.BoxGeometry(length+.008,HEIGHT,SCENE_STYLE.wallDepthMetres),uv=g.getAttribute('uv');
  for(let i=0;i<uv.count;i++)uv.setX(i,uv.getX(i)*length/CELL+segment.offset);
  const mesh=new THREE.Mesh(g,faceMaterials(segment.quarter));mesh.position.set((segment.a.x+segment.b.x)*CELL/2,HEIGHT/2,(segment.a.z+segment.b.z)*CELL/2);mesh.rotation.y=-Math.atan2(dz,dx);mesh.castShadow=mesh.receiveShadow=true;scene.add(mesh);
 }
 for(const exit of map.exits||[]){const ring=new THREE.Mesh(new THREE.RingGeometry(.45,.65,24),new THREE.MeshBasicMaterial({color:0xd6b265,side:THREE.DoubleSide}));ring.rotation.x=-Math.PI/2;ring.position.set(exit.x*CELL,.015,exit.z*CELL);scene.add(ring);}
 const iron=new THREE.MeshLambertMaterial({color:0x3c3025});
 for(const t of map.torches||[]){
  if(!accessibility.at(t))continue;
  const placement=torchPlacement(map,t),{x,z,plateX:wallX,plateZ:wallZ,dx,dz}=placement;
  if(placement.attached){
   if(placement.curved){const plate=box(torchLight.plateWidth,torchLight.plateHeight,torchLight.plateDepth,iron,wallX,1.9,wallZ);plate.rotation.y=Math.atan2(dx,dz);}
   else box(dx?torchLight.plateDepth:torchLight.plateWidth,torchLight.plateHeight,dz?torchLight.plateDepth:torchLight.plateWidth,iron,wallX,1.9,wallZ);
   box(Math.abs(wallX-x)+.08,.09,Math.abs(wallZ-z)+.08,iron,(wallX+x)/2,1.75,(wallZ+z)/2);
  }else box(.12,1.75,.12,iron,x,.875,z);
  box(.13,torchLight.stemHeight,.13,iron,x,torchLight.stemBottom+torchLight.stemHeight/2,z);
  const cup=new THREE.Mesh(new THREE.CylinderGeometry(torchLight.cupRadius,.09,.16,8),iron);cup.position.set(x,2.17,z);cup.castShadow=true;scene.add(cup);
  const flame=new THREE.Mesh(new THREE.ConeGeometry(.13,.42,6),new THREE.MeshBasicMaterial({color:0xffb940}));flame.position.set(x,placement.y,z);scene.add(flame);
  const core=new THREE.Mesh(new THREE.ConeGeometry(.065,.27,5),new THREE.MeshBasicMaterial({color:0xffec9b}));core.position.y=-.05;flame.add(core);
  const light=new THREE.PointLight(torchLight.color,torchLight.intensity,torchLight.range,torchLight.decay);light.position.copy(flame.position);light.castShadow=true;light.shadow.mapSize.set(torchLight.shadowPixels,torchLight.shadowPixels);light.shadow.bias=-.002;light.shadow.camera.near=torchLight.shadowNear;scene.add(light);flames.push({flame,light,placement});
 }
 $('areaName').textContent=map.name;$('mapTitle').textContent=map.name;$('landmark').textContent=map.name;for(const member of map.party||[]){const row=document.createElement('tr');for(const [index,value] of [member.name,member.ac,`${member.hp}/${member.maxHp}`].entries()){const td=document.createElement('td');td.textContent=String(value);if(index===0){const sub=document.createElement('small');sub.textContent=member.role;td.append(sub);}row.append(td);}$('party').append(row);}
 document.querySelectorAll('[data-action]').forEach(button=>{button.disabled=false;button.addEventListener('click',()=>{command(button.dataset.action);canvas.focus({preventScroll:true});});});
 $('restart').disabled=false;$('restart').addEventListener('click',()=>{encounterClient?.reset();state=createExplorationState(map);Object.assign(state,spawn);state.visited=new Set([cellKey(state.x,state.z)]);discovery=restoreDiscovery(map,null);if(encounterClient){map.party=encounterClient.roster();$('party').replaceChildren();for(const p of map.party){const row=document.createElement('tr');for(const v of [p.name,p.ac,`${p.hp}/${p.maxHp}`]){const td=document.createElement('td');td.textContent=v;row.append(td);}$('party').append(row);}}motion=null;if(sun)sun.shadow.needsUpdate=true;renderer.shadowMap.needsUpdate=true;camera.position.set(state.x*CELL,EYE,state.z*CELL);camera.rotation.y=-state.facing*Math.PI/2;doors.forEach((hinge,key)=>hinge.rotation.y=state.openDoors.has(key)?hinge.userData.openAngle:0);$('messages').replaceChildren();status();message('Back at the entrance. Doors restored to their initial states.');});
 $('pixelView').addEventListener('change',resize);window.addEventListener('resize',resize);resizeObserver=new ResizeObserver(resize);resizeObserver.observe(viewport);resize();status();$('loading').hidden=true;if(returnMessage)message(returnMessage);message(context?'Editor test: step onto a gold floor ring to travel to its connected map.':town?'Alderwick · Walk north with W. Press F at the south gate. Turn with Q / E. N switches day and night.':'You enter the old tollhouse. Move with W A S D; turn with Q / E.');
 const keys={w:'forward',ArrowUp:'forward',s:'back',ArrowDown:'back',a:'strafeLeft',d:'strafeRight',q:'left',ArrowLeft:'left',e:'right',ArrowRight:'right',f:'door'};
 document.addEventListener('keydown',event=>{if(event.ctrlKey||event.metaKey||event.altKey||/INPUT|SELECT|TEXTAREA/.test(event.target.tagName))return;if(event.key==='Escape'){globalThis.adventurePartyUiAudio?.prepareNavigation('back');location.assign(context?$('returnLink').href:'index.html');return;}const action=keys[event.key.length===1?event.key.toLowerCase():event.key];if(action){event.preventDefault();if(action!=='door'||!event.repeat)command(action);}});
 canvas.dataset.tufts=String(placeGrass(scene,map,CELL,p=>accessibility.at(p),grass));
 placePaving(scene,map,CELL,p=>accessibility.at(p));
 canvas.dataset.houses=String(placeHomes(scene,homes,CELL,HEIGHT,false,doors,state.openDoors));
 // Keep every caster available to the sun, including houses behind the viewer.
 const sun=scene.children.find(o=>o.isDirectionalLight);
 if(sun){
  const center=sun.target.position.set((map.width-1)*CELL/2,0,(map.height-1)*CELL/2);
  scene.add(sun.target);
  const span=diagonal/2+16;
  sun.position.set(.85,1,.55).normalize().multiplyScalar(span+25).add(center);
  sun.color.setHex(0xfff1df);sun.intensity=2.65;sun.castShadow=true;
  const shadow=sun.shadow;
  shadow.mapSize.set(4096,4096);
  Object.assign(shadow.camera,{left:-span,right:span,top:span,bottom:-span,near:.5,far:2*span+50});
  shadow.camera.updateProjectionMatrix();
  shadow.bias=-.00006;shadow.normalBias=.035;
  shadow.autoUpdate=false;shadow.needsUpdate=true;
  scene.children.find(o=>o.isHemisphereLight).color.setHex(0xd9e8ff);
 }
 const updateHomes=furnishHomes(scene,map,CELL,HEIGHT);
 const market=placeMarket(scene,map,CELL);
 const street=market&&sun?streetDetails(scene,map,market,CELL,sun,lantern,renderer,reduced):null;
 if(street)document.addEventListener('keydown',e=>{
  if(e.code==='KeyN'&&!e.repeat&&!e.ctrlKey&&!e.altKey&&!e.metaKey&&!/INPUT|SELECT|TEXTAREA/.test(e.target.tagName))street.toggle();
 });
 const updateGrass=wide?grassDistance(scene,camera):null;
 const updateStreet=map.timberHomes?.length>=16?streetBatches(scene,camera,lantern,!sun&&!flames.length):null;
 if(window.chrome?.webview){
  const patrol=document.createElement('button');
  patrol.id='patrol';patrol.textContent='Test combat · Elves vs Orcs';
  $('restart').before(patrol);
  chrome.webview.addEventListener('message',e=>{
   if(typeof e.data==='string'&&e.data.startsWith('battle-return:')){
    const saved=JSON.parse(e.data.slice(14)||'{}');
    for(const id of gates.keys())if(id in saved){
     if(saved[id])state.openDoors.add(id);else state.openDoors.delete(id);
    }
    syncGates(true);canvas.dataset.raisedGates=JSON.stringify([...gates.keys()].filter(k=>state.openDoors.has(k)));patrol.disabled=false;canvas.focus();status();
   }
  });
  patrol.onclick=async()=>{
   patrol.disabled=true;
   try{
    const {transfer}=await import('./exploration-transfer.mjs');
    doors.forEach((h,k)=>h.rotation.y=state.openDoors.has(k)?h.userData.openAngle:0);
    syncGates(true);
    ceilings.forEach(o=>o.visible=false);
    updateStreet?.(true);
    chrome.webview.postMessage('battle:'+transfer(map,state,scene,CELL));
   }catch(e){message(String(e));patrol.dataset.error=String(e);patrol.disabled=false;}
   finally{ceilings.forEach(o=>o.visible=true);}
  };
 }
 installPaintedAmbient(THREE,scene,map,CELL,[wallEnhanced]);
 const wallSwitch=stoneReliefSwitch(scene,wall,wallEnhanced),appearance=$('wallAppearance'),timing=$('viewTiming');
 const preference='adventure-party:exploration-wall-relief:v1:'+location.pathname;
 try{appearance.value=localStorage.getItem(preference)==='original'?'original':'enhanced';}catch{appearance.value='enhanced';}
 let timingStart=0,timingFrames=0,timingWarmupUntil=0;
 const applyAppearance=()=>{wallSwitch.setEnhanced(appearance.value==='enhanced');canvas.dataset.wallAppearance=wallSwitch.enhanced?'enhanced':'original';timingStart=0;timingFrames=0;timingWarmupUntil=performance.now()+1500;timing.textContent='Measuring view frame rate...';};
 applyAppearance();appearance.disabled=false;
 appearance.addEventListener('change',()=>{applyAppearance();try{localStorage.setItem(preference,appearance.value);}catch{}});
 const sample=probe?alderwickProbe(renderer,scene,camera,canvas,street):null;
 function render(now){frame=requestAnimationFrame(render);if(document.hidden||$('patrol')?.disabled)return;syncGates(false);const doorMoving=[...doors.entries()].some(([key,hinge])=>Math.abs(hinge.rotation.y-(state.openDoors.has(key)?hinge.userData.openAngle:0))>.001);if(doorMoving&&sun)sun.shadow.needsUpdate=true;if(motion?.old||doorMoving)renderer.shadowMap.needsUpdate=true;if(motion?.old){const t=Math.min(1,(now-motion.start)/motion.duration),s=t*t*(3-2*t);camera.position.x=THREE.MathUtils.lerp(motion.old.x,motion.x,s);camera.position.z=THREE.MathUtils.lerp(motion.old.z,motion.z,s);camera.rotation.y=THREE.MathUtils.lerp(motion.old.yaw,motion.yaw,s);if(t===1)motion=null;}doors.forEach((hinge,key)=>{const target=state.openDoors.has(key)?hinge.userData.openAngle:0;hinge.rotation.y=THREE.MathUtils.lerp(hinge.rotation.y,target,reduced?1:.2);});flames.forEach(({flame,light,placement})=>{const a=torchAnimation(now,placement.seed,reduced);flame.scale.set(a.width,a.height,a.width);flame.position.set(placement.x+a.swayX,placement.y,placement.z+a.swayZ);flame.rotation.z=a.swayX*2;light.intensity=torchLight.intensity*a.intensity;});street?.update(now,camera);updateHomes?.(camera);updateGrass?.();updateStreet?.();renderer.render(scene,camera);sample?.();
 if(now<timingWarmupUntil){timingStart=0;timingFrames=0;}
 else if(!timingStart||now-timingStart>3000){timingStart=now;timingFrames=0;}
 else if(++timingFrames&&now-timingStart>=1000){const interval=(now-timingStart)/timingFrames;timing.textContent=`${Math.round(1000/interval)} FPS - ${interval.toFixed(1)} ms/frame`;timingStart=now;timingFrames=0;}
 }frame=requestAnimationFrame(render);
}
start().catch(error=>{if(probe)chrome.webview.postMessage('alder:'+error.stack);$('loading').textContent=`Exploration could not start: ${error.message} Reload to retry. WebGL is required.`;console.error(error);});
addEventListener('pagehide',()=>{cancelAnimationFrame(frame);resizeObserver?.disconnect();scene?.background?.dispose?.();renderer?.dispose();});

// Packaged street-view benchmark. The host enables it only in the test profile.
function alderwickProbe(renderer,scene,camera,canvas,street){
 const post=s=>chrome.webview.postMessage('alder:'+s);
 const views=[[30.78,36.11,1.08],[30.18,35.923,-Math.PI/2],[33.27,32.23,-1.19],[32,61,0]];
 let i=0,start=0,last=0,samples=[],load=0;
 const results=[];
 return ()=>{
  const now=performance.now();
  if(!start){
   if(!i)load=Math.round(now);
   const [x,z,yaw]=views[i];
   camera.position.set(x*CELL,EYE,z*CELL);camera.rotation.order='YXZ';camera.rotation.set(i<3?.035:0,yaw,0);
   renderer.shadowMap.needsUpdate=true;
   start=now;last=0;samples=[];return;
  }
  if(i<3){const [x,z,yaw]=views[i];camera.position.set(x*CELL,EYE,z*CELL);camera.rotation.set(.035,yaw,0)}
  if(i===3){
   if(!motion&&state.z>37){
    const open=state.z===54&&!state.openDoors.has('gate:32,53');
    command(open?'door':'forward');
    if(!motion){start=Infinity;post('South gate walk blocked at '+state.z);return}
   }
   if(now-start>30000){start=Infinity;post('Walk timed out');return}
  }
  if(now-start<900)return;
  if(!last){last=now;return}
  samples.push(now-last);last=now;
  if(i===3?(motion||state.z>37):now-start<3000)return;
  const fps=1000*samples.length/samples.reduce((a,b)=>a+b,0);
  samples.sort((a,b)=>a-b);
  results.push({view:i,fps:+fps.toFixed(1),p95:Math.round(samples[Math.floor(.95*samples.length)]),calls:renderer.info.render.calls,triangles:renderer.info.render.triangles});
  post(i+':'+canvas.toDataURL('image/jpeg',.94).split(',')[1]);
  if(++i===views.length){
   start=Infinity;post(JSON.stringify({width:canvas.width,height:canvas.height,far:camera.far,houses:canvas.dataset.houses,walk:canvas.dataset.position,load,results}));
  }else start=0;
 };
}

// Large city batches span several streets. Keep the complete instance arrays
// for encounter transfer and submit only clusters in view or in lantern range.
function streetBatches(scene,camera,lamp,lanternOnly){
 const batches=[],matrix=new THREE.Matrix4(),temp=new THREE.Box3();
 scene.updateMatrixWorld(true);
 scene.traverse(o=>{
  if(!o.isInstancedMesh||o.userData.turf||o.userData.gate||o.count<80)return;
  o.computeBoundingSphere();
  if(o.boundingSphere.radius<20)return;
  const g=o.geometry;
  if(!g.boundingBox)g.computeBoundingBox();
  const groups=new Map();
  for(let j=0;j<o.count;j++){
   o.getMatrixAt(j,matrix);matrix.premultiply(o.matrixWorld);
   const key=Math.floor(matrix.elements[12]/12)+','+Math.floor(matrix.elements[14]/12);
   if(!groups.has(key))groups.set(key,{box:new THREE.Box3(),indices:[]});
   const group=groups.get(key);
   group.box.union(temp.copy(g.boundingBox).applyMatrix4(matrix));group.indices.push(j);
  }
  // Only the party lantern casts a shadow on this map. Put nearby
  // instances first so its six depth passes can skip the rest.
  if(lanternOnly&&o.castShadow){
   let saved;
   o.onBeforeShadow=()=>{saved=o.count;o.count=o.userData.nearCount??saved};
   o.onAfterShadow=()=>{o.count=saved};
  }
  batches.push({o,groups,matrices:o.instanceMatrix.array.slice(),colors:o.instanceColor?.array.slice(),count:o.count});
 });
 const frustum=new THREE.Frustum(),light=new THREE.Sphere(new THREE.Vector3(),lamp.distance+.1);
 const prior=new THREE.Matrix4();
 return function update(full=false){
  camera.updateMatrixWorld(true);
  matrix.multiplyMatrices(camera.projectionMatrix,camera.matrixWorldInverse);
  if(!full&&matrix.equals(prior))return;
  if(full)prior.identity();else prior.copy(matrix);
  frustum.setFromProjectionMatrix(matrix);
  lamp.getWorldPosition(light.center);
  for(const {o,groups,matrices,colors,count} of batches){
   let dirty=false;
   for(const group of groups.values()){
    const near=o.castShadow&&(!lanternOnly||light.intersectsBox(group.box));
    if(near!==group.near){group.near=near;dirty=true}
    const show=full||frustum.intersectsBox(group.box)||near;
    if(show!==group.show){dirty=true;group.show=show}
   }
   if(!dirty&&!full)continue;
   const ma=o.instanceMatrix.array,ca=o.instanceColor?.array;
   if(full){
    ma.set(matrices);if(colors)ca.set(colors);o.count=count;o.userData.nearCount=count;
   }else{
    let n=0;
    for(const pass of [true,false]){
     for(const {show,indices,near} of groups.values())if(show&&near===pass)for(const i of indices){
      for(let k=0;k<16;k++)ma[n*16+k]=matrices[i*16+k];
      if(colors)for(let k=0;k<3;k++)ca[n*3+k]=colors[i*3+k];
      n++;
     }
     if(pass)o.userData.nearCount=n;
    }
    o.count=n;
   }
   o.instanceMatrix.needsUpdate=true;if(colors)o.instanceColor.needsUpdate=true;
  }
 };
}
