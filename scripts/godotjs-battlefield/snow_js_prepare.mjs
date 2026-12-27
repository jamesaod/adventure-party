import {canopyExposure} from './snow_js_shelter.mjs';
import {createSnowCoatCoverage} from '../../js/combat-snow-coats.mjs';
const f=Math.fround,clamp=v=>Math.max(0,Math.min(1,v)),smooth=(a,b,v)=>{const t=clamp((v-a)/(b-a));return t*t*(3-2*t);};
// Adapter preserves native units, field resolution and Vector2 float32 rounding.
export function prepareField(m){
 const start=Date.now(),{size,bounds:b,rect:r,trees}=m.config,n=size*size;
 const stream=new Float32Array(m.stream),wear=new Uint8Array(m.wear),shore=new Float32Array(m.shore),ramp=new Uint8Array(m.ramp),blend=new Float32Array(m.blend);
 const coats=new Uint8Array(n*4),eligible=new Uint8Array(n),base_allowed=new Uint8Array(n),limits=new Uint8Array(n*3),depths=new Float32Array(n),heights=new Float32Array(n),exposure=new Uint8Array(n),constraints=new Uint8Array(n*4);exposure.fill(255);
 for(let y=0;y<size;y++)for(let x=0;x<size;x++){
  const i=y*size+x,c=stream[i*4],water=stream[i*4+1],bank=Math.max(smooth(0,.14,c),smooth(0,.02,water));
  depths[i]=wear[i*4+1]/255*.1524;heights[i]=water>0?(-c+water)*.4921259843:(-depths[i]*(1-bank)-c*bank)*.4921259843;
  const px=f(b[0]+(x+.5)*b[2]/size),py=f(b[1]+(y+.5)*b[3]/size);
  base_allowed[i]=+(px>=r[0]&&py>=r[1]&&px<f(r[0]+r[2])&&py<f(r[1]+r[3])&&water<=0);eligible[i]=base_allowed[i];
  const layers=shore[i]*3;limits[i*3]=ramp[Math.round(clamp(layers)*1024)];limits[i*3+1]=ramp[Math.round(clamp(layers-1)*1024)];limits[i*3+2]=Math.round(clamp(layers-2)*255);
 }
 // Surface code 2 is an elevated receiver, exempt from basin flooding.
 const path=m.config.deck;
 if(path?.length){
  for(let y=0;y<size;y++){
   if(Math.abs(b[1]+(y+.5)*b[3]/size)>m.config.deck_width)continue;
   for(let x=0;x<size;x++){
    const px=b[0]+(x+.5)*b[2]/size;
    if(px<path[0][0]||px>path[path.length-1][0])continue;
    const u=(px-path[0][0])*(path.length-1)/(path[path.length-1][0]-path[0][0]);
    const j=Math.min(Math.floor(u),path.length-2),i=y*size+x;
    heights[i]=path[j][1]+(path[j+1][1]-path[j][1])*(u-j);
    depths[i]=0;base_allowed[i]=2;eligible[i]=1;limits.fill(255,i*3,i*3+3);
   }
  }
 }
 const terrain_ms=Date.now()-start;
 exposure.set(canopyExposure(size,b,trees));
 const shelter_ms=Date.now()-start-terrain_ms,sourceLimits=new Uint8Array(n*4),spans=[];let run=-1,total=0;
 for(let i=0;i<n;i++){
  if(run>=0&&(!eligible[i]||i%size===0)){spans.push(run,i,total);run=-1;}
  if(eligible[i]){if(run<0)run=i;total++;}
  const q=i*3,p=i*4;sourceLimits[p]=limits[q];sourceLimits[p+1]=limits[q+1];sourceLimits[p+2]=limits[q+2];
  constraints[p]=Math.round((blend[limits[q]]+blend[limits[q+1]]+limits[q+2]/255)/3*255);constraints[p+1]=exposure[i];constraints[p+2]=eligible[i]?255:0;constraints[p+3]=255;
 }
 if(run>=0)spans.push(run,n,total);
 const k=createSnowCoatCoverage(),stride=Math.ceil(size/32);
 k.importDepositState({width:size,height:size,bounds:[0,0,size,size],first:new Uint8Array(n),second:new Uint8Array(n),depth:new Uint8Array(n),extra:new Uint8Array(n),eligible,missing:[new Uint32Array(size*stride),new Uint32Array(size*stride)],rows:[new Int32Array(size+1),new Int32Array(size+1)],stride,limits:sourceLimits,exposure:Float32Array.from(exposure,v=>v/255),total:0,counts:[0,0,0],progress:[0,0,0],regions:new Map()});
 k.applyDepositPatch({indices:[],values:[],total:0,counts:[0,0,0],progress:[0,0,0]});const state=k.exportDepositState();
 const fields={coats,eligible,base_allowed,limits,depths,heights,exposure,constraints,eligible_spans:Int32Array.from(spans),missing0:state.missing[0],missing1:state.missing[1],rows0:state.rows[0],rows1:state.rows[1]},layout={};let length=0;
 for(const [name,a] of Object.entries(fields)){length=(length+3)&~3;layout[name]=[length,a.byteLength];length+=a.byteLength;}
 const bytes=new Uint8Array(length);for(const [name,a] of Object.entries(fields))bytes.set(new Uint8Array(a.buffer,a.byteOffset,a.byteLength),layout[name][0]);
 return {k,state,bytes:bytes.buffer,meta:{prepared:true,layout,stride,total,missing:[total-state.counts[0],total-state.counts[1]],progress:state.progress.reduce((a,b)=>a+b,0),terrain_ms,shelter_ms,total_ms:Date.now()-start}};
}
