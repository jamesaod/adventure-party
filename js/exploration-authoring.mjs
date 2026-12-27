import {paintQuarter,paintCeiling} from './quarter-walls.mjs?v=R238C274';
import {paintGround} from './exploration-ground.mjs?v=R238C274';
import {paintEnvironment,paintAmbientLight} from './exploration-environment.mjs?v=R238C262';
import {upgradeEdgeMap,paintEdge,syncEdgeDoors,edgeCells,edgeKey,edgeBetween} from './exploration-edges.mjs?v=R238C274';
export {upgradeEdgeMap,paintEdge};
import {validateMap,cellKey} from './exploration-core.mjs?v=R238C274';

import {validateEncounters,encounterCells} from './exploration-encounters.mjs?v=R238C274';
export const DRAFT_KEY='adventure-party:exploration-draft:v1';
export const TEST_KEY='adventure-party:exploration-test:v1';
export const copy=value=>structuredClone(value);
export const newId=prefix=>`${prefix}-${crypto.randomUUID()}`;
const onFloor=(map,p)=>Number.isInteger(p?.x)&&Number.isInteger(p?.z)&&map.grid[p.z]?.[p.x]==='.';
const validId=value=>typeof value==='string'&&/^[a-zA-Z0-9_-]{1,100}$/.test(value);

export function seedPack(map){
  const first=copy(map);first.entrances=[{id:'entry',name:'Main entrance',...first.start}];first.exits=[];
  return {format:'adventure-party-exploration',version:1,id:'tollhouse-adventure',name:'My adventure',maps:[first]};
}
export function blankMap(id,name){
  return {version:1,id,name,width:16,height:16,cellFeet:10,grid:Array.from({length:16},(_,z)=>z===0||z===15?'################':'#..............#'),start:{x:2,z:13,facing:0},doors:[],torches:[],landmarks:[],party:[],entrances:[{id:'entry',name:'Main entrance',x:2,z:13,facing:0}],exits:[]};
}

export function blankEdgeMap(id,name){const map=upgradeEdgeMap(blankMap(id,name));map.grid=Array.from({length:map.height},()=>'.'.repeat(map.width));return map;}

export function terrainTransitionSample(id='terrain-path-sample'){
 const map=blankEdgeMap(id,'Grass and dirt paths');map.edges=[];map.doors=[];
 map.environment=Array.from({length:16},()=> 'o'.repeat(16));
 map.ground=Array.from({length:16},()=> 'g'.repeat(16));
 for(let z=1;z<=8;z++)paintGround(map,6,z,'dirt');
 for(let x=6;x<=11;x++)paintGround(map,x,8,'dirt');
 for(let z=8;z<16;z++)paintGround(map,11,z,'dirt');
 for(let x=2;x<=6;x++)paintGround(map,x,4,'dirt');
 for(let x=11;x<=14;x++)paintGround(map,x,11,'dirt');
 map.start={x:11,z:13,facing:0};map.entrances=[{id:'entry',name:'Path entrance',...map.start}];
 map.encounters=[{id:'path-patrol',name:'Path patrol',mobId:'orc-warrior',count:2,spawnX:8,spawnZ:8,cells:[{x:11,z:10}],trigger:'enter',repeatable:false}];
 return map;
}

