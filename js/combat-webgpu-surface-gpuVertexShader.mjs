import * as TSL from '../assets/vendor/three-webgpu/three.tsl.min.js';
import {live} from './combat-webgpu-nodes.mjs';
const {min,max,sub,Fn,smoothstep,clamp,mul,vec2,textureSize,div,lessThan,any,greaterThan,If,vec3,ivec2,vec4,float,select,mix,greaterThanEqual,all,lessThanEqual,attribute,varyingProperty,property,cameraProjectionMatrix,instanceIndex,int}=TSL;
export const declarations=[{"kind":"uniform","type":"sampler2D","name":"corpseWaterlineMask","count":0},{"kind":"uniform","type":"vec3","name":"streamMotion","count":0},{"kind":"uniform","type":"sampler2D","name":"streamMap","count":0},{"kind":"uniform","type":"vec4","name":"streamBounds","count":0},{"kind":"uniform","type":"bool","name":"streamEnabled","count":0},{"kind":"uniform","type":"bool","name":"basinSurface","count":0},{"kind":"uniform","type":"sampler2D","name":"groundWearMap","count":0},{"kind":"uniform","type":"vec2","name":"groundWearScale","count":0},{"kind":"uniform","type":"vec2","name":"basinWeather","count":0},{"kind":"uniform","type":"bool","name":"snowPresent","count":0},{"kind":"uniform","type":"bool","name":"snowDisplaced","count":0},{"kind":"uniform","type":"sampler2D","name":"snowAccumulation","count":0},{"kind":"uniform","type":"sampler2D","name":"snowFootprints","count":0},{"kind":"uniform","type":"vec4","name":"snowBounds","count":0},{"kind":"uniform","type":"vec2","name":"snowTexel","count":0},{"kind":"attribute","type":"float","name":"surfaceSnow","count":0},{"kind":"varying","type":"float","name":"vSnow","count":0},{"kind":"attribute","type":"vec3","name":"lightPoint","count":0},{"kind":"attribute","type":"vec3","name":"lightNormal","count":0},{"kind":"attribute","type":"vec3","name":"surfaceTint","count":0},{"kind":"attribute","type":"vec2","name":"lightSampleWorld","count":0},{"kind":"attribute","type":"float","name":"surfaceVisibility","count":0},{"kind":"attribute","type":"vec3","name":"surfaceSunLoss","count":0},{"kind":"attribute","type":"vec3","name":"surfaceMultiply","count":0},{"kind":"attribute","type":"vec3","name":"surfaceBoost","count":0},{"kind":"attribute","type":"vec3","name":"surfaceAdd","count":0},{"kind":"uniform","type":"bool","name":"screenSpace","count":0},{"kind":"uniform","type":"mat3","name":"combatView","count":0},{"kind":"uniform","type":"vec2","name":"anchor","count":0},{"kind":"uniform","type":"float","name":"zoom","count":0},{"kind":"varying","type":"vec3","name":"vLightPoint","count":0},{"kind":"varying","type":"vec3","name":"vLightNormal","count":0},{"kind":"varying","type":"vec3","name":"vTint","count":0},{"kind":"varying","type":"vec3","name":"vSunLoss","count":0},{"kind":"varying","type":"vec2","name":"vLightWorld","count":0},{"kind":"varying","type":"float","name":"vVisibility","count":0},{"kind":"varying","type":"vec3","name":"vSurfacePosition","count":0},{"kind":"varying","type":"vec2","name":"vUv","count":0},{"kind":"varying","type":"vec2","name":"vWorld","count":0},{"kind":"varying","type":"vec3","name":"vMultiply","count":0},{"kind":"varying","type":"vec3","name":"vBoost","count":0},{"kind":"varying","type":"vec3","name":"vAdd","count":0},{"kind":"uniform","type":"sampler2D","name":"snowShelter","count":0},{"kind":"uniform","type":"vec4","name":"snowShelterBounds","count":0},{"kind":"uniform","type":"sampler2D","name":"surfaceSource","count":0}];
export function createStage(uniforms,varyings,image,array){
const sourceBary=attribute('position','vec3'),instanceId=int(instanceIndex);
const uv=TSL.uv(),position=attribute('position','vec3'),projectionMatrix=cameraProjectionMatrix,gl_Position=property('vec4');
const corpseWaterlineMask=image('corpseWaterlineMask');
const streamMotion=live(uniforms,'streamMotion','vec3');
const streamMap=image('streamMap');
const streamBounds=live(uniforms,'streamBounds','vec4');
const streamEnabled=live(uniforms,'streamEnabled','bool');
const basinSurface=live(uniforms,'basinSurface','bool');
const groundWearMap=image('groundWearMap');
const groundWearScale=live(uniforms,'groundWearScale','vec2');
const basinWeather=live(uniforms,'basinWeather','vec2');
const snowPresent=live(uniforms,'snowPresent','bool');
const snowDisplaced=live(uniforms,'snowDisplaced','bool');
const snowAccumulation=image('snowAccumulation');
const snowFootprints=image('snowFootprints');
const snowBounds=live(uniforms,'snowBounds','vec4');
const snowTexel=live(uniforms,'snowTexel','vec2');
const surfaceSnow=attribute('surfaceSnow','float');
const vSnow=varyings.vSnow??=(varyingProperty('float','vSnow'));
const lightPoint=attribute('lightPoint','vec3');
const lightNormal=attribute('lightNormal','vec3');
const surfaceTint=attribute('surfaceTint','vec3');
const lightSampleWorld=attribute('lightSampleWorld','vec2');
const surfaceVisibility=attribute('surfaceVisibility','float');
const surfaceSunLoss=attribute('surfaceSunLoss','vec3');
const surfaceMultiply=attribute('surfaceMultiply','vec3');
const surfaceBoost=attribute('surfaceBoost','vec3');
const surfaceAdd=attribute('surfaceAdd','vec3');
const screenSpace=live(uniforms,'screenSpace','bool');
const combatView=live(uniforms,'combatView','mat3');
const anchor=live(uniforms,'anchor','vec2');
const zoom=live(uniforms,'zoom','float');
const vLightPoint=varyings.vLightPoint??=(varyingProperty('vec3','vLightPoint'));
const vLightNormal=varyings.vLightNormal??=(varyingProperty('vec3','vLightNormal'));
const vTint=varyings.vTint??=(varyingProperty('vec3','vTint'));
const vSunLoss=varyings.vSunLoss??=(varyingProperty('vec3','vSunLoss'));
const vLightWorld=varyings.vLightWorld??=(varyingProperty('vec2','vLightWorld'));
const vVisibility=varyings.vVisibility??=(varyingProperty('float','vVisibility'));
const vSurfacePosition=varyings.vSurfacePosition??=(varyingProperty('vec3','vSurfacePosition'));
const vUv=varyings.vUv??=(varyingProperty('vec2','vUv'));
const vWorld=varyings.vWorld??=(varyingProperty('vec2','vWorld'));
const vMultiply=varyings.vMultiply??=(varyingProperty('vec3','vMultiply'));
const vBoost=varyings.vBoost??=(varyingProperty('vec3','vBoost'));
const vAdd=varyings.vAdd??=(varyingProperty('vec3','vAdd'));
const snowShelter=image('snowShelter');
const snowShelterBounds=live(uniforms,'snowShelterBounds','vec4');
const surfaceSource=image('surfaceSource');
// Three.js Transpiler r180



// Green stores the outside rim of the combined cut silhouette. Never raise
// an occupied cut, and never create a bank where there is no ground snow.

const snowDeformedHeight = /*@__PURE__*/ Fn( ( [ base, cutRim ] ) => {

	return min( 0.4572, max( 0., min( base, 0.4572 ).sub( cutRim.r.mul( 0.4572 ) ) ).add( min( base, cutRim.g.mul( 0.4572 ) ).mul( .16 ).mul( sub( 1., cutRim.r ) ) ) );

}, 'float' );

const snowPhysicalDepth3 = /*@__PURE__*/ Fn( ( [ coats ] ) => {

	return min( 0.4572, mul( 0.15239999999999998, smoothstep( .015, .34, coats.r ).add( smoothstep( .015, .34, coats.g ) ).add( clamp( coats.b, 0., 1. ) ) ) );

}, 'float' );

const snowPhysicalDepth4 = /*@__PURE__*/ Fn( ( [ coats ] ) => {

	return min( 0.4572, snowPhysicalDepth3( coats.rgb ).add( coats.a.mul( 0.4572 ) ) );

}, 'float' );

// A one-texel bevel prevents hard melt masks from becoming needle-like walls.
// Filter physical heights, never the coat coverage thresholds.

const snowSampleDepth = (coats,uv)=>{

	const d = vec2( div( 1., vec2( coats.size() ) ) ).toVar();

	return snowPhysicalDepth4( coats.sample( uv ) ).mul( .5 ).add( snowPhysicalDepth4( coats.sample( uv.add( vec2( d.x, 0. ) ) ) ).add( snowPhysicalDepth4( coats.sample( uv.sub( vec2( d.x, 0. ) ) ) ) ).add( snowPhysicalDepth4( coats.sample( uv.add( vec2( 0., d.y ) ) ) ) ).add( snowPhysicalDepth4( coats.sample( uv.sub( vec2( 0., d.y ) ) ) ) ).mul( .125 ) );

};

const firSnowExposure = /*@__PURE__*/ Fn( ( [ world ] ) => {

	const uv = vec2( world.sub( snowShelterBounds.xy ).div( snowShelterBounds.zw ) ).toVar();

	If( any( lessThan( uv, vec2( 0. ) ) ).or( any( greaterThan( uv, vec2( 1. ) ) ) ), () => {

		return 1.;

	} );

	return snowShelter.sample( uv ).r;

}, 'float' );

const snowSurfaceHeight = /*@__PURE__*/ Fn( ( [ uv ] ) => {

	return snowDeformedHeight( snowSampleDepth( snowAccumulation, uv ), snowFootprints.sample( uv ).rg );

}, 'float' );

const main = /*@__PURE__*/ Fn( () => {

	const bary = vec3( sourceBary ).toVar();
	const sourceSlot = ivec2( ivec2( instanceId.mod( 16 ).mul( 16 ), instanceId.div( 16 ) ) ).toVar();
	const pa = vec4( surfaceSource.load(sourceSlot) ).toVar(), pb = vec4( surfaceSource.load(sourceSlot.add( ivec2( 3, 0 ) )) ).toVar(), pc = vec4( surfaceSource.load(sourceSlot.add( ivec2( 6, 0 ) )) ).toVar();
	const ta = vec4( surfaceSource.load(sourceSlot.add( ivec2( 1, 0 ) )) ).toVar(), tb = vec4( surfaceSource.load(sourceSlot.add( ivec2( 4, 0 ) )) ).toVar(), tc = vec4( surfaceSource.load(sourceSlot.add( ivec2( 7, 0 ) )) ).toVar();
	const la = vec4( surfaceSource.load(sourceSlot.add( ivec2( 2, 0 ) )) ).toVar(), lb = vec4( surfaceSource.load(sourceSlot.add( ivec2( 5, 0 ) )) ).toVar(), lc = vec4( surfaceSource.load(sourceSlot.add( ivec2( 8, 0 ) )) ).toVar();
	const position = vec3( pa.xyz.mul( bary.x ).add( pb.xyz.mul( bary.y ) ).add( pc.xyz.mul( bary.z ) ) ).toVar();
	const tex = vec4( ta.mul( bary.x ).add( tb.mul( bary.y ) ).add( tc.mul( bary.z ) ) ).toVar();
	const uv = vec2( tex.xy ).toVar(), lightSampleWorld = vec2( tex.zw ).toVar();
	const lightPoint = vec3( la.xyz.mul( bary.x ).add( lb.xyz.mul( bary.y ) ).add( lc.xyz.mul( bary.z ) ) ).toVar();
	const surfaceSnow = float( pa.w ).toVar(), surfaceVisibility = float( la.w ).toVar();
	const lightNormal = vec3( surfaceSource.load(sourceSlot.add( ivec2( 9, 0 ) )).xyz ).toVar();
	const surfaceTint = vec3( surfaceSource.load(sourceSlot.add( ivec2( 10, 0 ) )).xyz ).toVar();
	const surfaceSunLoss = vec3( surfaceSource.load(sourceSlot.add( ivec2( 11, 0 ) )).xyz ).toVar();
	const surfaceMultiply = vec3( surfaceSource.load(sourceSlot.add( ivec2( 12, 0 ) )).xyz ).toVar();
	const surfaceBoost = vec3( surfaceSource.load(sourceSlot.add( ivec2( 13, 0 ) )).xyz ).toVar();
	const surfaceAdd = vec3( surfaceSource.load(sourceSlot.add( ivec2( 14, 0 ) )).xyz ).toVar();
	const snowLift = float( 0. ).toVar(), surfaceWater = float( 0. ).toVar();
	const basinDepth = float( select( basinSurface.and( surfaceSnow.greaterThan( 0. ) ), groundWearMap.sample( position.xy.div( groundWearScale ).div( 128. ).add( .5 ) ).g.mul( .1524 ), 0. ) ).toVar();
	const basinDrop = float( basinDepth.sub( max( 0., basinWeather.y.sub( .1524 ).add( basinDepth ) ) ).mul( 10. ) ).toVar();
	surfaceWater.assign( select( basinSurface, max( 0., basinWeather.y.sub( .1524 ).add( basinDepth ) ), 0. ) );

	If( basinSurface.and( surfaceSnow.greaterThan( 0. ) ).and( streamEnabled ), () => {

		const channel = vec4( streamMap.sample( position.xy.div( groundWearScale ).sub( streamBounds.xy ).div( streamBounds.zw ) ) ).toVar();

		If( channel.r.greaterThan( .001 ), () => {

			surfaceWater.assign( channel.g );

		} );

		const bankWear = float( max( smoothstep( 0., .14, channel.r ), smoothstep( 0., .02, channel.g ) ) ).toVar();
		basinDrop.assign( mix( basinDrop, channel.r.sub( channel.g ).mul( 10. ), bankWear ) );

	} );

	If( snowDisplaced.and( surfaceSnow.greaterThan( 0. ) ).and( surfaceWater.lessThanEqual( 0. ) ), () => {

		const suv = vec2( position.xy.sub( snowBounds.xy ).div( snowBounds.zw ) ).toVar();

		If( all( greaterThanEqual( suv, vec2( 0. ) ) ).and( all( lessThanEqual( suv, vec2( 1. ) ) ) ), () => {

			snowLift.assign( snowSurfaceHeight( suv ).mul( 10.000000 ) );

		} );

	} );

	const screen = vec2( combatView.mul( vec3( position.xy, 1. ) ).xy.sub( vec2( 0., position.z.add( snowLift ).sub( basinDrop ) ) ) ).toVar();
	screen.assign( anchor.add( screen.sub( anchor ).mul( zoom ) ) );
	gl_Position.assign( projectionMatrix.mul( vec4( select( screenSpace, position.xy, screen ), 0., 1. ) ) );
	vSnow.assign( surfaceSnow );
	vSurfacePosition.assign( vec3( position.xy, position.z.add( snowLift ).sub( basinDrop ) ) );
	vSunLoss.assign( surfaceSunLoss );
	vLightPoint.assign( lightPoint );
	vLightNormal.assign( lightNormal );
	vLightWorld.assign( lightSampleWorld );
	vVisibility.assign( surfaceVisibility );
	vTint.assign( surfaceTint );
	vUv.assign( uv );
	vWorld.assign( position.xy );
	vMultiply.assign( surfaceMultiply );
	vBoost.assign( surfaceBoost );
	vAdd.assign( surfaceAdd );

	return gl_Position;

}, 'vec4' );

return main();
}
