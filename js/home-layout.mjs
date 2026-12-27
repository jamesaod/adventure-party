import {edgeAtSide,edgeKey,houseInsets} from './exploration-edges.mjs';
const cache=new WeakMap();
const key=(x,z)=>x+','+z;
export function homeLayout(map){
 if(cache.has(map))return cache.get(map);
 const rooms=[],blocked=new Set(),plan={rooms,blocked};
 if(map.id!=='alderwick')return plan;
 const homes=map.timberHomes||[],{offsets}=houseInsets(homes);
 const edges=new Map(map.edges.map(e=>[edgeKey(e),e.kind]));
 for(const h of homes){
  if(h.walls==='cathedral'||!offsets.has(h))continue;
  const fit=offsets.get(h),cells=[],doors=[];
  const seed=h.x*173+h.z*79;
  const area=h.width*h.depth;
  const type=area<8?'Cottage':area>=20?['Inn','Barracks','Great hall'][seed%3]:
   Math.abs(h.x-32)+Math.abs(h.z-32)<16?'Merchant':seed%3?'Merchant':'Tavern';
  for(let x=h.x;x<h.x+h.width;x++)for(let z=h.z;z<h.z+h.depth;z++){
   const sides=[x===h.x?'w':'',z===h.z?'n':'',x===h.x+h.width-1?'e':'',z===h.z+h.depth-1?'s':''].filter(Boolean);
   const kind=s=>edges.get(edgeKey(edgeAtSide(x,z,s)));
   const solid=sides.filter(s=>kind(s)==='wall');
   const side=solid[0]||sides[0]||'n';
   const c={x,z,side,solid:!!solid.length,sides,door:sides.some(s=>kind(s)==='door'),id:key(x,z)};
   if(c.door)doors.push(c);
   cells.push(c);
  }
  if(!doors.length)continue;
  const items=[],free=new Set(cells.map(c=>c.id));
  function connected(){
   const todo=[doors[0]],seen=new Set([doors[0].id]);
   for(const {x,z} of todo)for(const [a,b] of [[x+1,z],[x-1,z],[x,z+1],[x,z-1]]){
    const id=key(a,b);if(!free.has(id)||seen.has(id))continue;
    seen.add(id);todo.push({x:a,z:b});
   }
   return seen.size===free.size;
  }
  const distance=c=>Math.min(...doors.map(d=>Math.abs(d.x-c.x)+Math.abs(d.z-c.z)));
  const score=c=>distance(c)+c.sides.length+((c.x*31+c.z*17+seed)%11)*.06;
  function place(use,tall=false){
   const central=use==="dining"&&area>=9;
   const candidates=cells.filter(c=>free.has(c.id)&&!c.door&&(central||c.sides.length)&&(!tall||c.solid));
   candidates.sort((a,b)=>(central?10*((!b.sides.length)-(!a.sides.length)):0)+score(b)-score(a));
   for(const c of candidates){
    free.delete(c.id);
    if(!connected()||[...items,c].some(p=>![[0,1],[0,-1],[1,0],[-1,0]].some(([dx,dz])=>free.has(key(p.x+dx,p.z+dz))))){free.add(c.id);continue}
    items.push({...c,use});blocked.add(c.id);return true;
   }
   return false;
  }
  if(type==='Great hall')place('throne',true);
  if(type==='Barracks')place('rack',true);
  if(!['Great hall','Tavern'].includes(type)){
   const beds=type==='Inn'?3:type==='Barracks'?4:1;
   for(let i=0;i<beds;i++)if(!place('bed',true))place('lowBed');
  }
  place('dining');
  if(area>=6)place('hearth',true);
  if(area>=8)place('storage',true);
  if(area>=10)place('supplies');
  if(['Tavern','Inn','Great hall'].includes(type))for(let i=0;i<Math.floor(area/7);i++)place('dining');
  rooms.push({h,type,items,fit,seed,doors,free});
 }
 cache.set(map,plan);return plan;
}