// Invalid drafts may be edited, but only complete, linked packs can be tested/exported.
export function packIssues(pack){
  const issues=[];
  if(pack?.format!=='adventure-party-exploration'||pack.version!==1||!Array.isArray(pack.maps)||!pack.maps.length||pack.maps.length>100)return ['Expected an Adventure Pack with 1–100 maps.'];
  const ids=new Set();
  for(const map of pack.maps){
    const label=typeof map?.name==='string'?map.name:'Unnamed map';
    if(!map||typeof map!=='object'){issues.push('Invalid map record.');continue;}
    if(!validId(map.id)||ids.has(map.id))issues.push(`${label}: map ID is missing, invalid or duplicated.`);ids.add(map.id);
    if(typeof map.name!=='string'||!map.name.trim()||map.name.length>100)issues.push(`${label}: give the map a name (100 characters maximum).`);
    if(map.cellFeet!==10)issues.push(`${label}: map squares must represent ten feet.`);
    if(!Array.isArray(map.party)||map.party.some(p=>!p||typeof p.name!=='string'||typeof p.role!=='string'||![p.ac,p.hp,p.maxHp].every(Number.isFinite)))issues.push(`${label}: invalid example party roster.`);
    try{validateMap(map);}catch(e){issues.push(`${label}: ${e.message}`);continue;}
    if(!Array.isArray(map.entrances)||!Array.isArray(map.exits)||!Array.isArray(map.torches)){issues.push(`${label}: entrances, exits and torches must be lists.`);continue;}
    issues.push(...validateEncounters(map).map(issue=>`${label}: ${issue}`));
    const entranceIds=new Set(),exitIds=new Set(),exitCells=new Set();
    for(const e of map.entrances){
      if(!validId(e?.id)||entranceIds.has(e.id)||typeof e.name!=='string'||!e.name.trim()||!onFloor(map,e)||!Number.isInteger(e.facing)||e.facing<0||e.facing>3)issues.push(`${label}: invalid or duplicated entrance.`);
      entranceIds.add(e?.id);
    }
    for(const e of map.exits){
      if(!validId(e?.id)||exitIds.has(e.id)||!onFloor(map,e)||exitCells.has(cellKey(e.x,e.z)))issues.push(`${label}: invalid or overlapping exit.`);
      exitIds.add(e?.id);exitCells.add(cellKey(e?.x,e?.z));
      const target=pack.maps.find(m=>m?.id===e?.targetMapId);
      if(!target?.entrances?.some(a=>a.id===e.targetEntranceId))issues.push(`${label}: exit destination is missing.`);
    }
    for(const t of map.torches)if(!onFloor(map,t))issues.push(`${label}: torch must be on a floor square.`);
    // Flood fill considers doors open, checking that authored connections can be reached.
    const seen=new Set([cellKey(map.start.x,map.start.z)]),queue=[map.start];
    for(let i=0;i<queue.length;i++)for(const [dx,dz] of [[0,-1],[1,0],[0,1],[-1,0]]){
      const x=queue[i].x+dx,z=queue[i].z+dz,key=cellKey(x,z);
      if('.D'.includes(map.grid[z]?.[x]??'#')&&!seen.has(key)&&!(map.version===2&&map.edges.some(e=>e.kind!=='door'&&edgeKey(e)===edgeKey(edgeBetween(queue[i],{x,z})))) ){seen.add(key);queue.push({x,z});}
    }
    for(const e of [...map.entrances,...map.exits])if(!seen.has(cellKey(e.x,e.z)))issues.push(`${label}: entrance/exit at ${e.x+1}, ${e.z+1} cannot be reached from the start.`);
  }
  return [...new Set(issues)];
}
export function parsePack(text){
  if(text.length>2_000_000)throw Error('Adventure Pack is too large (2 MB maximum).');
  const pack=JSON.parse(text),issues=packIssues(pack);if(issues.length)throw Error(issues.join('\n'));return pack;
}
function dropFort(m,x,z){
 if(!m.forts)return;
 for(const [dx,dz,kind] of [[1,0,'gateEW'],[0,1,'gateNS']])for(const sign of [-1,1]){
  const id=(x+dx*sign)+','+(z+dz*sign);
  if(m.forts[id]===kind)delete m.forts[id];
 }
 delete m.forts[x+','+z];
}
export function fortify(map,a,b,kind){
 if(kind==='gate'){
  const {x,z}=a,id=x+','+z;
  const wall=(u,v)=>map.forts?.[u+','+v]==='rampart';
  if(x!==b.x||z!==b.z||!wall(x,z))throw Error('Click the middle of three straight stone wall squares.');
  for(const [dx,dz,axis] of [[1,0,'gateEW'],[0,1,'gateNS']]){
   if(![-1,1].every(sign=>wall(x+sign*dx,z+sign*dz)&&map.grid[z+sign*dx]?.[x+sign*dz]==='.'&&!map.forts[(x+sign*dz)+','+(z+sign*dx)]&&!map.forts[(x+2*sign*dx)+','+(z+2*sign*dz)]?.startsWith('gate')))continue;
   if(map.edges.some(e=>edgeCells(e).some(p=>p.x===x&&p.z===z))||map.quarterWalls?.some(q=>q.x===x&&q.z===z))throw Error('Remove existing wall edges before placing a gate.');
   const m=structuredClone(map);
   paintCell(m,x,z,'floor');m.forts[id]=axis;
   return m;
  }
  throw Error('A gate needs a straight wall on both sides and two clear approaches.');
 }
 if(map.version!==2||!['tower','rampart'].includes(kind))throw Error('Choose a stone fortification on an edge map.');
 if(kind==='tower'&&(a.x!==b.x||a.z!==b.z))throw Error('Click one square to place a tower.');
 if(a.x!==b.x&&a.z!==b.z)throw Error('Draw walls horizontally or vertically.');
 const m=structuredClone(map);
 m.forts??={};
 for(let x=Math.min(a.x,b.x);x<=Math.max(a.x,b.x);x++)for(let z=Math.min(a.z,b.z);z<=Math.max(a.z,b.z);z++){
  const id=x+','+z,here=p=>p.x===x&&p.z===z;
  if(m.forts[id]){
   if(m.forts[id].startsWith('gate'))throw Error('Erase the gate before replacing it.');
   if(kind==='tower'){dropFort(m,x,z);m.forts[id]=kind;}
   continue;
  }
  // A plain perimeter wall duplicates the automatic map boundary.
  // Only remove that edge when this square becomes solid, on the cloned map.
  m.edges=m.edges.filter(e=>{
   const boundary=e.axis==='h'?e.z===0||e.z===m.height:e.x===0||e.x===m.width;
   return !(boundary&&e.kind==='wall'&&e.material==='stone'&&
    Object.values(e.faceMaterials||{}).every(mat=>mat==='stone')&&edgeCells(e).some(here));
  });
  if(m.grid[z]?.[x]!=='.'||m.environment?.[z]?.[x]!=='o'||m.edges.some(e=>edgeCells(e).some(here))||
    m.quarterWalls?.some(here)||m.torches?.some(here)||m.landmarks?.some(here)||
    m.encounters?.some(e=>e.spawnX===x&&e.spawnZ===z||encounterCells(e).some(here))||
    m.timberHomes?.some(h=>x>=h.x&&x<h.x+h.width&&z>=h.z&&z<h.z+h.depth))
   throw Error('Choose clear outdoor squares for fortifications.');
  paintCell(m,x,z,'void');
  m.forts[id]=kind;
 }
 return m;
}
export function paintCell(map,x,z,tool,ambientPercent=0,settings={}){
 if(map.version===2&&['wall','door-x','door-z'].includes(tool))throw Error('Choose an edge to place a wall or opening.');
 if(map.version===2&&tool==='void')tool='wall';

  if(map.version===2?(x<0||x>=map.width||z<0||z>=map.height):(x<1||x>map.width-2||z<1||z>map.height-2))throw Error('Keep the outer wall intact. Place exits on an interior floor square.');
  if(tool.startsWith('curve-')){paintQuarter(map,x,z,tool.slice(6),settings.material||'stone',settings);return;}
  if(tool.startsWith('ceiling-')){paintCeiling(map,x,z,tool.slice(8));return;}
  if(tool.startsWith('ground-')){paintGround(map,x,z,tool.slice(7));return;}
  if(tool==='ambient'||tool==='ambient-default'){paintAmbientLight(map,x,z,tool==='ambient-default'?null:ambientPercent);return;}
  if(tool==='indoor'||tool==='outdoor'){paintEnvironment(map,x,z,tool==='outdoor');return;}
  if(tool==='start'){if(map.grid[z][x]!=='.')throw Error('The start must be on floor.');map.start={x,z,facing:map.start.facing};return;}
  if(tool==='torch'){if(map.grid[z][x]!=='.')throw Error('Place torches on floor.');const i=map.torches.findIndex(p=>p.x===x&&p.z===z);if(i<0)map.torches.push({x,z});else map.torches.splice(i,1);return;}
  dropFort(map,x,z);
  const cell=tool==='wall'?'#':tool.startsWith('door-')?'D':'.';
  if(cell==='#'&&(map.encounters||[]).some(e=>Array.isArray(e.cells)&&encounterCells(e).some(p=>p.x===x&&p.z===z)))throw Error('Remove this square from its encounter area before painting a wall.');
  if(cell!=='.'&&[map.start,...map.entrances,...map.exits].some(p=>p.x===x&&p.z===z))throw Error('Move or remove the start, entrance or exit before blocking this square.');
  if(map.version===2)map.grid=[...map.grid];
  map.grid[z]=map.grid[z].slice(0,x)+cell+map.grid[z].slice(x+1);
  if(cell==='#')map.quarterWalls=(map.quarterWalls||[]).filter(q=>q.x!==x||q.z!==z);
  map.doors=map.doors.filter(d=>d.x!==x||d.z!==z);if(cell==='D')map.doors.push({x,z,axis:tool==='door-x'?'x':'z'});
  if(cell!=='.')map.torches=map.torches.filter(t=>t.x!==x||t.z!==z);
  if(map.version===2){map.edges=map.edges.filter(e=>edgeCells(e).every(p=>map.grid[p.z]?.[p.x]==='.')||e.kind==='wall'&&edgeCells(e).some(p=>map.grid[p.z]?.[p.x]==='.'));syncEdgeDoors(map);}
}
export function linkMaps(pack,sourceId,point,targetId,entranceId,returnLink=false){
  const source=pack.maps.find(m=>m.id===sourceId),target=pack.maps.find(m=>m.id===targetId),arrival=target?.entrances.find(e=>e.id===entranceId);
  if(!source||!target||!arrival||!onFloor(source,point))throw Error('Choose a floor square and a valid destination entrance.');
  if(returnLink&&target.exits.some(e=>e.x===arrival.x&&e.z===arrival.z))throw Error('The destination entrance already has an exit. Leave return connection unchecked or remove that exit first.');
  const exit={id:newId('exit'),x:point.x,z:point.z,targetMapId:targetId,targetEntranceId:entranceId};
  if(returnLink){
    let back=source.entrances.find(e=>e.x===point.x&&e.z===point.z);
    if(!back){back={id:newId('entrance'),name:'Return entrance',...point};source.entrances.push(back);}
    target.exits.push({id:newId('exit'),x:arrival.x,z:arrival.z,targetMapId:sourceId,targetEntranceId:back.id});
  }
  source.exits=source.exits.filter(e=>e.x!==point.x||e.z!==point.z);source.exits.push(exit);
  return exit;
}
export function destination(pack,mapId,x,z){
  const exit=pack.maps.find(m=>m.id===mapId)?.exits.find(e=>e.x===x&&e.z===z);
  if(!exit)return null;
  const map=pack.maps.find(m=>m.id===exit.targetMapId),entrance=map?.entrances.find(e=>e.id===exit.targetEntranceId);
  if(!map||!entrance)throw Error('Exit destination no longer exists. Return to the editor to repair it.');
  return {map,entrance};
}

