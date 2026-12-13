import {traceStream} from './combat-stream-field.mjs';
// Move the centerline, never narrow or clip the channel to fit a wall.
export function routeAroundRocks(points,width,rocks){
 if(!rocks.length)return points;
 const initial=traceStream(points,Math.max(.6,points.reduce((s,p,i)=>i?s+Math.hypot(p.x-points[i-1].x,p.y-points[i-1].y):0,0)/55));
 const path=initial.map(p=>({x:p.x,y:p.y}));
 // Keep the wet channel clear; the shallow bank apron may meet the rock foot.
 const clearance=width*.29;
 if(!initial.some(p=>rocks.some(r=>Math.hypot(p.x-r.x,p.y-r.y)<clearance)))return points;
 function project(p,attach){
  for(let pass=0;pass<4;pass++){
   let closest=null,d=Infinity;
   for(const r of rocks){const n=Math.hypot(p.x-r.x,p.y-r.y);if(n<d){d=n;closest=r;}}
   if(d>=clearance && !attach)break;
   const dx=p.x-closest.x,dy=p.y-closest.y;
   if(d<1e-6){p.y+=clearance;continue;}
   p.x+=dx/d*(clearance-d);p.y+=dy/d*(clearance-d);
  }
 }
 for(let iteration=0;iteration<8;iteration++){
  const old=path.map(p=>({...p}));
  for(let i=0;i<path.length;i++){
   const p=path[i];
   if(i>0&&i<path.length-1){p.x=old[i].x*.5+(old[i-1].x+old[i+1].x)*.25;p.y=old[i].y*.5+(old[i-1].y+old[i+1].y)*.25;}
   project(p,initial[i] && rocks.some(r=>Math.hypot(initial[i].x-r.x,initial[i].y-r.y)<width*.65));
  }
 }
 const trace=traceStream(path,.2);
 for(const p of trace)for(const r of rocks)if(Math.hypot(p.x-r.x,p.y-r.y)<width*.24)
  throw Error('Not enough room to keep stream width around these rocks. Move the path outward or reduce its width.');
 return path;
}
