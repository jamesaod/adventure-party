import * as THREE from '../assets/vendor/three/three.module.min.js';
import {unitSnowGroundMatrix} from './combat-unit-snow-occlusion.mjs?v=natural-ac1';
// Only flattened debris uses this receiver. Standing trees and retained 3D limbs are untouched.
export function installBranchPatchWater(material){
 const u=material.userData.branchWater={enabled:{value:false},map:{value:null},bounds:{value:new THREE.Vector4()},ground:{value:new THREE.Matrix4()},metres:{value:1}};
 const prior=material.onBeforeCompile,priorKey=material.customProgramCacheKey();
 material.transparent=true;material.depthWrite=false;
 material.onBeforeCompile=shader=>{prior(shader);Object.assign(shader.uniforms,{branchWaterEnabled:u.enabled,branchWaterMap:u.map,branchWaterBounds:u.bounds,branchGround:u.ground,branchMetres:u.metres});
 shader.vertexShader='uniform bool branchWaterEnabled;uniform sampler2D branchWaterMap;uniform vec4 branchWaterBounds;uniform mat4 branchGround;uniform float branchMetres;varying float branchWaterDepth;\n'+shader.vertexShader.replace('#include <project_vertex>',`#include <project_vertex>
 branchWaterDepth=0.;
 if(branchWaterEnabled){vec4 wp=modelMatrix*vec4(transformed,1.);vec2 ground=(branchGround*vec4(wp.x,0.,wp.z,1.)).xy/vec2(128./3.,128./3.*.568329);vec2 uv=(ground-branchWaterBounds.xy)/branchWaterBounds.zw;
 if(all(greaterThanEqual(uv,vec2(0.)))&&all(lessThanEqual(uv,vec2(1.)))){vec4 channel=texture2D(branchWaterMap,uv);float wear=max(smoothstep(0.,.14,channel.r),smoothstep(0.,.02,channel.g));wp.y-=channel.r*wear*branchMetres;branchWaterDepth=max(0.,channel.g);mvPosition=viewMatrix*wp;gl_Position=projectionMatrix*mvPosition;}}
 `);
 shader.fragmentShader='varying float branchWaterDepth;\n'+shader.fragmentShader.replace('#include <opaque_fragment>',`float submerged=1.-exp(-branchWaterDepth*3.);outgoingLight=mix(outgoingLight,outgoingLight*vec3(.40,.57,.65),submerged);diffuseColor.a*=exp(-branchWaterDepth*3.);\n#include <opaque_fragment>`);
 };material.customProgramCacheKey=()=>priorKey+'-branch-bed-v1';
}
export function bindBranchPatchWater(root,camera,direct,view){
 const water=direct.host.unitWaterSurface;
 const matrix=unitSnowGroundMatrix(camera,{x:direct.center.x,y:direct.center.y,width:157.5*direct.scale,height:210*direct.scale,anchor:{x:.5,y:.875}},view);
 const up=Math.sqrt(1-camera.matrixWorld.elements[6]**2),metres=10/(direct.scale*up);
 root.traverse(mesh=>{const u=mesh.material?.userData.branchWater;if(!u)return;u.enabled.value=!!water?.enabled;if(water){u.map.value=water.stream;u.bounds.value.fromArray(water.bounds);}u.ground.value.copy(matrix);u.metres.value=metres;});
}