export function resizeMap(map,width,height,meadow=false){
  if(Object.keys(map.forts||{}).some(id=>{const [x,z]=id.split(',').map(Number);return x>=width||z>=height;}))throw Error('Remove fortifications outside the new boundary first.');
  if(![width,height].every(n=>Number.isInteger(n)&&n>=8&&n<=128))throw Error('Width and height must be whole numbers from 8 to 128.');
  const inside=p=>map.version===2?p.x>=0&&p.z>=0&&p.x<width&&p.z<height:p.x>0&&p.z>0&&p.x<width-1&&p.z<height-1;
  if(![map.start,...map.entrances,...map.exits,...map.doors,...map.torches,...(map.landmarks||[])].every(inside))throw Error('Move or remove starts, entrances, exits, doors, torches and landmarks outside the new boundary before shrinking.');
  if((map.encounters||[]).some(e=>!inside({x:e.spawnX,z:e.spawnZ})||encounterCells(e).some(p=>!inside(p))))throw Error('Move or remove encounters outside the new boundary before shrinking.');
  if(map.version===2&&(map.edges||[]).some(e=>e.x>=(e.axis==='h'?width:width+1)||e.z>=(e.axis==='h'?height+1:height)))throw Error('Move or remove wall edges outside the new boundary before shrinking.');
  if((map.quarterWalls||[]).some(q=>q.x>=width||q.z>=height))throw Error('Remove quarter-round walls beyond the new boundary first.');
  const grid=Array.from({length:height},(_,z)=>Array.from({length:width},(_,x)=>map.version===2?(map.grid[z]?.[x]||'.'):(x===0||z===0||x===width-1||z===height-1?'#':map.grid[z]?.[x]||'.')).join(''));
  const outside=(x,z)=>meadow&&(x>=map.width||z>=map.height);
  const environment=map.environment||meadow?Array.from({length:height},(_,z)=>Array.from({length:width},(_,x)=>outside(x,z)?'o':map.environment?.[z]?.[x]||'i').join('')):undefined;
  const ground=map.ground||meadow?Array.from({length:height},(_,z)=>Array.from({length:width},(_,x)=>outside(x,z)?'g':map.ground?.[z]?.[x]||'a').join('')):undefined;
  const ambientLight=map.ambientLight?Array.from({length:height},(_,z)=>Array.from({length:width},(_,x)=>map.ambientLight[z]?.[x]??null)):undefined;
  const ceiling=map.ceiling?Array.from({length:height},(_,z)=>Array.from({length:width},(_,x)=>map.ceiling[z]?.[x]||'a').join('')):undefined;
  validateMap({...map,width,height,grid,environment,ground,ambientLight,ceiling});Object.assign(map,{width,height,grid,...(environment?{environment}:{}),...(ground?{ground}:{}),...(ambientLight?{ambientLight}:{}),...(ceiling?{ceiling}:{})});return map;
}

