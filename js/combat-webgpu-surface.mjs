import * as THREE from '../assets/vendor/three-webgpu/three.webgpu.min.js';
import {uniformArray} from '../assets/vendor/three-webgpu/three.tsl.min.js';
import {liveImage,liveFloatArray,finishMaterial} from './combat-webgpu-nodes.mjs';
import {createStage as vertex,declarations as vertexDeclarations} from './combat-webgpu-surface-vertexShader.mjs';
import {createStage as fragment,declarations as fragmentDeclarations} from './combat-webgpu-surface-fragmentShader.mjs';
import {createStage as shadowVertex,declarations as shadowVertexDeclarations} from './combat-webgpu-surface-shadowVertexShader.mjs';
import {createStage as shadowFragment,declarations as shadowFragmentDeclarations} from './combat-webgpu-surface-shadowFragmentShader.mjs';
import {createStage as gpuVertex} from './combat-webgpu-surface-gpuVertexShader.mjs';
export const surfaceDeclarations=[...vertexDeclarations,...fragmentDeclarations];
export const shadowDeclarations=[...shadowVertexDeclarations,...shadowFragmentDeclarations];
export function createSurfaceMaterial(parameters,shadow=false){
 const {uniforms,vertexShader,fragmentShader,defines,...flags}=parameters;
 const material=new THREE.NodeMaterial();material.setValues(flags);material.name='Combat terrain surface (WebGPU)';
 const images=new Map(),arrays=new Map(),varyings={};
 const image=name=>{if(!images.has(name))images.set(name,liveImage(uniforms,name));return images.get(name);};
 const array=(name,type,count)=>{if(!arrays.has(name)){if(type==='float'){arrays.set(name,liveFloatArray(uniforms,name,count));}else{const size=Number(type.slice(-1)),Vector=THREE['Vector'+size],values=Array.from({length:count},()=>new Vector()),node=uniformArray(values,type),upload=node.update.bind(node);node.onObjectUpdate(frame=>{const source=uniforms[name].value;for(let i=0;i<count;i++)values[i].fromArray(source,i*size);upload(frame);});arrays.set(name,node);}}return arrays.get(name);};
 material.vertexNode=(shadow?shadowVertex:defines?.GPU_SURFACE?gpuVertex:vertex)(uniforms,varyings,image,array);
 material.fragmentNode=(shadow?shadowFragment:fragment)(uniforms,varyings,image,array);
 return finishMaterial(material,uniforms,[...images.values()]);
}
