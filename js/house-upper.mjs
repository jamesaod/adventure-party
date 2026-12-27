// IRCSS GenerateHouse, rectangular repeat zone, frames 022–024 and 041–054.
// HouseOne seed, in Blender units. The initial .25 extrusion follows a
// normalized three-axis corner normal. Omit Set Position.005 (wall lean).
import {roofPlan} from './house-roof.mjs';
const start=2.353889, lip=.25/Math.sqrt(3), pitch=1.6;
// Two integer inputs to the Jenkins lookup3 finalizer (Blender Random Value).
function randomValue(x,y){
 const rot=(v,b)=>(v<<b)|(v>>>(32-b));
 let c=0xdeadbeef+8+13,a=c+x,b=c+y;
 c=(c^b)-rot(b,14);a=(a^c)-rot(c,11);b=(b^a)-rot(a,25);
 c=(c^b)-rot(b,16);a=(a^c)-rot(c,4);b=(b^a)-rot(a,14);
 return (((c^b)-rot(b,24))>>>0)/4294967295;
}
const sourceSeed=29+13.1+17*(3.14887547*7.3-11.97035694*10.7-.16063322*8.6);
function windowPoints(spans,floor){
 const seed=Math.trunc(sourceSeed+28.2+floor);
 const perimeter=2*(spans[0]+spans[1]),count=Math.floor(perimeter/pitch)+1;
 const points=[[],[],[],[]];
 let id=0,origin=0;
 // HouseOne winds around the base, starting at the left corner.
 for(const face of [3,2,1,0]){
  const span=spans[face%2];
  for(let i=Math.ceil((origin+pitch/2)*count/perimeter);i*perimeter/count<=origin+span-pitch/2;i++){
   // Join Geometry prepends four evaluated corners before the sampled curve.
   const post=randomValue(i+4,seed)<=.20833333;
   points[face].push({u:i*perimeter/count-origin-span/2,post,index:id});
   if(!post)id++;
  }
  origin+=span;
 }
 return points;
}
export function upperFloors({width,depth,x,z,front='s',stone=false,cathedral=false,oak=false,roofType,stories=3,cuts=[[],[],[],[]]}){
 if(![width,depth,x,z].every(Number.isSafeInteger)||Math.min(width,depth)<2||Math.max(width,depth)>512)throw Error('Bad footprint');
 if(![1,2,3].includes(stories))throw Error('Invalid story count');
 const sides=[], spans=[2*(width+lip),2*(depth+lip)];
 const levels=[start],points=[];
 for(let floor=0;floor<stories-1;floor++){
  levels.push(levels[floor]+1.6+.2*randomValue(0,Math.trunc(sourceSeed+floor)));
  points.push(windowPoints(spans,floor));
 }
 for(let face=0;face<4;face++){
  const span=spans[face%2],offset=spans[1-face%2]/2;
  const parts=[],windows=[];
  if(stone){sides.push({span,offset,parts,windows});continue;}
  sides.push({span,offset,parts,windows});
  const box=(tone,x,y,z,w,h,d,n=0,angle=0)=>parts.push([tone,x,y,z,w,h,d,n,0,angle]);
  function beam(a,b,c,d,r=.032,n=4){
   box(4,(a+c)/2,(b+d)/2,.012,2*r,Math.hypot(c-a,d-b),2*r,n,Math.atan2(a-c,d-b));
  }
  const left=-span/2,right=-left;
  for(let floor=0;floor<stories-1;floor++){
   const bottom=levels[floor],top=levels[floor+1],h=top-bottom;
   // Position-dependent seed, separate streams per face and repeat.
   let seed=(Math.imul(x,73856093)^Math.imul(z,19349663)^Math.imul(face+1,83492791)^Math.imul(floor+1,19937))>>>0;
   const rand=()=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296);
   box(11,0,bottom+h/2,-.05,span,h,.1);
   const radius=.045+.035*rand();
   beam(left,bottom,right,bottom,radius,6);
   if(floor===stories-2)beam(left,top,right,top,radius,6);
   beam(left,bottom,left,top,radius,6);
   // Curve to Points LENGTH on the closed horizontal perimeter.
   const posts=[left,right],panes=[];
   for(const {u,post,index} of points[floor][face]){
    if(post||cuts[face].some(([a,b,neighbor=3])=>neighbor>=floor+1&&u+.95>a&&u-.95<b)){
     posts.push(u);beam(u,bottom,u,top);continue;
    }
    // Generate Windows: offset, calculated width, mullions and planter.
    const id=Math.trunc(sourceSeed+28.2+floor)+index;
    const center=u-randomValue(159,id)*.4+.2,cy=bottom+.7*h+randomValue(18,id)*.05-.025;
    const cols=Math.round(randomValue(id,21)*4294967295)%3===2?4:2;
    const half=Math.min(.165*(cols+randomValue(57,id)*.2-.1),center-left-.06,right-center-.06);
    // Generate Windows Math.003 adds the normal converted to a scalar.
    const heightId=Math.trunc(index+(face<2?1:-1)/3);
    const high=cy+.4+.15*randomValue(60,heightId),low=2*cy-high;
    const a=center-half,b=center+half;
    panes.push([a,b]);windows.push({floor,a,b,low,high});
    posts.push(a,b);
    box(12,center,cy,.02,2*half,high-low,.012);
    for(let j=0;j<=cols;j++){
     const t=a+2*half*j/cols,outer=j===0||j===cols;
     beam(t,outer?bottom:low,t,high,outer?.048:.04);
    }
    for(let j=0;j<=3;j++){
     const v=low+(high-low)*j/3;
     beam(a-.045,v,b+.045,v,.04);
    }
    beam(a,bottom,b,low);beam(b,bottom,a,low);
    if(rand()>.21667){
     // Skip former flower-box samples to preserve the rest of the seeded layout.
     for(let j=0;j<2+4*Math.ceil(half*44);j++)rand();
    }
   }
   // CreateDiagonalBeams twice, snapping to neighboring support points.
   posts.sort((a,b)=>a-b);
   const used=new Set();
   for(let pass=0;pass<2;pass++)for(let i=0;i<posts.length;i++){
    const j=i+(rand()<.5?-1:1),a=posts[i],b=posts[j];
    if(b===undefined||used.has(i+','+j)||Math.abs(b-a)<.25)continue;
    if(panes.some(([l,r])=>Math.min(a,b)<r&&Math.max(a,b)>l))continue;
    used.add(i+','+j);beam(a,bottom,b,top);
   }
  }
 }
 const swap=front==='e'||front==='w';
 if(cathedral){
  const adj=cuts.map((_,i)=>cuts[(i+"senw".indexOf(front))%4]);
  return {sides,levels,spans,roof:windowRoof(swap?depth:width,swap?width:depth,levels.at(-1),adj)};
 }
 return {sides,levels,spans,roof:roofPlan(swap?depth:width,swap?width:depth,levels[stories-1],sourceSeed,randomValue,cuts.map((_,i)=>cuts[(i+("senw".indexOf(front)+4)%4)%4]),stone,roofType?roofType==="straight":stone||stories===1,roofType,oak)};
}