// Selection itself is transient; these helpers mutate only explicit author actions.
export function rectangleSelection(a,b,base=[],mode='replace'){
  const keys=new Set(mode==='replace'?[]:base);
  for(let z=Math.min(a.z,b.z);z<=Math.max(a.z,b.z);z++)for(let x=Math.min(a.x,b.x);x<=Math.max(a.x,b.x);x++){
    const key=`${x},${z}`;if(mode==='subtract')keys.delete(key);else keys.add(key);
  }
  return [...keys];
}
export function setEncounterArea(map,record,cells){
  const unique=new Map();for(const p of cells)if(p.x>=(map.version===2?0:1)&&p.z>=(map.version===2?0:1)&&p.x<map.width-(map.version===2?0:1)&&p.z<map.height-(map.version===2?0:1)&&'.D'.includes(map.grid[p.z]?.[p.x]??'#'))unique.set(`${p.x},${p.z}`,{x:p.x,z:p.z});
  const area=[...unique.values()].sort((a,b)=>a.z-b.z||a.x-b.x);if(!area.length)throw Error('Select floor or door squares for this encounter area.');
  const next={...record,cells:area};delete next.x;delete next.z;delete next.width;delete next.height;
  const events=(map.encounters||[]).filter(e=>e.id!==record.id);events.push(next);
  const issues=validateEncounters({...map,encounters:events});if(issues.length)throw Error(issues.join('\n'));
  map.encounters=events;return next;
}
export function removeEncounterSquares(map,keys){
  const selected=new Set(keys),remaining=[];
  for(const event of map.encounters||[]){
    const old=encounterCells(event),cells=old.filter(p=>!selected.has(`${p.x},${p.z}`));
    if(cells.length===old.length){remaining.push(event);continue;}
    if(cells.length){const next={...event,cells:cells.filter(p=>'.D'.includes(map.grid[p.z]?.[p.x]??'#'))};delete next.x;delete next.z;delete next.width;delete next.height;if(next.cells.length)remaining.push(next);}
  }
  map.encounters=remaining;
}
export function deleteSelectedEncounters(map,keys){
  const selected=new Set(keys);map.encounters=(map.encounters||[]).filter(e=>!encounterCells(e).some(p=>selected.has(`${p.x},${p.z}`)));
}

