import * as T from '../assets/vendor/three/three.module.min.js';
import {terrainForEncounter} from './exploration-encounters.mjs';
import {turfBuffer} from './exploration-grass.mjs';
import {gateSites,gateTerrain} from './gatehouse.mjs';
import {compile} from './transfer-rules.mjs';

function encode(values){
 const bytes=new Uint8Array(new Float32Array(values).buffer);
 let s='';
 for(let i=0;i<bytes.length;i+=16384)s+=String.fromCharCode(...bytes.subarray(i,i+16384));
 return btoa(s);
}

// Use the walk's actual draws, including clipped roofs, stone instances and hinge transforms.
export function transfer(map,state,scene,cell){
 const terrain=terrainForEncounter(map,state,state.openDoors,64,31.5,1);
 const sites=gateSites(map);
 const field=compile(terrain);
 if(sites.length){
  const passage=compile(gateTerrain(terrain,sites));
  field.blocked=passage.blocked;
  field.edges=passage.edges;
 }
 const [dx,dz]=[[0,-1],[1,0],[0,1],[-1,0]][state.facing];
 field.enemy=[dx*terrain.cellW*3,dz*terrain.cellH*3];
 field.name=map.name;field.spacing=terrain.scale*1.5;
 field.origin=[state.x,state.z];
 field.gates=sites.map(g=>{
  const cells=field.cells.filter(([q,r])=>{
   const p=terrain.cellAt(q,r);return p.x===g.x&&p.z===g.z;
  }).map(p=>p.join(','));
  const segment=[-1,1].map(sign=>{
   const p=terrain.project(g.x+sign*g.dx*.5,g.z+sign*g.dz*.5);
   return [p.x,p.y];
  });
  return {...g,open:state.openDoors.has(g.id),cells,segment};
 });
 field.homes=map.timberHomes||[];
 field.inside=field.homes.some(h=>state.x>=h.x&&state.x<h.x+h.width&&state.z>=h.z&&state.z<h.z+h.depth);
 const textures={},draws=[],turf=[];
 function storeTexture(tex){
  if(!tex?.image)return '';
  const img=tex.image,id=tex.source.uuid;
  if(!textures[id]){
   const canvas=document.createElement('canvas');
   canvas.width=Math.min(512,img.width);canvas.height=Math.min(512,img.height);
   const ctx=canvas.getContext('2d');
   if(tex.isDataTexture){
    const pixels=ctx.createImageData(img.width,img.height);
    pixels.data.set(img.data);ctx.putImageData(pixels,0,0);
   }else ctx.drawImage(img,0,0,canvas.width,canvas.height);
   textures[id]=canvas.toDataURL().split(',')[1];
  }
  return id;
 }
 scene.updateMatrixWorld(true);
 scene.traverseVisible(o=>{
  if(o.userData.turf){turf.push(encode(turfBuffer(o,state,cell)));return;}
  if(!o.isMesh||o.material?.isSpriteMaterial)return;
  const g=o.geometry,a=g.attributes;
  if(!a.position?.count||o.isInstancedMesh&&!o.count)return;
  const m=new T.Matrix4(),c=new T.Color(),instances=[];
  for(let i=0;i<(o.isInstancedMesh?o.count:1);i++){
   if(o.isInstancedMesh){o.getMatrixAt(i,m);m.premultiply(o.matrixWorld);}
   else m.copy(o.matrixWorld);
   // Combat toggles visibility at the closed position, regardless of walk animation.
   if(o.userData.gate)m.elements[13]-=o.position.y;
   m.elements[12]-=state.x*cell;m.elements[14]-=state.z*cell;
   if(o.instanceColor)o.getColorAt(i,c);
   instances.push([...m.elements,c.r,c.g,c.b]);
  }
  for(const group of Array.isArray(o.material)?g.groups:[{start:0,count:g.index?.count??a.position.count}]){
   const mat=Array.isArray(o.material)?o.material[group.materialIndex]:o.material;
   if(!mat?.visible||!group.count||!mat.color)continue;
   const meadow=!!mat.userData.meadow;
   const tex=meadow?null:mat.map,id=storeTexture(tex);
   const pbr=tex?.isDataTexture&&mat.normalMap&&mat.roughnessMap?
    {normalId:storeTexture(mat.normalMap),roughnessId:storeTexture(mat.roughnessMap)}:{};
   const pos=[],normals=[],uv=[],colors=[],v=new T.Vector2();
   for(let j=group.start;j<group.start+group.count;j++){
    // Godot fronts wind clockwise.
    const idx=j+(j%3===1?1:j%3===2?-1:0);
    const k=g.index?g.index.getX(idx):idx;
    if(a.normal&&!mat.flatShading)normals.push(a.normal.getX(k),a.normal.getY(k),a.normal.getZ(k));
    pos.push(a.position.getX(k),a.position.getY(k),a.position.getZ(k));
    if(id&&a.uv){v.fromBufferAttribute(a.uv,k);if(!o.isInstancedMesh||g.parameters?.height>.15||mat.userData.roadCell){tex.updateMatrix();v.applyMatrix3(tex.matrix);}if(tex.flipY)v.y=1-v.y;uv.push(v.x,v.y);}
    if(mat.vertexColors&&a.color)colors.push(a.color.getX(k),a.color.getY(k),a.color.getZ(k),1);
   }
   // Separate upper floors even when the generator batches them with ground beams.
   for(const upper of [false,true]){
    const subset=instances.filter(m=>(o.userData.gallery??(!o.userData.gate&&(o.parent?.name==='GenerateHouse roof'||m[13]>=3.44)))===upper);
    if(!subset.length)continue;
    const ground=!!o.userData.paving||o.isInstancedMesh&&g.parameters?.height<=.15&&g.parameters?.width===cell;

    draws.push({...pbr,gate:o.userData.gate||'',fort:o.name==='Stone fortifications',upper,ground,meadow,pos:encode(pos),normals:encode(normals),uv:encode(uv),colors:encode(colors),id,color:mat.color.toArray(),alpha:mat.opacity,instances:subset});
   }
  }
 });
 if(field.cells.length-field.blocked.length<4)throw Error('Too little space for a patrol.');
 return JSON.stringify({field,draws,textures,turf});
}
