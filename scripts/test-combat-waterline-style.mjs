import assert from 'node:assert/strict';
import * as T from '../assets/vendor/three/three.module.min.js';
import {installUnitSnowOcclusion,bindUnitSnowOcclusion} from '../js/combat-unit-snow-occlusion.mjs';
const m=new T.MeshStandardMaterial();installUnitSnowOcclusion(m);const shader={uniforms:{},vertexShader:T.ShaderLib.standard.vertexShader,fragmentShader:T.ShaderLib.standard.fragmentShader};m.onBeforeCompile(shader);
bindUnitSnowOcclusion(m,null,new T.Matrix4(),1,true,.5,null,0,2);assert.equal(shader.uniforms.unitWaterlinePixels.value,2,'One display pixel at 2x target');
bindUnitSnowOcclusion(m,null,new T.Matrix4(),1,true,0);assert.equal(shader.uniforms.unitWaterlinePixels.value,0,'Shared material resets for living/dry actors');
assert(shader.fragmentShader.includes('.6*exp(-1.8*unitSubmergedDepth)'));assert(shader.fragmentShader.includes('gl_FragColor.rgb*=1.-.5*waterline;'));assert(!shader.fragmentShader.includes('vec3(.48,.53,.50)'));
const coverage=(x,w)=>Math.max(0,Math.min(1,w/2+.5-Math.abs(x)))-Math.max(0,Math.min(1,-w/2+.5-Math.abs(x)));
for(const width of [.5,1,1.5]){let area=0;for(let x=-3;x<3;x+=.001)area+=coverage(x,width)*.001;assert(Math.abs(area-width)<.002,'Antialiased coverage retains requested width');}
console.log('PASS waterline screen-pixel coverage, shared-material reset and 40% initial submersion');
