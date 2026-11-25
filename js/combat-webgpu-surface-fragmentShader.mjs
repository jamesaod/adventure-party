import * as TSL from '../assets/vendor/three-webgpu/three.tsl.min.js';
import {live} from './combat-webgpu-nodes.mjs';
const {vec4,vec2,lessThan,any,greaterThan,If,float,clamp,sub,step,Fn,vec3,Break,color,Continue,dot,sqrt,max,pow,mul,normalize,mix,Loop,min,smoothstep,textureSize,div,dFdx,dFdy,select,Discard,greaterThanEqual,all,lessThanEqual,sin,add,depth,fwidth,exp,abs,cos,length,distance,reflect,attribute,varyingProperty,property,cameraProjectionMatrix,instanceIndex,int}=TSL;
export const declarations=[{"kind":"uniform","type":"sampler2D","name":"streamShoreMap","count":0},{"kind":"uniform","type":"vec3","name":"waterSun","count":0},{"kind":"uniform","type":"vec3","name":"waterSunColor","count":0},{"kind":"uniform","type":"vec3","name":"waterView","count":0},{"kind":"uniform","type":"vec2","name":"waterLight","count":0},{"kind":"uniform","type":"sampler2D","name":"corpseWaterlineMask","count":0},{"kind":"uniform","type":"vec3","name":"streamMotion","count":0},{"kind":"uniform","type":"sampler2D","name":"streamMap","count":0},{"kind":"uniform","type":"vec4","name":"streamBounds","count":0},{"kind":"uniform","type":"bool","name":"streamEnabled","count":0},{"kind":"uniform","type":"bool","name":"basinSurface","count":0},{"kind":"uniform","type":"vec2","name":"basinWeather","count":0},{"kind":"uniform","type":"int","name":"waterContactCount","count":0},{"kind":"uniform","type":"vec4","name":"waterContacts","count":64},{"kind":"uniform","type":"vec2","name":"waterContactAxes","count":64},{"kind":"uniform","type":"int","name":"puddleRingCount","count":0},{"kind":"uniform","type":"vec4","name":"puddleRings","count":96},{"kind":"uniform","type":"int","name":"emitterCount","count":0},{"kind":"uniform","type":"vec4","name":"emitterPosition","count":32},{"kind":"uniform","type":"vec4","name":"emitterColor","count":32},{"kind":"uniform","type":"vec4","name":"emitterShape","count":32},{"kind":"uniform","type":"vec4","name":"emitterBounds","count":32},{"kind":"uniform","type":"sampler2D","name":"emitterMask","count":0},{"kind":"uniform","type":"vec4","name":"lightWorld","count":0},{"kind":"uniform","type":"vec2","name":"snowTexel","count":0},{"kind":"uniform","type":"bool","name":"snowPresent","count":0},{"kind":"uniform","type":"bool","name":"snowSunShadow","count":0},{"kind":"uniform","type":"sampler2D","name":"snowAccumulation","count":0},{"kind":"uniform","type":"sampler2D","name":"snowFootprints","count":0},{"kind":"uniform","type":"vec4","name":"snowBounds","count":0},{"kind":"varying","type":"float","name":"vSnow","count":0},{"kind":"uniform","type":"bool","name":"useRoadNormal","count":0},{"kind":"uniform","type":"sampler2D","name":"roadNormal","count":0},{"kind":"uniform","type":"int","name":"scorchCount","count":0},{"kind":"uniform","type":"vec4","name":"scorchMarks","count":8},{"kind":"uniform","type":"vec2","name":"scorchEnds","count":8},{"kind":"uniform","type":"float","name":"scorchSquash","count":0},{"kind":"uniform","type":"vec2","name":"spriteSnowHeight","count":0},{"kind":"uniform","type":"bool","name":"spriteSnowOcclusion","count":0},{"kind":"uniform","type":"float","name":"spriteWaterDepth","count":0},{"kind":"uniform","type":"bool","name":"dynamicLighting","count":0},{"kind":"uniform","type":"bool","name":"spriteLighting","count":0},{"kind":"uniform","type":"float","name":"surfaceOpacity","count":0},{"kind":"uniform","type":"float","name":"spriteSaturation","count":0},{"kind":"uniform","type":"float","name":"spriteWetShade","count":0},{"kind":"uniform","type":"sampler2D","name":"artwork","count":0},{"kind":"uniform","type":"sampler2D","name":"lightMultiply","count":0},{"kind":"uniform","type":"sampler2D","name":"lightBoost","count":0},{"kind":"uniform","type":"sampler2D","name":"groundWearMap","count":0},{"kind":"uniform","type":"sampler2D","name":"groundWearSoil","count":0},{"kind":"uniform","type":"vec2","name":"groundWearScale","count":0},{"kind":"uniform","type":"float","name":"groundWearRelief","count":0},{"kind":"uniform","type":"bool","name":"groundArrow","count":0},{"kind":"uniform","type":"bool","name":"grassMaterial","count":0},{"kind":"uniform","type":"bool","name":"useFirLitter","count":0},{"kind":"uniform","type":"sampler2D","name":"firLitter","count":0},{"kind":"uniform","type":"vec4","name":"firLitterBounds","count":0},{"kind":"uniform","type":"bool","name":"useGroundScorch","count":0},{"kind":"uniform","type":"sampler2D","name":"groundScorchImage","count":0},{"kind":"uniform","type":"vec4","name":"groundScorchBounds","count":0},{"kind":"uniform","type":"bool","name":"useLightMap","count":0},{"kind":"uniform","type":"vec4","name":"lightBounds","count":0},{"kind":"varying","type":"vec3","name":"vLightPoint","count":0},{"kind":"varying","type":"vec3","name":"vLightNormal","count":0},{"kind":"varying","type":"vec3","name":"vTint","count":0},{"kind":"varying","type":"vec3","name":"vSunLoss","count":0},{"kind":"varying","type":"vec2","name":"vLightWorld","count":0},{"kind":"varying","type":"float","name":"vVisibility","count":0},{"kind":"varying","type":"vec3","name":"vSurfacePosition","count":0},{"kind":"varying","type":"vec2","name":"vUv","count":0},{"kind":"varying","type":"vec2","name":"vWorld","count":0},{"kind":"varying","type":"vec3","name":"vMultiply","count":0},{"kind":"varying","type":"vec3","name":"vBoost","count":0},{"kind":"varying","type":"vec3","name":"vAdd","count":0},{"kind":"uniform","type":"sampler2D","name":"snowShelter","count":0},{"kind":"uniform","type":"vec4","name":"snowShelterBounds","count":0}];
export function createStage(uniforms,varyings,image,array){
const sourceBary=attribute('position','vec3'),instanceId=int(instanceIndex);
const uv=TSL.uv(),position=attribute('position','vec3'),projectionMatrix=cameraProjectionMatrix,gl_FragColor=property('vec4');
const streamShoreMap=image('streamShoreMap');
const waterSun=live(uniforms,'waterSun','vec3');
const waterSunColor=live(uniforms,'waterSunColor','vec3');
const waterView=live(uniforms,'waterView','vec3');
const waterLight=live(uniforms,'waterLight','vec2');
const corpseWaterlineMask=image('corpseWaterlineMask');
const streamMotion=live(uniforms,'streamMotion','vec3');
const streamMap=image('streamMap');
const streamBounds=live(uniforms,'streamBounds','vec4');
const streamEnabled=live(uniforms,'streamEnabled','bool');
const basinSurface=live(uniforms,'basinSurface','bool');
const basinWeather=live(uniforms,'basinWeather','vec2');
const waterContactCount=live(uniforms,'waterContactCount','int');
const waterContacts=array('waterContacts','vec4',64);
const waterContactAxes=array('waterContactAxes','vec2',64);
const puddleRingCount=live(uniforms,'puddleRingCount','int');
const puddleRings=array('puddleRings','vec4',96);
const emitterCount=live(uniforms,'emitterCount','int');
const emitterPosition=array('emitterPosition','vec4',32);
const emitterColor=array('emitterColor','vec4',32);
const emitterShape=array('emitterShape','vec4',32);
const emitterBounds=array('emitterBounds','vec4',32);
const emitterMask=image('emitterMask');
const lightWorld=live(uniforms,'lightWorld','vec4');
const snowTexel=live(uniforms,'snowTexel','vec2');
const snowPresent=live(uniforms,'snowPresent','bool');
const snowSunShadow=live(uniforms,'snowSunShadow','bool');
const snowAccumulation=image('snowAccumulation');
const snowFootprints=image('snowFootprints');
const snowBounds=live(uniforms,'snowBounds','vec4');
const vSnow=varyings.vSnow??=(varyingProperty('float','vSnow'));
const useRoadNormal=live(uniforms,'useRoadNormal','bool');
const roadNormal=image('roadNormal');
const scorchCount=live(uniforms,'scorchCount','int');
const scorchMarks=array('scorchMarks','vec4',8);
const scorchEnds=array('scorchEnds','vec2',8);
const scorchSquash=live(uniforms,'scorchSquash','float');
const spriteSnowHeight=live(uniforms,'spriteSnowHeight','vec2');
const spriteSnowOcclusion=live(uniforms,'spriteSnowOcclusion','bool');
const spriteWaterDepth=live(uniforms,'spriteWaterDepth','float');
const dynamicLighting=live(uniforms,'dynamicLighting','bool');
const spriteLighting=live(uniforms,'spriteLighting','bool');
const surfaceOpacity=live(uniforms,'surfaceOpacity','float');
const spriteSaturation=live(uniforms,'spriteSaturation','float');
const spriteWetShade=live(uniforms,'spriteWetShade','float');
const artwork=image('artwork');
const lightMultiply=image('lightMultiply');
const lightBoost=image('lightBoost');
const groundWearMap=image('groundWearMap');
const groundWearSoil=image('groundWearSoil');
const groundWearScale=live(uniforms,'groundWearScale','vec2');
const groundWearRelief=live(uniforms,'groundWearRelief','float');
const groundArrow=live(uniforms,'groundArrow','bool');
const grassMaterial=live(uniforms,'grassMaterial','bool');
const useFirLitter=live(uniforms,'useFirLitter','bool');
const firLitter=image('firLitter');
const firLitterBounds=live(uniforms,'firLitterBounds','vec4');
const useGroundScorch=live(uniforms,'useGroundScorch','bool');
const groundScorchImage=image('groundScorchImage');
const groundScorchBounds=live(uniforms,'groundScorchBounds','vec4');
const useLightMap=live(uniforms,'useLightMap','bool');
const lightBounds=live(uniforms,'lightBounds','vec4');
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
// Three.js Transpiler r180



// authored metres per tactical x/y, origin metres

const emitterVisibility = /*@__PURE__*/ Fn( ( [ i, world, normal ] ) => {

	const bounds = vec4( emitterBounds.element( i ) ).toVar();

	// Sample just outside the solid face, avoiding self-shadow on its boundary.

	const p = vec2( world.add( normal.xz.div( lightWorld.xy ).mul( .025 ) ) ).toVar();
	const uv = vec2( p.sub( bounds.xy ).div( bounds.zw ) ).toVar();

	If( any( lessThan( uv, vec2( 0. ) ) ).or( any( greaterThan( uv, vec2( 1. ) ) ) ), () => {

		return 0.;

	} );

	const tile = vec2( vec2( float( i.mod( 8 ) ), float( i.div( 8 ) ) ) ).toVar();
	const atlasUv = vec2( tile.add( clamp( uv, vec2( .00196 ), vec2( .99804 ) ) ).div( vec2( 8., 4. ) ) ).toVar();
	atlasUv.y.assign( sub( 1., atlasUv.y ) );

	return step( .5, emitterMask.sample( atlasUv ).r );

}, 'float' );

const combatLight = /*@__PURE__*/ Fn( ( [ world, point, normal, relief, linearBase, radiance ] ) => {

	radiance.assign( vec3( 0. ) );

	Loop( { start: 0, end: 32 }, ( { i } ) => {

		If( i.greaterThanEqual( emitterCount ), () => {

			Break();

		} );

		const source = vec4( emitterPosition.element( i ) ).toVar(), shape = vec4( emitterShape.element( i ) ).toVar(), color = vec4( emitterColor.element( i ) ).toVar();

		If( color.a.lessThanEqual( 0. ), () => {

			Continue();

		} );

		If( source.w.lessThan( .5 ), () => {

			const delta = vec3( source.xyz.sub( point ) ).toVar();
			const distanceSquared = float( dot( delta, delta ) ).toVar();

			If( shape.x.lessThanEqual( 0. ).or( distanceSquared.greaterThanEqual( shape.x.mul( shape.x ) ) ), () => {

				Continue();

			} );

			const d = float( sqrt( distanceSquared ) ).toVar();
			const alignment = float( max( 0., dot( delta, normal ).div( max( .01, d ) ) ) ).toVar();

			If( alignment.lessThanEqual( 0. ).or( emitterVisibility( i, world, normal ).lessThan( .5 ) ), () => {

				Continue();

			} );

			const ratioSquared = float( distanceSquared.div( shape.x.mul( shape.x ) ) ).toVar();
			const cutoff = float( sub( 1., ratioSquared.mul( ratioSquared ) ) ).toVar();
			cutoff.mulAssign( cutoff );
			linearBase.addAssign( color.rgb.mul( color.a ).mul( alignment ).mul( cutoff ).div( mul( 3.14159265359, max( .01, pow( d, shape.y ) ) ) ) );

		} ).Else( () => {

			// Spell/fire coordinates originate in axial cells, but their visible
			// lighting uses Euclidean scene metres, not a hex-distance contour.

			const origin = vec2( vec2( source.x.add( source.y.mul( .5 ) ).mul( 64. ), source.y.mul( 31.5 ) ).mul( lightWorld.xy ).add( lightWorld.zw ) ).toVar();
			const delta = vec3( vec3( origin.x, source.z, origin.y ).sub( point ) ).toVar();
			const radius = float( shape.x.mul( 64. ).mul( lightWorld.x ) ).toVar();
			const radiusSafe = float( max( .01, radius ) ).toVar();
			const ratioSquared = float( dot( delta, delta ).div( radiusSafe.mul( radiusSafe ) ) ).toVar();

			If( ratioSquared.greaterThanEqual( 1. ), () => {

				Continue();

			} );

			If( emitterVisibility( i, world, normal ).lessThan( .5 ), () => {

				Continue();

			} );

			const falloff = float( sub( 1., ratioSquared ) ).toVar();
			falloff.mulAssign( falloff );
			const diffuse = float( mix( 1., max( 0., dot( normal, normalize( delta ) ) ), relief ) ).toVar();
			radiance.addAssign( color.rgb.mul( color.a ).mul( .18 ).mul( falloff ).mul( diffuse ) );

		} );

	} );

}, 'void' );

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

	const texel = vec4( artwork.sample( vUv ) ).toVar();
	const waterReflection = vec3( vec3( 0. ) ).toVar(), waterGlint = vec3( vec3( 0. ) ).toVar(), waterNormal = vec3( vec3( 0., 1., 0. ) ).toVar();
	const waterReflectMix = float( 0. ).toVar(), streamSurface = float( 0. ).toVar();
	const waterWorld = vec2( vWorld.div( groundWearScale ) ).toVar(), waterDx = vec2( dFdx( waterWorld ) ).toVar(), waterDy = vec2( dFdy( waterWorld ) ).toVar();

	If( groundArrow, () => {

		const metres = vec2( vWorld.div( vec2( 128. / 3., 128. / 3. * .568329 ) ) ).toVar();
		const channel = vec4( select( streamEnabled, streamMap.sample( metres.sub( streamBounds.xy ).div( streamBounds.zw ) ), vec4( 0. ) ) ).toVar();
		const depth = float( groundWearMap.sample( metres.div( 128. ).add( .5 ) ).g.mul( .1524 ) ).toVar();
		const water = float( max( 0., basinWeather.y.sub( .1524 ).add( depth ) ) ).toVar();

		If( channel.r.greaterThan( .001 ), () => {

			depth.assign( channel.r );
			water.assign( channel.g );

		} );

		If( water.greaterThan( .002 ).and( vSurfacePosition.z.div( 10. ).lessThan( water.sub( depth ) ) ), () => {

			Discard();

		} );

	} );

	If( groundArrow.and( snowPresent ), () => {

		const suv = vec2( vWorld.sub( snowBounds.xy ).div( snowBounds.zw ) ).toVar();

		If( all( greaterThanEqual( suv, vec2( 0. ) ) ).and( all( lessThanEqual( suv, vec2( 1. ) ) ) ), () => {

			const snowHeight = float( snowSurfaceHeight( suv ) ).toVar();

			If( snowHeight.greaterThan( vSurfacePosition.z.div( 10. ) ), () => {

				Discard();

			} );

		} );

	} );

	If( spriteWaterDepth.greaterThan( 0. ).and( spriteSnowHeight.x.add( vUv.y.mul( spriteSnowHeight.y ) ).lessThan( spriteWaterDepth ) ), () => {

		Discard();

	} );

	If( spriteSnowOcclusion.and( snowPresent ), () => {

		const uv = vec2( vLightWorld.sub( snowBounds.xy ).div( snowBounds.zw ) ).toVar();

		If( all( greaterThanEqual( uv, vec2( 0. ) ) ).and( all( lessThanEqual( uv, vec2( 1. ) ) ) ), () => {

			const h = float( snowSurfaceHeight( uv ) ).toVar();

			If( h.greaterThan( .0005 ).and( spriteSnowHeight.x.add( vUv.y.mul( spriteSnowHeight.y ) ).lessThan( h ) ), () => {

				Discard();

			} );

		} );

	} );

	If( vSnow.lessThan( 0. ), () => {

		texel.assign( vec4( 1. ) );

	} );

	// Scatter owns its grass/stone colors.

	If( grassMaterial.and( vSnow.greaterThanEqual( 0. ) ), () => {

		const broad = float( add( .5, mul( .5, sin( vWorld.x.mul( .009 ).add( sin( vWorld.y.mul( .012 ) ).mul( 1.7 ) ) ) ) ) ).toVar();
		const detail = float( add( .5, mul( .5, sin( vWorld.y.mul( .029 ).add( sin( vWorld.x.mul( .021 ) ) ) ) ) ) ).toVar();
		const variation = float( add( .79, mul( .18, broad ) ).add( mul( .07, detail ) ) ).toVar();
		texel.rgb.mulAssign( vec3( variation, variation, variation.mul( .94 ) ) );
		texel.rgb.assign( mix( texel.rgb, texel.rgb.mul( vec3( 1.12, .96, .78 ) ), smoothstep( .68, .94, broad ).mul( .42 ) ) );

	} );

	If( grassMaterial.and( vSnow.greaterThanEqual( 0. ) ).and( useRoadNormal ).and( dynamicLighting.not() ), () => {

		const n = vec3( roadNormal.sample( vUv ).xyz.mul( 2. ).sub( 1. ) ).toVar();
		texel.rgb.mulAssign( clamp( add( .96, mul( .10, n.x ) ).sub( mul( .08, n.y ) ).add( mul( .04, n.z ) ), .82, 1.12 ) );

	} );

	If( grassMaterial.and( vSnow.greaterThanEqual( 0. ) ), () => {

		const wearUv = vec2( vWorld.div( groundWearScale ).div( 128. ).add( .5 ) ).toVar();
		const basin = vec4( groundWearMap.sample( wearUv ) ).toVar();
		const wear = float( basin.r ).toVar();
		const channel = vec4( select( streamEnabled, streamMap.sample( vWorld.div( groundWearScale ).sub( streamBounds.xy ).div( streamBounds.zw ) ), vec4( 0. ) ) ).toVar();
		const bankWear = float( max( smoothstep( 0., .14, channel.r ), smoothstep( 0., .02, channel.g ) ) ).toVar();
		wear.assign( max( wear, bankWear ) );
		const soilUv = vec2( vec2( vWorld.x.div( groundWearScale.x ).div( 3. ).add( .5 ), sub( .5, vWorld.y.div( groundWearScale.y ).div( 3. ) ) ) ).toVar();
		const soil = vec3( groundWearSoil.sample( soilUv ).rgb ).toVar();
		const stepUv = vec2( div( 1., vec2( groundWearSoil.size() ) ) ).toVar();
		const lum = vec3( vec3( .2126, .7152, .0722 ) ).toVar();
		const dx = float( dot( groundWearSoil.sample( soilUv.add( vec2( stepUv.x, 0. ) ) ).rgb.sub( groundWearSoil.sample( soilUv.sub( vec2( stepUv.x, 0. ) ) ).rgb ), lum ) ).toVar();
		const dy = float( dot( groundWearSoil.sample( soilUv.add( vec2( 0., stepUv.y ) ) ).rgb.sub( groundWearSoil.sample( soilUv.sub( vec2( 0., stepUv.y ) ) ).rgb ), lum ) ).toVar();
		soil.mulAssign( clamp( add( 1., groundWearRelief.mul( dx.mul( .7 ).sub( dy.mul( .6 ) ) ) ), .65, 1.35 ) );

		If( basinSurface.and( vSnow.greaterThan( 0. ) ), () => {

			const depth = float( basin.g.mul( .1524 ) ).toVar(), wet = float( basinWeather.x ).toVar(), water = float( max( 0., basinWeather.y.sub( .1524 ).add( depth ) ) ).toVar();

			If( channel.r.greaterThan( .001 ), () => {

				depth.assign( channel.r );
				water.assign( channel.g );
				wet.assign( max( wet, bankWear ) );

			} );

			const slope = vec2( basin.ba.mul( 2. ).sub( 1. ) ).toVar();
			const relief = float( select( channel.r.greaterThan( .001 ), 1., clamp( add( 1., dot( slope, vec2( .65, - .55 ) ) ), .78, 1.18 ) ) ).toVar();
			soil.mulAssign( relief.mul( sub( 1., wet.mul( .36 ) ) ) );
			soil.assign( mix( soil, soil.mul( vec3( .84, .78, .66 ) ), smoothstep( .55, .95, wet ).mul( .25 ) ) );
			const edgeWidth = float( max( .0055, fwidth( water ).mul( .75 ) ) ).toVar();
			const pool = float( smoothstep( sub( .0065, edgeWidth ), add( .0065, edgeWidth ), water ).mul( smoothstep( 0., .002, water ) ) ).toVar();
			const puddle = vec3( mix( soil.mul( .65 ), vec3( .25, .29, .28 ), .38 ) ).toVar();
			soil.assign( mix( soil, puddle, pool ) );

			// Deep stream water obscures the soil; shallow edges retain their bed.

			If( channel.g.greaterThan( 0. ), () => {

				soil.assign( mix( soil, vec3( .075, .105, .115 ), pool.mul( sub( 1., exp( mul( - 2.6, max( 0., water ) ) ) ) ).mul( .9 ) ) );

			} );

			soil.addAssign( vec3( .035, .042, .045 ).mul( pool ) );

			// Small world-space wave slopes, filtered at distance. Reflection stays in
			// the existing floor pass; no scene capture or additional geometry.

			const waveStrength = float( streamMotion.z.mul( 0. ) ).toVar();
			const travel = float( streamMotion.x.mul( streamMotion.y ) ).toVar();
			const phaseA = float( channel.b.sub( travel ).mul( 9. ).add( sin( channel.a.mul( 5. ) ).mul( .7 ) ) ).toVar();
			const phaseB = float( channel.b.sub( travel.mul( .73 ) ).mul( 17. ).add( channel.a.mul( 7. ) ) ).toVar();

			If( channel.g.greaterThan( 0. ).and( streamMotion.y.greaterThan( 0. ) ).and( waveStrength.greaterThan( 0. ) ), () => {

				const flow = float( sin( phaseA ).mul( .6 ).div( add( 1., pow( fwidth( phaseA ), 2. ) ) ).add( sin( phaseB ).mul( .4 ).div( add( 1., pow( fwidth( phaseB ), 2. ) ) ) ) ).toVar();
				soil.addAssign( vec3( .027, .033, .036 ).mul( flow ).mul( waveStrength ).mul( smoothstep( .015, .25, channel.g ) ).mul( pool ) );

			} );

			// Two virtual foam sheets: angled patterns with independent vertical
			// oscillations. Depth confines their intersections to the wet bank.
			// Stored water/bed geometry is unchanged; both sheets share this pass.

			const shoreDistance = float( streamShoreMap.sample( waterWorld.sub( streamBounds.xy ).div( streamBounds.zw ) ).r ).toVar();
			const contactDistance = float( 1000. ).toVar();
			const corpseUv = vec2( waterWorld.div( 128. ).add( .5 ) ).toVar();

			If( all( greaterThanEqual( corpseUv, vec2( 0. ) ) ).and( all( lessThanEqual( corpseUv, vec2( 1. ) ) ) ), () => {

				const corpseDistance = float( corpseWaterlineMask.sample( corpseUv ).r.mul( .25 ) ).toVar();
				contactDistance.assign( corpseDistance );

				If( corpseDistance.lessThan( .20 ), () => {

					shoreDistance.assign( min( shoreDistance, corpseDistance.mul( 1.25 ) ) );

				} );

			} );

			const fringeTime = float( streamMotion.x.mul( max( .35, streamMotion.y ) ).mul( 2. ) ).toVar();
			const fringePoint = vec2( waterWorld ).toVar();
			const fringeA = float( dot( fringePoint, vec2( .94, .34 ) ) ).toVar();
			const fringeB = float( dot( fringePoint, vec2( .57, - .82 ) ) ).toVar();
			const fringeLevelA = float( add( .065, mul( .025, sin( fringeTime.mul( 1.13 ) ) ) ).add( mul( .014, sin( fringeA.mul( 1.7 ) ) ) ) ).toVar();
			const fringeLevelB = float( add( .12, mul( .035, sin( fringeTime.mul( .797 ).add( 2.1 ) ) ) ).add( mul( .016, sin( fringeB.mul( 1.3 ) ) ) ) ).toVar();
			const fringeAA = float( max( .006, fwidth( shoreDistance ) ) ).toVar();
			const fringeBandA = float( sub( 1., smoothstep( .012, add( .025, fringeAA ), abs( shoreDistance.sub( fringeLevelA ) ) ) ) ).toVar();
			const fringeBandB = float( sub( 1., smoothstep( .010, add( .024, fringeAA ), abs( shoreDistance.sub( fringeLevelB ) ) ) ) ).toVar();
			const fringePhaseA = float( fringeA.mul( 7. ).sub( travel.mul( .7 ) ).add( sin( fringeB.mul( 2.3 ) ) ) ).toVar();
			const fringePhaseB = float( fringeB.mul( 9. ).add( travel.mul( .43 ) ).add( sin( fringeA.mul( 1.9 ) ) ) ).toVar();
			const fringeBreakA = float( smoothstep( .18, .72, abs( sin( fringePhaseA ).mul( .65 ).add( sin( fringeA.mul( 2.1 ).add( 1. ) ).mul( .35 ) ) ) ) ).toVar();
			const fringeBreakB = float( smoothstep( .25, .76, abs( sin( fringePhaseB ).mul( .65 ).add( sin( fringeB.mul( 2.7 ) ).mul( .35 ) ) ) ) ).toVar();
			const fringeFilterA = float( div( 1., add( 1., pow( fwidth( fringePhaseA ), 2. ) ) ) ).toVar();
			const fringeFilterB = float( div( 1., add( 1., pow( fwidth( fringePhaseB ), 2. ) ) ) ).toVar();
			const fringeMask = float( max( step( .001, channel.g ), sub( 1., step( .3, contactDistance ) ) ).mul( pool ).mul( sub( 1., smoothstep( .20, .28, shoreDistance ) ) ) ).toVar();
			const fringe = float( clamp( fringeBandA.mul( fringeBreakA ).mul( fringeFilterA ).add( fringeBandB.mul( fringeBreakB ).mul( fringeFilterB ) ), 0., 1. ).mul( fringeMask ).mul( min( 1., streamMotion.z.mul( 2. ) ) ) ).toVar();

			// Foam receives ordinary scene lighting, never an emissive white outline.

			const contactFoam = float( sub( 1., smoothstep( .14, .20, contactDistance ) ) ).toVar();
			soil.assign( mix( soil, vec3( .48, .53, .50 ), fringe.mul( mix( .30, .48, contactFoam ) ) ) );

			// Differentiate the sine analytically, not its sampled height: adjacent
			// fragments retain smooth normals instead of sharing a stepped quad slope.

			const waveScreen = vec2( cos( phaseA ).mul( .006 ).mul( vec2( dFdx( phaseA ), dFdy( phaseA ) ) ).div( add( 1., pow( fwidth( phaseA ), 2. ) ) ).add( cos( phaseB ).mul( .003 ).mul( vec2( dFdx( phaseB ), dFdy( phaseB ) ) ).div( add( 1., pow( fwidth( phaseB ), 2. ) ) ) ).mul( waveStrength ) ).toVar();
			const determinant = float( waterDx.x.mul( waterDy.y ).sub( waterDx.y.mul( waterDy.x ) ) ).toVar();
			const waterSlope = vec2( select( abs( determinant ).greaterThan( .00000001 ), vec2( waveScreen.x.mul( waterDy.y ).sub( waveScreen.y.mul( waterDx.y ) ), waterDx.x.mul( waveScreen.y ).sub( waterDy.x.mul( waveScreen.x ) ) ).div( determinant ), vec2( 0. ) ) ).toVar();

			If( pool.greaterThan( 0. ), () => {

				Loop( { start: 0, end: 96 }, ( { i } ) => {

					If( i.greaterThanEqual( puddleRingCount ), () => {

						Break();

					} );

					const ring = vec4( puddleRings.element( i ) ).toVar();
					const delta = vec2( vWorld.sub( ring.xy ).div( groundWearScale ) ).toVar();
					const distance = float( length( delta ) ).toVar(), offset = float( distance.sub( ring.z ) ).toVar();
					const band = float( exp( pow( offset.div( .035 ), 2. ).negate() ) ).toVar();
					soil.addAssign( vec3( .09, .105, .11 ).mul( sub( 1., smoothstep( .008, .025, abs( offset ) ) ) ).mul( ring.w ).mul( pool ) );
					waterSlope.addAssign( delta.div( max( .001, distance ) ).mul( offset.negate().div( .035 ) ).mul( band ).mul( ring.w ).mul( .12 ) );

				} );

			} );

			If( channel.g.greaterThan( 0. ), () => {

				const normal = vec3( normalize( vec3( waterSlope.x.negate(), 1., waterSlope.y.negate() ) ) ).toVar();
				waterNormal.assign( normal );
				streamSurface.assign( pool );
				const facing = float( clamp( dot( normal, waterView ), 0., 1. ) ).toVar();
				const fresnel = float( add( .02, mul( .98, pow( sub( 1., facing ), 5. ) ) ) ).toVar();
				const reflected = vec3( reflect( waterView.negate(), normal ) ).toVar();
				const sky = vec3( mix( vec3( .34, .38, .40 ), vec3( .15, .25, .36 ), clamp( reflected.y, 0., 1. ) ) ).toVar();
				const warm = float( sub( 1., min( 1., waterSun.y.mul( 3. ) ) ) ).toVar();
				sky.assign( mix( sky, waterSunColor.mul( .34 ), warm.mul( waterLight.y ).mul( .35 ) ) );
				sky.mulAssign( clamp( waterLight.x, 0., 1.2 ) );
				const glint = float( pow( max( 0., dot( reflected, waterSun ) ), 96. ) ).toVar();
				const visibility = float( step( .1001, vVisibility ).mul( vVisibility ) ).toVar();
				const sunVisible = float( sub( 1., clamp( max( vSunLoss.r, max( vSunLoss.g, vSunLoss.b ) ).mul( 4. ), 0., 1. ) ) ).toVar();
				waterReflectMix.assign( pool.mul( mix( .10, .28, smoothstep( .02, .75, water ) ) ).mul( clamp( add( .5, fresnel.mul( 3. ) ), .5, 1. ) ) );
				waterReflection.assign( sky.mul( visibility ) );
				waterGlint.assign( waterSunColor.mul( glint ).mul( waterLight.y ).mul( sunVisible ).mul( .24 ).mul( visibility ).mul( pool ) );

			} );

		} );

		texel.rgb.assign( mix( texel.rgb, soil, wear ) );

	} );

	If( vSnow.lessThan( 0. ).and( snowPresent ), () => {

		const suv = vec2( vWorld.sub( snowBounds.xy ).div( snowBounds.zw ) ).toVar();
		const cover = float( snowAccumulation.sample( clamp( suv, 0., 1. ) ).g ).toVar();
		texel.a.mulAssign( sub( 1., smoothstep( .25, .85, cover ) ) );

	} );

	If( useFirLitter, () => {

		const uv = vec2( vWorld.sub( firLitterBounds.xy ).div( firLitterBounds.zw ) ).toVar();

		If( all( greaterThanEqual( uv, vec2( 0. ) ) ).and( all( lessThanEqual( uv, vec2( 1. ) ) ) ), () => {

			const litter = vec4( firLitter.sample( vec2( uv.x, sub( 1., uv.y ) ) ) ).toVar();

			// Ground litter cannot paint over stream or rain-filled basin water.

			const litterWater = float( 0. ).toVar();

			If( grassMaterial.and( vSnow.greaterThan( 0. ) ), () => {

				const depth = float( groundWearMap.sample( vWorld.div( groundWearScale ).div( 128. ).add( .5 ) ).g.mul( .1524 ) ).toVar();
				litterWater.assign( max( 0., basinWeather.y.sub( .1524 ).add( depth ) ) );

				If( streamEnabled, () => {

					const channel = vec4( streamMap.sample( vWorld.div( groundWearScale ).sub( streamBounds.xy ).div( streamBounds.zw ) ) ).toVar();

					If( channel.r.greaterThan( .001 ), () => {

						litterWater.assign( channel.g );

					} );

				} );

			} );

			const dryGround = float( sub( 1., smoothstep( 0., .002, litterWater ) ) ).toVar();
			texel.rgb.assign( mix( texel.rgb, litter.rgb, litter.a.mul( dryGround ) ) );

		} );

	} );

	If( useGroundScorch, () => {

		const uv = vec2( vWorld.sub( groundScorchBounds.xy ).div( groundScorchBounds.zw ) ).toVar();

		If( all( greaterThanEqual( uv, vec2( 0. ) ) ).and( all( lessThanEqual( uv, vec2( 1. ) ) ) ), () => {

			uv.y.assign( sub( 1., uv.y ) );
			const charred = vec4( groundScorchImage.sample( uv ) ).toVar();
			texel.rgb.assign( mix( texel.rgb, charred.rgb, charred.a ) );

		} );

	} );

	const scorch = float( 0. ).toVar();

	Loop( { start: 0, end: 8 }, ( { i } ) => {

		If( i.greaterThanEqual( scorchCount ), () => {

			Break();

		} );

		const mark = vec4( scorchMarks.element( i ) ).toVar();
		const local = vec2( vSurfacePosition.xy.sub( mark.xy ).div( vec2( 1., scorchSquash ) ) ).toVar(), span = vec2( scorchEnds.element( i ).sub( mark.xy ).div( vec2( 1., scorchSquash ) ) ).toVar();
		const spanLength = float( length( span ) ).toVar(), along = float( dot( local, span ).div( max( spanLength, .0001 ) ) ).toVar();

		// Feather inward: never carry a capsule beyond the affected hex boundary.

		const edge = float( smoothstep( 0., mark.z, min( along, spanLength.sub( along ) ) ) ).toVar();
		const amount = float( edge.mul( sub( 1., smoothstep( 23., 45., abs( vSurfacePosition.z.sub( 17. ) ) ) ) ).mul( .60 ) ).toVar();
		scorch.assign( max( scorch, amount ) );

	} );

	texel.rgb.assign( mix( texel.rgb, vec3( 16., 17., 18. ).div( 255. ), scorch ) );
	const snowUv = vec2( vWorld.sub( snowBounds.xy ).div( snowBounds.zw ) ).toVar();

	// R is the completed base, G is powder, B is the subsequent height layer.

	const snowMask = float( 0. ).toVar(), snowPowder = float( 0. ).toVar(), snowDepth = float( 0. ).toVar();
	const snowSlope = vec2( vec2( 0. ) ).toVar();
	const snowWater = float( 0. ).toVar();

	If( snowPresent.and( grassMaterial ).and( vSnow.greaterThan( 0. ) ), () => {

		const depth = float( groundWearMap.sample( vWorld.div( groundWearScale ).div( 128. ).add( .5 ) ).g.mul( .1524 ) ).toVar();
		snowWater.assign( max( 0., basinWeather.y.sub( .1524 ).add( depth ) ) );

		If( streamEnabled, () => {

			const channel = vec4( streamMap.sample( vWorld.div( groundWearScale ).sub( streamBounds.xy ).div( streamBounds.zw ) ) ).toVar();

			If( channel.r.greaterThan( .001 ), () => {

				snowWater.assign( channel.g );

			} );

		} );

	} );

	If( snowPresent.and( vSnow.greaterThan( 0. ) ).and( snowWater.lessThanEqual( 0. ) ), () => {

		const eligible = float( vSnow.mul( step( 0., snowUv.x ) ).mul( step( 0., snowUv.y ) ).mul( step( snowUv.x, 1. ) ).mul( step( snowUv.y, 1. ) ) ).toVar();
		const coats = vec3( snowAccumulation.sample( clamp( snowUv, 0., 1. ) ).rgb.mul( eligible ) ).toVar();
		snowDepth.assign( coats.b );
		const shelter = float( 1. ).toVar();

		// Retained coats already account for canopy interception.

		const thin = float( shelter.mul( .62 ).mul( smoothstep( 0.015, 0.34, coats.r ) ) ).toVar();

		// Powder targets total opacity, accounting for the thin coat already blended below.

		const powderTarget = float( shelter.mul( mix( .82, 1., smoothstep( 0., 1., snowDepth ) ) ) ).toVar();
		snowPowder.assign( clamp( powderTarget.sub( thin ).div( max( .0001, sub( 1., thin ) ) ), 0., 1. ).mul( smoothstep( 0.015, 0.34, coats.g.add( coats.b ) ) ) );
		const powderColor = vec3( mix( vec3( .902, .916, .930 ), vec3( .88, .92, .96 ), smoothstep( 0., 1., snowDepth ) ) ).toVar();
		texel.rgb.assign( mix( texel.rgb, vec3( .754, .775, .796 ), thin ) );
		texel.rgb.assign( mix( texel.rgb, powderColor, snowPowder ) );
		snowMask.assign( thin.add( sub( 1., thin ).mul( snowPowder ) ) );

		If( snowMask.greaterThan( 0. ), () => {

			snowSlope.assign( vec2( snowSurfaceHeight( snowUv.add( vec2( snowTexel.x, 0. ) ) ).sub( snowSurfaceHeight( snowUv.sub( vec2( snowTexel.x, 0. ) ) ) ), snowSurfaceHeight( snowUv.add( vec2( 0., snowTexel.y ) ) ).sub( snowSurfaceHeight( snowUv.sub( vec2( 0., snowTexel.y ) ) ) ) ) );
			texel.rgb.mulAssign( add( 1., clamp( dot( snowSlope, vec2( - .14, .10 ) ), - .10, .10 ).mul( snowPowder ) ) );

		} );

	} );

	If( snowSunShadow, () => {

		gl_FragColor.assign( vec4( vec3( .16, .34, .60 ).mul( snowAccumulation.sample( clamp( snowUv, 0., 1. ) ).r ), texel.a.mul( surfaceOpacity ) ) );

		return gl_FragColor;

	} );

	const m = vec3( vMultiply ).toVar(), b = vec3( vBoost ).toVar();

	If( useLightMap, () => {

		const lightUv = vec2( vWorld.sub( lightBounds.xy ).div( lightBounds.zw ) ).toVar();
		lightUv.y.assign( sub( 1., lightUv.y ) );
		m.mulAssign( lightMultiply.sample( lightUv ).rgb );
		b.assign( lightBoost.sample( lightUv ).rgb );

	} );

	const factor = vec3( m.div( max( vec3( .0001 ), vec3( 1. ).sub( b ) ) ) ).toVar(), radiance = vec3( vec3( 0. ) ).toVar();

	// Apply footprints after lighting so daylight tint does not turn them blue.

	const footprint = float( snowMask.mul( clamp( snowFootprints.sample( clamp( snowUv, 0., 1. ) ).r.mul( 0.4572 ).div( max( .001, snowPhysicalDepth4( snowAccumulation.sample( clamp( snowUv, 0., 1. ) ) ) ) ), 0., 1. ) ) ).toVar();
	const surfaceVisibility = float( vVisibility ).toVar();

	If( dynamicLighting, () => {

		const base = vec3( pow( max( vec3( .0001 ), factor ), vec3( 2.2 ) ) ).toVar();
		const ambientBase = vec3( base ).toVar();
		const surfaceNormal = vec3( normalize( vLightNormal ) ).toVar();

		If( useRoadNormal.and( vSnow.greaterThanEqual( 0. ) ), () => {

			const n = vec3( roadNormal.sample( vUv ).xyz.mul( 2. ).sub( 1. ) ).toVar();
			surfaceNormal.assign( normalize( vec3( n.x.mul( 1.3 ), n.z, n.y.negate().mul( 1.3 ) ) ) );

		} );

		If( snowMask.greaterThan( 0. ), () => {

			const snowNormal = vec3( normalize( vec3( snowSlope.x.negate().mul( 8. ), 1., snowSlope.y.negate().mul( 8. ) ) ) ).toVar();
			surfaceNormal.assign( normalize( mix( surfaceNormal, snowNormal, snowMask.mul( .95 ) ) ) );

		} );

		combatLight( vLightWorld, vLightPoint, surfaceNormal, select( useRoadNormal.or( snowMask.greaterThan( 0. ) ), 1., 0. ), base, radiance );

		// Water absorbs most diffuse light. Keep local source energy in directional
		// reflections rather than painting the entire stream with the fire color.

		If( streamSurface.greaterThan( 0. ), () => {

			base.assign( mix( base, ambientBase.add( base.sub( ambientBase ).mul( .18 ) ), streamSurface ) );
			radiance.mulAssign( sub( 1., streamSurface.mul( .88 ) ) );
			const localReflection = vec3( vec3( 0. ) ).toVar();

			Loop( { start: 0, end: 32 }, ( { i } ) => {

				If( i.greaterThanEqual( emitterCount ), () => {

					Break();

				} );

				const source = vec4( emitterPosition.element( i ) ).toVar(), shape = vec4( emitterShape.element( i ) ).toVar(), color = vec4( emitterColor.element( i ) ).toVar();

				If( color.a.lessThanEqual( 0. ), () => {

					Continue();

				} );

				const origin = vec3( source.xyz ).toVar();
				const radius = float( shape.x ).toVar();

				If( source.w.greaterThanEqual( .5 ), () => {

					const ground = vec2( vec2( source.x.add( source.y.mul( .5 ) ).mul( 64. ), source.y.mul( 31.5 ) ).mul( lightWorld.xy ).add( lightWorld.zw ) ).toVar();
					origin.assign( vec3( ground.x, source.z, ground.y ) );
					radius.mulAssign( mul( 64., lightWorld.x ) );

				} );

				const delta = vec3( origin.sub( vLightPoint ) ).toVar();
				const distanceSquared = float( dot( delta, delta ) ).toVar();

				If( radius.lessThanEqual( 0. ).or( distanceSquared.greaterThanEqual( radius.mul( radius ) ) ).or( delta.y.lessThanEqual( 0. ) ), () => {

					Continue();

				} );

				If( emitterVisibility( i, vLightWorld, vec3( 0., 1., 0. ) ).lessThan( .5 ), () => {

					Continue();

				} );

				const distance = float( max( .01, sqrt( distanceSquared ) ) ).toVar(), ratio = float( distanceSquared.div( radius.mul( radius ) ) ).toVar();
				const strength = float( color.a ).toVar();

				If( source.w.lessThan( .5 ), () => {

					strength.mulAssign( pow( sub( 1., ratio.mul( ratio ) ), 2. ).div( mul( 3.14159265, max( .01, pow( distance, shape.y ) ) ) ) );

				} ).Else( () => {

					strength.mulAssign( mul( .18, pow( sub( 1., ratio ), 2. ) ) );

				} );

				const halfDirection = vec3( normalize( delta.div( distance ).add( waterView ) ) ).toVar();
				const alignment = float( max( 0., dot( waterNormal, halfDirection ) ) ).toVar();
				const highlight = float( pow( alignment, 24. ).mul( .55 ).add( pow( alignment, 64. ).mul( 1.35 ) ) ).toVar();
				localReflection.addAssign( color.rgb.mul( strength ).mul( highlight ) );

			} );

			waterGlint.addAssign( min( vec3( .8 ), localReflection ).mul( streamSurface ).mul( step( .1001, vVisibility ) ).mul( vVisibility ) );

		} );

		// Light offsets distance fading at the fragment, avoiding a second
		// per-hex torch/spell relief layer. Hidden surfaces remain concealed.

		If( vVisibility.greaterThan( .1001 ), () => {

			surfaceVisibility.assign( min( 1., vVisibility.add( dot( pow( max( vec3( 0. ), base.sub( ambientBase ) ), vec3( 1. / 2.2 ) ).add( radiance ), vec3( .2126, .7152, .0722 ) ) ) ) );

		} );

		// Baked sprites reflect local spell/fire energy through the same linear-to-display
		// conversion as physical lights; adding it after conversion made units too dark.

		If( spriteLighting, () => {

			base.addAssign( radiance );
			radiance.assign( vec3( 0. ) );

		} );

		factor.assign( pow( max( vec3( .01 ), base ), vec3( 1. / 2.2 ) ) );

	} );

	If( any( greaterThan( vSunLoss, vec3( 0. ) ) ), () => {

		factor.assign( pow( max( vec3( .01 ), pow( max( factor, vec3( .0001 ) ), vec3( 2.2 ) ).sub( vSunLoss ) ), vec3( 1. / 2.2 ) ) );

	} );

	radiance.mulAssign( step( .1001, vVisibility ) );
	const lit = vec3( factor.mul( surfaceVisibility ) ).toVar();

	If( spriteLighting, () => {

		const brightness = float( clamp( dot( lit.add( radiance ), vec3( .2126, .7152, .0722 ) ), .02, 1. ) ).toVar();
		const ink = vec3( mix( vec3( dot( texel.rgb, vec3( .2126, .7152, .0722 ) ) ), texel.rgb, spriteSaturation ) ).toVar();
		gl_FragColor.assign( vec4( ink.mul( brightness ).mul( spriteWetShade ), texel.a.mul( surfaceOpacity ) ) );

	} ).Else( () => {

		const surfaceColor = vec3( clamp( texel.rgb.mul( lit ).mul( vTint ).add( vAdd ).add( radiance ), 0., 1. ) ).toVar();
		surfaceColor.assign( clamp( mix( surfaceColor, waterReflection, waterReflectMix ).add( waterGlint ), 0., 1. ) );
		const trailShadow = vec3( surfaceColor.mul( vec3( .62, .77, .93 ) ) ).toVar();
		gl_FragColor.assign( vec4( mix( surfaceColor, trailShadow, footprint.mul( .85 ) ), texel.a.mul( surfaceOpacity ) ) );

	} );

	return gl_FragColor;

}, 'vec4' );

return main();
}
