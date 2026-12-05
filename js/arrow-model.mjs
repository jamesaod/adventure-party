import {ARROW_MESH} from '../assets/models/weapons/meshy-1/arrow-runtime.mjs';
let texture;
// Same +Y, nock-at-origin convention as the existing arrow attachment.
export function createArrowModel(T){
 if(!texture&&typeof document!=='undefined'){texture=new T.TextureLoader().load(new URL('../assets/models/weapons/meshy-1/'+ARROW_MESH.texture,import.meta.url).href);texture.colorSpace=T.SRGBColorSpace;}
 const root=new T.Group();root.name='Arrow1Model';
 for(const data of ARROW_MESH.meshes){const g=new T.BufferGeometry();for(const [key,size]of [['position',3],['normal',3],['uv',2]])g.setAttribute(key,new T.Float32BufferAttribute(data[key],size));if(data.index)g.setIndex(data.index);const material=new T.MeshStandardMaterial({map:texture||null,color:0xffffff,roughness:.8});root.add(new T.Mesh(g,material));}
 return root;
}
