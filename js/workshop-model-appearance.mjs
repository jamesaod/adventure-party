// Per-MOB surface adjustments, shared by authoring and direct battlefield models.
export const DEFAULT_MODEL_APPEARANCE=Object.freeze({hue:0,contrast:1,brightness:1});
export function normalizeModelAppearance(value){
 if(value!=null&&(typeof value!=='object'||Array.isArray(value)))throw Error('Invalid model appearance.');
 const result={...DEFAULT_MODEL_APPEARANCE,...value};
 for(const [key,min,max] of [['hue',-180,180],['contrast',0,2],['brightness',0,2]])
  if(!Number.isFinite(result[key])||result[key]<min||result[key]>max)throw Error(`Model ${key} must be between ${min} and ${max}.`);
 return {hue:result.hue,contrast:result.contrast,brightness:result.brightness};
}
export function patchModelAppearanceShader(shader,material){
 const value=material.userData.workshopModelAppearance;
 if(!value)return;
 shader.uniforms.workshopModelTone={value:[value.hue*Math.PI/180,value.contrast,value.brightness]};
 // Retain a live uniform without putting compiled shader objects in serializable userData.
 uniforms.set(material,shader.uniforms.workshopModelTone);
 shader.fragmentShader='uniform vec3 workshopModelTone;\n'+shader.fragmentShader.replace('#include <color_fragment>',`#include <color_fragment>
 float whc=cos(workshopModelTone.x), whs=sin(workshopModelTone.x);
 vec3 whrgb=diffuseColor.rgb;
 diffuseColor.rgb=vec3(
 dot(whrgb,vec3(.213+.787*whc-.213*whs,.715-.715*whc-.715*whs,.072-.072*whc+.928*whs)),
 dot(whrgb,vec3(.213-.213*whc+.143*whs,.715+.285*whc+.140*whs,.072-.072*whc-.283*whs)),
 dot(whrgb,vec3(.213-.213*whc-.787*whs,.715-.715*whc+.715*whs,.072+.928*whc+.072*whs)));
 diffuseColor.rgb=max(vec3(0.),(diffuseColor.rgb-.5)*workshopModelTone.y+.5)*workshopModelTone.z;
 `);
}
const uniforms=new WeakMap(),originalMaterials=new WeakMap(),installed=new WeakSet();
export function setModelAppearance(root,value,{preview=false}={}){
 const appearance=normalizeModelAppearance(value);
 if(!root)return appearance;
 // Capture before attaching equipment; later slider updates cannot recolor attachments.
 if(!originalMaterials.has(root)){
  const materials=new Set();root.traverse(node=>{if(node.isMesh)for(const m of [node.material].flat())if(m)materials.add(m);});
  originalMaterials.set(root,materials);
 }
 for(const material of originalMaterials.get(root)){
  material.userData.workshopModelAppearance={...appearance};
  const uniform=uniforms.get(material);
  if(uniform)uniform.value=[appearance.hue*Math.PI/180,appearance.contrast,appearance.brightness];
  if(preview&&!installed.has(material)){
   const before=material.onBeforeCompile,cacheKey=material.customProgramCacheKey.bind(material),key=cacheKey();
   material.onBeforeCompile=function(shader,renderer){before.call(this,shader,renderer);patchModelAppearanceShader(shader,this);};
   material.customProgramCacheKey=()=>key+'|workshop-model-tone-v1';
   installed.add(material);material.needsUpdate=true;
  }
 }
 return appearance;
}
