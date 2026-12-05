import * as TSL from '../assets/vendor/three-webgpu/three.tsl.min.js';
import {live} from './combat-webgpu-nodes.mjs';
const {vec2,vec3,vec4,Fn,attribute,varyingProperty,property,cameraProjectionMatrix,instanceIndex,int}=TSL;
export const declarations=[{"kind":"uniform","type":"mat3","name":"combatView","count":0},{"kind":"uniform","type":"vec2","name":"anchor","count":0},{"kind":"uniform","type":"float","name":"zoom","count":0},{"kind":"varying","type":"vec2","name":"vUv","count":0},{"kind":"varying","type":"vec2","name":"vWorld","count":0}];
export function createStage(uniforms,varyings,image,array){
const sourceBary=attribute('position','vec3'),instanceId=int(instanceIndex);
const uv=TSL.uv(),position=attribute('position','vec3'),projectionMatrix=cameraProjectionMatrix,gl_Position=property('vec4');
const combatView=live(uniforms,'combatView','mat3');
const anchor=live(uniforms,'anchor','vec2');
const zoom=live(uniforms,'zoom','float');
const vUv=varyings.vUv??=(varyingProperty('vec2','vUv'));
const vWorld=varyings.vWorld??=(varyingProperty('vec2','vWorld'));
// Three.js Transpiler r180



const main = /*@__PURE__*/ Fn( () => {

	const p = vec2( combatView.mul( vec3( position.xy, 1. ) ).xy.sub( vec2( 0., position.z ) ) ).toVar();
	p.assign( anchor.add( p.sub( anchor ).mul( zoom ) ) );
	gl_Position.assign( projectionMatrix.mul( vec4( p, 0., 1. ) ) );
	vUv.assign( uv );
	vWorld.assign( position.xy );

	return gl_Position;

}, 'vec4' );

return main();
}
