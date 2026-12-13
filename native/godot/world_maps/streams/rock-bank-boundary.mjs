// Rasterized low rock faces define a hard water boundary; extend the shallow
// bank into small recesses without moving the opposite bank or flooding land.
export function conformRockBanks(field,polygons){
 const {size,bounds,data}=field,solid=new Uint8Array(size*size);
 const sx=bounds[2]/size,sy=bounds[3]/size;
 for(const poly of polygons){
  const minX=Math.max(0,Math.floor((Math.min(...poly.map(p=>p.x))-bounds[0])/sx));
  const maxX=Math.min(size-1,Math.ceil((Math.max(...poly.map(p=>p.x))-bounds[0])/sx));
  const minY=Math.max(0,Math.floor((Math.min(...poly.map(p=>p.y))-bounds[1])/sy));
  const maxY=Math.min(size-1,Math.ceil((Math.max(...poly.map(p=>p.y))-bounds[1])/sy));
  for(let y=minY;y<=maxY;y++)for(let x=minX;x<=maxX;x++){
   const px=bounds[0]+(x+.5)*sx,py=bounds[1]+(y+.5)*sy;let inside=false;
   for(let i=0,j=poly.length-1;i<poly.length;j=i++){
    const a=poly[i],b=poly[j];
    if((a.y>py)!=(b.y>py)&&px<(b.x-a.x)*(py-a.y)/(b.y-a.y)+a.x)inside=!inside;
   }
   if(inside)solid[y*size+x]=1;
  }
 }
 // Distance to rock, in world units, for a short bank-contact transition.
 const distance=new Float32Array(size*size);distance.fill(1e6);
 for(let k=0;k<solid.length;k++)if(solid[k])distance[k]=0;
 const diagonal=Math.hypot(sx,sy);
 for(let pass=0;pass<2;pass++)for(let n=0;n<solid.length;n++){
  const k=pass?solid.length-1-n:n,x=k%size,y=Math.floor(k/size),dir=pass?1:-1;
  for(const [ox,oy,w] of [[dir,0,sx],[0,dir,sy],[dir,dir,diagonal],[-dir,dir,diagonal]]){
   if(x+ox<0||x+ox>=size||y+oy<0||y+oy>=size)continue;
   distance[k]=Math.min(distance[k],distance[k+ox+oy*size]+w);
  }
 }
 let masked=0,filled=0;
 for(let k=0;k<solid.length;k++){
  const o=k*4;
  if(solid[k]){if(data[o+1]>0)masked++;data[o+1]=0;continue;}
  if(distance[k]<.20 && data[o]>.14){
   const level=field.settings.level-data[o+2]*.0015;
   const contact=.08*(1-distance[k]/.35);
   if(data[o+1]<contact){data[o]=Math.max(data[o],-level+contact);data[o+1]=contact;filled++;}
  }
 }
 return {masked,filled,solid};
}
