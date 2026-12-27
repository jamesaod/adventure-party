import {openings} from './house-ground.mjs';
import {edgeAtSide,edgeCells,edgeKey,syncEdgeDoors,validateEdges} from './exploration-edges.mjs?v=R238C278';
import {blankEdgeMap,paintCell} from './exploration-authoring.mjs?v=R238C278';

// Emit ordinary map records. No hidden prefab or continuing ownership of the footprint.
export function meadow(id,name){
 const m=blankEdgeMap(id,name);
 m.start={x:8,z:14,facing:0};
 Object.assign(m.entrances[0],m.start);
 m.environment=Array(m.height).fill('o'.repeat(m.width));
 m.ground=Array(m.height).fill('g'.repeat(m.width));
 return m;
}

export function timberHome(source,a,b,front='s',ridge='auto',palette='terracotta',stories=3,walls='timber',roofType='',roofColor=''){
 if(![1,2,3].includes(stories))throw Error('Choose 1, 2 or 3 stories.');
 if(!['auto','ns','ew'].includes(ridge))throw Error('Unknown roof direction');
 const x0=Math.min(a.x,b.x),z0=Math.min(a.z,b.z);
 const width=Math.abs(a.x-b.x)+1,depth=Math.abs(a.z-b.z)+1;
 if(Math.min(width,depth)<2)throw Error('Drag a house at least 2 × 2 squares.');
 const inside=p=>p.x>=x0&&p.x<x0+width&&p.z>=z0&&p.z<z0+depth;
 const prior=source.timberHomes||[];
 const contains=(h,p)=>p.x>=h.x&&p.x<h.x+h.width&&p.z>=h.z&&p.z<h.z+h.depth;
 const neighbor=e=>prior.find(h=>edgeCells(e).some(p=>contains(h,p)));
 const touched=source.edges.filter(e=>edgeCells(e).some(inside));
 if(prior.some(h=>x0<h.x+h.width&&x0+width>h.x&&z0<h.z+h.depth&&z0+depth>h.z)||
    touched.some(e=>!neighbor(e)||e.material!=='timber-frame'||e.faceMaterials&&Object.keys(e.faceMaterials).length)||source.quarterWalls?.some(inside))
  throw Error('House overlaps existing walls. Choose a clear footprint.');
 const m=structuredClone(source);
 const open=p=>m.grid[p.z]?.[p.x]==='.'&&!m.quarterWalls?.some(q=>q.x===p.x&&q.z===p.z);
 const ambient=m.ambientLight??=Array.from({length:m.height},()=>Array(m.width).fill(null));
 for(let z=z0;z<z0+depth;z++)for(let x=x0;x<x0+width;x++){
  if(!open({x,z}))throw Error('Draw on open ground. Solid squares are protected.');
  for(const tool of ['indoor','ground-wood','ceiling-wood'])paintCell(m,x,z,tool);
  ambient[z][x]=45;
 }
 // Local coordinates run along the facade and from the entrance to the rear.
 const horizontal=['n','s'].includes(front),w=horizontal?width:depth,d=horizontal?depth:width;
 const back={n:'s',s:'n',e:'w',w:'e'}[front];
 const cell=(u,v)=>horizontal?{x:x0+u,z:z0+(front==='s'?d-1-v:v)}:{x:x0+(front==='e'?d-1-v:v),z:z0+u};
 const edge=(u,v,side)=>{const p=cell(u,v);return edgeAtSide(p.x,p.z,side)};
 function add(e,kind){
  m.edges.push({...e,id:edgeKey(e),material:'timber-frame',kind,...(kind==='wall'?{}:{width:kind==='door'?.43:.4,hinge:'start',initialOpen:false})});
 }
 const sides=[
  Array.from({length:w},(_,u)=>edge(u,0,front)),
  Array.from({length:w},(_,u)=>edge(u,d-1,back)),
  Array.from({length:d},(_,v)=>edge(0,v,horizontal?'w':'n')),
  Array.from({length:d},(_,v)=>edge(w-1,v,horizontal?'e':'s'))
 ];
 // Shared edges are canonical map records. Close them once and relocate
 // covered entrances on the cloned map before committing the edit.
 const shared=new Set(touched.map(edgeKey));
 const exposed=e=>edgeCells(e).every(open)&&!neighbor(e);
 const displaced=new Set(touched.filter(e=>e.kind==='door').map(neighbor));
 m.edges=m.edges.filter(e=>!shared.has(edgeKey(e)));
 for(const h of displaced){
  const candidates=m.edges.filter(e=>e.material==='timber-frame'&&edgeCells(e).some(p=>contains(h,p))&&
   edgeCells(e).some(p=>!inside(p)&&!prior.some(other=>contains(other,p)))&&edgeCells(e).every(open));
  if(candidates.some(e=>e.kind==='door'))continue;
  const side=e=>e.axis==='h'?(e.z===h.z?'n':'s'):(e.x===h.x?'w':'e');
  const rank=e=>(side(e)===h.front?0:2)+(e.kind==='window'?1:0);
  const replacement=candidates.filter(e=>!e.faceMaterials).sort((a,b)=>rank(a)-rank(b))[0];
  if(!replacement)throw Error('This would block the neighboring house’s only entrance.');
  Object.assign(replacement,{kind:'door',width:.43,hinge:'start',initialOpen:false});
 }
 for(const e of sides.flat())e.clear=exposed(e);
 if(!sides[0].some(e=>e.clear)&&shared.size){
  const alt=sides.findIndex(s=>s.some(e=>e.clear));
  if(alt>0)[sides[0],sides[alt]]=[sides[alt],sides[0]];
 }
 const {door,windows}=openings(sides);
 for(const e of sides.flat()){
  delete e.clear;
  add(e,e===door?'door':(walls==='cathedral'?exposed(e):windows.has(e))?'window':'wall');
 }
 const homes=Array.isArray(m.timberHomes)?m.timberHomes:[];
 m.timberHomes=homes.filter(h=>h&&(h.x!==x0||h.z!==z0));
 m.timberHomes.push({x:x0,z:z0,width,depth,front,ridge,palette,stories,...(roofColor&&roofColor!=="auto"?{roofColor}:{}),...(roofType?{roofType}:{}),...(['stone','brick','oak','cathedral'].includes(walls)?{walls}:{})});
 syncEdgeDoors(m);validateEdges(m);return m;
}