export function quarterTowerSample(id='quarter-tower'){
 const m=blankEdgeMap(id,'Wooden round tower');m.grid=Array.from({length:16},()=> '#'.repeat(16));m.edges=[];
 for(const [x,z,corner] of [[7,7,'nw'],[8,7,'ne'],[8,8,'se'],[7,8,'sw']]){m.grid[z]=m.grid[z].slice(0,x)+'.'+m.grid[z].slice(x+1);paintQuarter(m,x,z,corner,'wood');paintCeiling(m,x,z,'wood');paintAmbientLight(m,x,z,100);}
 m.start={x:7,z:8,facing:0};m.entrances=[{id:'entry',name:'Tower floor',...m.start}];m.encounters=[{id:'tower-patrol',name:'Tower patrol',mobId:'orc-warrior',count:1,spawnX:8,spawnZ:7,cells:[{x:7,z:7}],trigger:'enter',repeatable:false}];return m;
}
// Clear the selected footprint across layers. The editor checkpoints the whole pack.
export function eraseBlocks(pack,m,a,b){
 const keys=new Set(rectangleSelection(a,b));
 const hit=p=>keys.has(p.x+','+p.z);
 const cells=[...keys].map(key=>{const [x,z]=key.split(',').map(Number);return {x,z}});
 if(cells.some(({x,z})=>x<0||z<0||x>=m.width||z>=m.height))throw Error('Outside map.');
 const homes=(m.timberHomes||[]).filter(h=>!cells.some(({x,z})=>x>=h.x&&x<h.x+h.width&&z>=h.z&&z<h.z+h.depth));
 m.timberHomes=homes;
 if(m.forts)for(const {x,z} of cells)dropFort(m,x,z);
 const kept=p=>homes.some(h=>p.x>=h.x&&p.x<h.x+h.width&&p.z>=h.z&&p.z<h.z+h.depth);
 if(m.version===2){
  m.edges=m.edges.filter(e=>{
   const pair=edgeCells(e);
   return !pair.some(hit)||pair.some(kept);
  });
  syncEdgeDoors(m);
 }else m.doors=m.doors.filter(d=>!hit(d));
 for(const name of ['quarterWalls','torches','landmarks','exits'])if(m[name])m[name]=m[name].filter(p=>!hit(p));
 const removed=new Set(m.entrances.filter(hit).map(e=>e.id));
 m.entrances=m.entrances.filter(e=>!hit(e));
 for(const other of pack.maps)other.exits=other.exits.filter(e=>e.targetMapId!==m.id||!removed.has(e.targetEntranceId));
 removeEncounterSquares(m,keys);
 m.encounters=m.encounters.filter(e=>!hit({x:e.spawnX,z:e.spawnZ}));
 const moved=hit(m.start);
 if(moved){
  let nearest=null,distance=Infinity;
  for(let z=0;z<m.height;z++)for(let x=0;x<m.width;x++){
   const d=Math.abs(x-m.start.x)+Math.abs(z-m.start.z);
   if(d<distance&&!hit({x,z})&&m.grid[z][x]==='.'&&!m.quarterWalls?.some(q=>q.x===x&&q.z===z)){
    nearest={x,z};distance=d;
   }
  }
  if(nearest)Object.assign(m.start,nearest);
 }
 // Reset row slices in bulk. Per-square ambient painting copies the entire grid.
 const left=Math.min(a.x,b.x),right=Math.max(a.x,b.x);
 const fill={grid:'.',ground:'g',environment:'o',ceiling:'a'};
 for(const [key,value] of Object.entries(fill)){
  m[key]??=Array(m.height).fill((key==='environment'?'i':'a').repeat(m.width));
  for(let z=Math.min(a.z,b.z);z<=Math.max(a.z,b.z);z++){
   const row=m[key][z];
   m[key][z]=row.slice(0,left)+value.repeat(right-left+1)+row.slice(right+1);
   if(key==='grid'&&m.ambientLight)m.ambientLight[z].fill(null,left,right+1);
  }
 }
 return keys.size;
}
