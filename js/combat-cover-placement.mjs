import {canopyPlacements} from './grass-canopy.mjs?v=soft-grass1';
import {CANOPY_GRASS_DEFAULTS as GROUND_COVER_DEFAULTS} from './grass-presets.mjs?v=foliage-restored1';
export function coverHash(x,y,salt=0){let h=Math.imul(x,374761393)^Math.imul(y,668265263)^Math.imul(salt+1,1442695041);h=Math.imul(h^(h>>>13),1274126177);return ((h^(h>>>16))>>>0)/4294967296;}
export function coverField(x,y){
 const noise=(x,y)=>{const ix=Math.floor(x),iy=Math.floor(y),u=x-ix,v=y-iy,a=u*u*(3-2*u),b=v*v*(3-2*v);return (coverHash(ix,iy)*(1-a)+coverHash(ix+1,iy)*a)*(1-b)+(coverHash(ix,iy+1)*(1-a)+coverHash(ix+1,iy+1)*a)*b;};
 return noise(x*.31,y*.31)*.7+noise(x*.89+19,y*.89-8)*.3;
}
export function coverContains(p,x,y){let inside=false;for(let i=0,j=p.length-1;i<p.length;j=i++){const a=p[i],b=p[j];if(((a.y>y)!==(b.y>y))&&x<(b.x-a.x)*(y-a.y)/(b.y-a.y)+a.x)inside=!inside;}return inside;}
export function coverPlacements(face,tuning=GROUND_COVER_DEFAULTS){
 if(!face.grass||face.snowEligible<=0||face.points.length<3)return [];
 const unit=face.grassUnit||128/3,squash=face.grassSquash||.568329,step=.43*unit,sy=step*squash,p=face.points,out=[];
 const x0=Math.floor(Math.min(...p.map(v=>v.x))/step),x1=Math.floor(Math.max(...p.map(v=>v.x))/step),y0=Math.floor(Math.min(...p.map(v=>v.y))/sy),y1=Math.floor(Math.max(...p.map(v=>v.y))/sy);
 for(let gx=x0;gx<=x1;gx++)for(let gy=y0;gy<=y1;gy++){
  const x=(gx+.1+coverHash(gx,gy,1)*.8)*step,y=(gy+.1+coverHash(gx,gy,2)*.8)*sy;
  const field=coverField(x/unit,y/(unit*squash)),seed=coverHash(gx,gy,3),pick=coverHash(gx,gy,4);
  // Cohesive lush islands, sparse dry margins and persistent openings.
  const type=pick<.026?1:pick<.043?2:0;
  if(type===0&&tuning.canopyEnabled)continue;
  if(type===0&&seed>Math.max(.10,Math.min(.95,(field-.19)*1.7)))continue;
  // Three distinct roots per accepted grass cell; debris density stays unchanged.
  // Wrap offsets within the cell so clipping fragments cannot change placement.
  for(let tuft=0;tuft<(type===0?(tuning.tufts??3):1);tuft++){
   const px=tuft===0?x:(gx+((x/step-gx+tuft/3)%1))*step;
   const py=tuft===0?y:(gy+((y/sy-gy+tuft*.381966)%1))*sy;
   if(!coverContains(p,px,py))continue;
   if(tuning.groundWater?.(px,py,unit,squash)>.02)continue;
   if(type===0&&tuning.grassCoverage&&coverHash(gx,gy,31+tuft)>=tuning.grassCoverage(px,py,unit,squash))continue;
   out.push({x:px,y:py,unit,squash,groundElevation:tuning.groundElevation?.(px,py,unit,squash)||0,seed:coverHash(gx,gy,7+tuft),type,field,key:gx+','+gy+':'+tuft});
  }
 }
 return out.concat(canopyPlacements(face,tuning,coverHash,coverContains));
}

// Worker candidates defer live terrain callbacks to the owning thread.
export function finishCoverPlacements(items,tuning){return items.filter(p=>{
 if(tuning.groundWater?.(p.x,p.y,p.unit,p.squash)>.02)return false;
 if((p.type===0||p.type===3)&&tuning.grassCoverage){
  const canopy=p.type===3,parts=(canopy?p.key.slice(7):p.key).split(':');
  const [gx,gy]=parts[0].split(',').map(Number),salt=canopy?83:31+Number(parts[1]);
  if(coverHash(gx,gy,salt)>=tuning.grassCoverage(p.x,p.y,p.unit,p.squash))return false;
 }
 p.groundElevation=tuning.groundElevation?.(p.x,p.y,p.unit,p.squash)||0;return true;
});}
