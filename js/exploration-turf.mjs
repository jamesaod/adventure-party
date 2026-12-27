import * as T from '../assets/vendor/three/three.module.min.js';

const meadowGLSL=`
uniform sampler2D meadowNoise, turfGain;
vec3 meadowTint(vec2 p){
 float n=texture2D(meadowNoise,p/128.+.5).r;
 return vec3(1.)+.35*((1.-smoothstep(.24,.52,n))*vec3(-.68,-.17,.85)+smoothstep(.48,.76,n)*vec3(.60,.08,-.24));
}
float cellNoise(vec2 c){
 float n=mod(dot(c,vec2(127.,311.)),4093.);
 return mod(n*n+7.*n+23.,4093.)/4093.;
}
float variation(vec2 p){
 vec2 c=floor(p),f=smoothstep(vec2(0.),vec2(1.),fract(p));
 return mix(mix(cellNoise(c),cellNoise(c+vec2(1.,0.)),f.x),mix(cellNoise(c+vec2(0.,1.)),cellNoise(c+1.),f.x),f.y);
}`;

// Supplement the indoor hemisphere only on outdoor turf. Keep painted
// ambient control over the sky contribution and preserve local lights.
function daylight(shader,blades=false){
 shader.fragmentShader=shader.fragmentShader.replace('#include <lights_fragment_end>',`
  vec3 grassUp=mat3(viewMatrix)*vec3(0.,1.,0.);
  vec3 grassN=${blades?'normalize(mix(normal,grassUp,.84))':'normal'};
  vec3 grassSun=mat3(viewMatrix)*normalize(vec3(-.45,.85,.32));
  reflectedLight.indirectDiffuse+=diffuseColor.rgb*vec3(.53,.65,.40);
  reflectedLight.directDiffuse+=diffuseColor.rgb*vec3(1.13,1.05,.48)*max(0.,dot(grassN,grassSun));
  #include <lights_fragment_end>
 `);
}

export async function loadTurf(loader,resources){
 const [map,normalMap,roughnessMap,height,aoMap,noise,bytes]=await Promise.all([
  ...['albedo','normal','roughness','height','ao'].map(k=>loader.loadAsync('/assets/uniform_grass/'+k+'.png')),
  loader.loadAsync(window.combatMeadow),Uint8Array.from(atob(window.combatGain),c=>c.charCodeAt(0)).buffer
 ]);
 const data=new Float32Array(bytes);
 if(data.length!==4096)throw Error('Invalid combat grass brightness lookup');
 const gain=new T.DataTexture(Uint8Array.from(data,v=>Math.round(v*127.5)),64,64,T.RedFormat);
 gain.minFilter=gain.magFilter=T.LinearFilter;gain.needsUpdate=true;
 map.colorSpace=T.SRGBColorSpace;
 for(const t of [map,normalMap,roughnessMap,height,aoMap,noise,gain]){
  t.flipY=false;resources.push(t);
  if(t!==noise)t.wrapS=t.wrapT=T.RepeatWrapping;
  if(t!==gain)t.anisotropy=4;
 }
 const material=new T.MeshStandardMaterial({map,normalMap,normalScale:new T.Vector2(1.3,1.3),roughnessMap,aoMap,aoMapIntensity:.7});
 material.userData.meadow=true;
 const uniforms={meadowNoise:{value:noise},turfGain:{value:gain},turfHeight:{value:height},turfColor:{value:map}};
 material.onBeforeCompile=shader=>{
  daylight(shader);
  Object.assign(shader.uniforms,uniforms);
  shader.vertexShader='varying vec3 meadowPoint;\n'+shader.vertexShader.replace('#include <uv_vertex>',`#include <uv_vertex>
   vec4 pGrass=vec4(position,1.);
   #ifdef USE_INSTANCING
    pGrass=instanceMatrix*pGrass;
   #endif
   meadowPoint=(modelMatrix*pGrass).xyz;
   vNormalMapUv=meadowPoint.xz/3.;
  `);
  shader.fragmentShader=meadowGLSL+'uniform sampler2D turfHeight; varying vec3 meadowPoint;\n'+shader.fragmentShader
   .replace('#include <map_fragment>',`
    vec2 grassUV=meadowPoint.xz/3.;
    vec3 eyeGrass=normalize(cameraPosition-meadowPoint);
    grassUV-=eyeGrass.xz/max(abs(eyeGrass.y),.25)*(texture2D(turfHeight,grassUV).r-.5)*.00875*2./3.;
    vec3 turfRGB=mix(texture2D(map,grassUV).rgb,texture2D(map,grassUV*.55+vec2(7.3,13.7)).rgb,.59*variation(grassUV*10./16.));
    vec2 broadUV=grassUV*10./46.;
    float broad=.65*variation(broadUV)+.35*variation(broadUV*.3+vec2(11.7,4.2));
    diffuseColor.rgb*=turfRGB*(1.+.12*(2.*broad-1.))*texture2D(turfGain,grassUV).r*2.*meadowTint(meadowPoint.xz*.5);
   `)
   .replace('#include <roughnessmap_fragment>','float roughnessFactor=mix(.66,1.,texture2D(roughnessMap,grassUV).r);')
   .replace('#include <normal_fragment_maps>',`
    vec2 bladeXY=texture2D(normalMap,grassUV).rg*2.-1.;
    normal=normalize(tbn*vec3(bladeXY*normalScale,sqrt(max(.001,1.-dot(bladeXY,bladeXY)))));
   `)
   .replace('#include <aomap_fragment>','reflectedLight.indirectDiffuse*=mix(1.,texture2D(aoMap,grassUV).r,.7);');
 };
 material.turfUniforms=uniforms;
 return material;
}

export function tintBlades(shader,uniforms){
 daylight(shader,true);
 Object.assign(shader.uniforms,uniforms);
 shader.vertexShader=meadowGLSL+'uniform sampler2D turfColor;\n'+shader.vertexShader.replace('#include <color_vertex>',`
  vec2 root=instanceMatrix[3].xz*.5;
  vColor.rgb=color.rgb*textureLod(turfColor,root/3.,6.).rgb*textureLod(turfGain,root/3.,0.).r*2.*meadowTint(root);
 `);
}
