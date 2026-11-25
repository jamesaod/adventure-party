import assert from 'node:assert/strict';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {prepareCorpseSnow,advanceCorpseSnow,meltCorpseSnow,resetCorpseSnow} from '../js/combat-corpse-snow.mjs?v=natural-ac1';
const group=new THREE.Group(),mat=new THREE.MeshStandardMaterial();group.add(new THREE.Mesh(new THREE.BoxGeometry(1,.2,2),mat));
const entity={x:2,y:3,alive:false},start=performance.now(),amount=prepareCorpseSnow(group,entity);
console.log('Exposure bake on box:',(performance.now()-start).toFixed(2),'ms (not a production model benchmark)');
const mask=group.children[0].geometry.attributes.corpseSnowExposure;assert(Math.max(...mask.array)===1);assert(Math.min(...mask.array)===0);
advanceCorpseSnow(new Map(),.5);assert.equal(amount.value,0);
advanceCorpseSnow(new Map([['2,3',{}]]),15);assert.equal(amount.value,.5);
meltCorpseSnow(['9,9'],1);assert.equal(amount.value,.5);meltCorpseSnow(['2,3'],.5);assert.equal(amount.value,.25);
resetCorpseSnow();assert.equal(amount.value,0);entity.alive=true;advanceCorpseSnow(new Map([['2,3',{}]]),1);assert.equal(amount.value,0);
console.log('PASS slope exposure, outdoor eligibility, gradual accumulation, local melting, clear and resurrection');

const {corpseSnowOutline,corpseSnowTint,CORPSE_SNOW_SHADOW}=await import('../js/combat-corpse-snow.mjs?v=natural-ac1');
assert.deepEqual(corpseSnowOutline(0),[.012,.015,.018]);
const full=corpseSnowOutline(4),half=corpseSnowOutline(2);
for(let i=0;i<3;i++){assert(Math.abs(full[i]-corpseSnowTint(4)[i]*CORPSE_SNOW_SHADOW[i])<1e-12);assert(half[i]>.018&&half[i]<full[i]);}
assert(full[2]>full[1]&&full[1]>full[0]);
assert.deepEqual(corpseSnowOutline(4,[0,0,0]),[0,0,0]);
const shell=group.children.find(o=>o.userData.corpseSnowShell),shader={uniforms:{},vertexShader:THREE.ShaderLib.standard.vertexShader,fragmentShader:THREE.ShaderLib.standard.fragmentShader};
shell.material.onBeforeCompile(shader);
assert(shader.fragmentShader.includes('inverseTransformDirection(geometryNormal,viewMatrix)'));
assert(shader.fragmentShader.includes('vec3(.62,.77,.93)'));
console.log('PASS snow-blue corpse outline coverage, dark lighting and slope shader integration');