// Rectangular slate hip with overlapping courses and a pierced stone parapet.
function windowRoof(X,Y,base,cuts){
 const parts=[],faces=[],span=Math.min(X,Y),rise=Math.min(3,span*.62);
 const rows=Math.ceil(Math.hypot(span,rise)/.18);
 const ridge=base+rise+.15;
 for(let side=0;side<4;side++){
  const turn=([x,y,z])=>[[x,y,z],[y,-x,z],[-x,-y,z],[-y,x,z]][side];
  const run=side%2?Y:X,out=side%2?X:Y;
  const at=(sign,i,h)=>turn([sign*(run-span*i/rows),out-span*i/rows,base+.15+rise*i/rows+h]);
  for(let i=0;i<rows;i++){
   faces.push([i%5===1?15:13,...at(-1,i,.035),...at(1,i,.035),...at(1,i+1,0),...at(-1,i+1,0)]);
   faces.push([14,...at(-1,i,0),...at(1,i,0),...at(1,i,.035),...at(-1,i,.035)]);
  }
  const block=(u,z,w,d,h,t=9)=>parts.push([t,...turn([u,out-.045,base+z]),w,d,h,side*Math.PI/2,0]);
  block(0,.045,2*run,.18,.14);
  block(0,.27,2*run,.10,.055);
  for(let i=0;i<run*10;i++)block(i/5-run,.18,.042,.065,.18,8);
  for(let i=0;i<run;i++){
   const u=2*i-run;
   block(u,.22,.18,.18,.42);
   block(u,.43,.23,.23,.07,8);
   block(u,.57,.115,.115,.24);
   block(u,.7,.15,.15,.055);
   for(let j=0;j<6;j++)block(u,.75+j*.05,.10-j*.015,.10-j*.015,.055,8);
  }
 }
 return {ridge,parts,faces,windows:[],limits:cuts.map((c,i)=>c.length?(i%2?X:Y):null)};
}
