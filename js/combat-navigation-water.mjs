import {sampleStreamField} from './combat-stream-field.mjs';
function inside(point,vertices){let sign=0;for(let i=0;i<vertices.length;i++){const a=vertices[i],b=vertices[(i+1)%vertices.length],value=(b.x-a.x)*(point.y-a.y)-(b.y-a.y)*(point.x-a.x);if(Math.abs(value)<=.0001)continue;const current=value>0?1:-1;if(sign===0)sign=current;else if(current!==sign)return false;}return true;}
export function navigationIndoor(point,spaces){for(let i=spaces.length-1;i>=0;i--){const s=spaces[i];if(s.polygon?.length>=3&&inside(point,s.polygon))return s.environment==='indoor';}return false;}
export function buildNavigationWater({field,minX,maxX,minY,maxY,hexW,hexRow,dirs,spaces=[]}){
 const width=maxX-minX+1,height=maxY-minY+1;
 if(!Number.isSafeInteger(width)||!Number.isSafeInteger(height)||width<1||height<1||width*height>65536||dirs.length!==6)throw Error('Invalid navigation water grid');
 const depths=new Float64Array(width*height*6);
 // Bilinear water is zero outside the support of positive source texels.
 // Reject wholly dry edges before the nine exact samples; do not approximate wet ones.
 let left=Infinity,right=-Infinity,top=Infinity,bottom=-Infinity,evaluatedEdges=0;
 if(field.enabled)for(let y=0;y<field.size;y++)for(let x=0;x<field.size;x++)if(field.data[(y*field.size+x)*4+1]>0){left=Math.min(left,x);right=Math.max(right,x);top=Math.min(top,y);bottom=Math.max(bottom,y);}
 if(left!==Infinity){left=(field.bounds[0]+(left-.5)/field.size*field.bounds[2])*(128/3);right=(field.bounds[0]+(right+1.5)/field.size*field.bounds[2])*(128/3);top=(field.bounds[1]+(top-.5)/field.size*field.bounds[3])*((128/3)*.568329);bottom=(field.bounds[1]+(bottom+1.5)/field.size*field.bounds[3])*((128/3)*.568329);}
 for(let y=minY;y<=maxY;y++)for(let x=minX;x<=maxX;x++)for(let d=0;d<6;d++){
  const ax=x*hexW+y*(hexW/2),ay=y*hexRow,bx=(x+dirs[d].x)*hexW+(y+dirs[d].y)*(hexW/2),by=(y+dirs[d].y)*hexRow;
  if(left===Infinity||Math.max(ax,bx)<left-1e-8||Math.min(ax,bx)>right+1e-8||Math.max(ay,by)<top-1e-8||Math.min(ay,by)>bottom+1e-8)continue;
  evaluatedEdges++;
  let depth=0;for(let i=0;i<=8;i++){const t=i/8,hx=x+dirs[d].x*t,hy=y+dirs[d].y*t,p={x:hx*hexW+hy*(hexW/2),y:hy*hexRow};if(navigationIndoor(p,spaces))continue;depth=Math.max(depth,sampleStreamField(field,p.x/(128/3),p.y/((128/3)*.568329)).water||0);}
  depths[((y-minY)*width+x-minX)*6+d]=depth;
 }
 return {depths,minX,maxX,minY,maxY,width,dirs,evaluatedEdges};
}
export function navigationEdgeDepth(grid,from,to,offsets){
 if(!grid||!Number.isInteger(from.x)||!Number.isInteger(from.y))return null;
 const d=grid.dirs.findIndex(v=>v.x===to.x-from.x&&v.y===to.y-from.y);if(d<0)return null;
 let depth=0;for(const o of offsets){const x=from.x+o.x,y=from.y+o.y;if(!Number.isInteger(x)||!Number.isInteger(y)||x<grid.minX||x>grid.maxX||y<grid.minY||y>grid.maxY)return null;depth=Math.max(depth,grid.depths[((y-grid.minY)*grid.width+x-grid.minX)*6+d]);}return depth;
}
