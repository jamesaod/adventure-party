import * as TSL from '../assets/vendor/three-webgpu/three.tsl.min.js';
import {live} from './combat-webgpu-nodes.mjs';
const {vec2,lessThan,any,greaterThan,If,Fn,vec3,Loop,float,smoothstep,max,length,div,min,mix,mul,exp,dFdx,dFdy,abs,vec4,sub,step,Break,Discard,clamp,select,attribute,varyingProperty,property,cameraProjectionMatrix,instanceIndex,int}=TSL;
export const declarations=[{"kind":"uniform","type":"bool","name":"bedShadowEnabled","count":0},{"kind":"uniform","type":"sampler2D","name":"bedShadowMap","count":0},{"kind":"uniform","type":"vec4","name":"bedShadowBounds","count":0},{"kind":"uniform","type":"vec4","name":"bedShadowLight","count":0},{"kind":"uniform","type":"mat3","name":"bedShadowInverse","count":0},{"kind":"uniform","type":"mat3","name":"bedShadowView","count":0},{"kind":"uniform","type":"vec2","name":"bedShadowScale","count":0},{"kind":"uniform","type":"bool","name":"ambientContact","count":0},{"kind":"uniform","type":"sampler2D","name":"contactReceiver","count":0},{"kind":"uniform","type":"vec4","name":"contactBounds","count":0},{"kind":"uniform","type":"vec2","name":"contactScale","count":0},{"kind":"uniform","type":"vec2","name":"contactSolar","count":0},{"kind":"uniform","type":"int","name":"contactFillCount","count":0},{"kind":"uniform","type":"vec4","name":"contactFillPosition","count":32},{"kind":"uniform","type":"float","name":"contactFillRange","count":32},{"kind":"uniform","type":"sampler2D","name":"snowShelter","count":0},{"kind":"uniform","type":"vec4","name":"snowShelterBounds","count":0},{"kind":"uniform","type":"sampler2D","name":"artwork","count":0},{"kind":"uniform","type":"sampler2D","name":"snowAccumulation","count":0},{"kind":"uniform","type":"vec4","name":"snowBounds","count":0},{"kind":"uniform","type":"bool","name":"snowSunShadow","count":0},{"kind":"uniform","type":"bool","name":"snowPresent","count":0},{"kind":"uniform","type":"float","name":"surfaceOpacity","count":0},{"kind":"varying","type":"vec2","name":"vUv","count":0},{"kind":"varying","type":"vec2","name":"vWorld","count":0}];
export function createStage(uniforms,varyings,image,array){
const sourceBary=attribute('position','vec3'),instanceId=int(instanceIndex);
const uv=TSL.uv(),position=attribute('position','vec3'),projectionMatrix=cameraProjectionMatrix,gl_FragColor=property('vec4');
const bedShadowEnabled=live(uniforms,'bedShadowEnabled','bool');
const bedShadowMap=image('bedShadowMap');
const bedShadowBounds=live(uniforms,'bedShadowBounds','vec4');
const bedShadowLight=live(uniforms,'bedShadowLight','vec4');
const bedShadowInverse=live(uniforms,'bedShadowInverse','mat3');
const bedShadowView=live(uniforms,'bedShadowView','mat3');
const bedShadowScale=live(uniforms,'bedShadowScale','vec2');
const ambientContact=live(uniforms,'ambientContact','bool');
const contactReceiver=image('contactReceiver');
const contactBounds=live(uniforms,'contactBounds','vec4');
const contactScale=live(uniforms,'contactScale','vec2');
const contactSolar=live(uniforms,'contactSolar','vec2');
const contactFillCount=live(uniforms,'contactFillCount','int');
const contactFillPosition=array('contactFillPosition','vec4',32);
const contactFillRange=array('contactFillRange','float',32);
const snowShelter=image('snowShelter');
const snowShelterBounds=live(uniforms,'snowShelterBounds','vec4');
const artwork=image('artwork');
const snowAccumulation=image('snowAccumulation');
const snowBounds=live(uniforms,'snowBounds','vec4');
const snowSunShadow=live(uniforms,'snowSunShadow','bool');
const snowPresent=live(uniforms,'snowPresent','bool');
const surfaceOpacity=live(uniforms,'surfaceOpacity','float');
const vUv=varyings.vUv??=(varyingProperty('vec2','vUv'));
const vWorld=varyings.vWorld??=(varyingProperty('vec2','vWorld'));
// Three.js Transpiler r180



const bedChannel = /*@__PURE__*/ Fn( ( [ world ] ) => {

	const uv = vec2( world.div( vec2( 42.666666667, 24.248704 ) ).sub( bedShadowBounds.xy ).div( bedShadowBounds.zw ) ).toVar();

	If( any( lessThan( uv, vec2( 0. ) ) ).or( any( greaterThan( uv, vec2( 1. ) ) ) ), () => {

		return vec2( 0. );

	} );

	return bedShadowMap.sample( uv ).rg;

}, 'vec2' );

const bedShadowReceiver = /*@__PURE__*/ Fn( ( [ base ] ) => {

	If( bedShadowEnabled.not(), () => {

		return vec3( base, 1. );

	} );

	const channel = vec2( bedChannel( base ) ).toVar();

	If( channel.y.lessThanEqual( .001 ), () => {

		return vec3( base, 1. );

	} );

	const bed = vec2( base ).toVar();

	// Fixed small inverse-projection solve; no per-frame CPU terrain sampling.

	Loop( { start: 0, end: 3 }, ( { i } ) => {

		bed.assign( base.add( bedShadowInverse.mul( vec3( 0., channel.x.negate().mul( 10. ), 0. ) ).xy ) );
		channel.assign( bedChannel( bed ) );

	} );

	const wet = float( smoothstep( .001, .015, channel.y ) ).toVar();

	If( wet.lessThanEqual( 0. ), () => {

		return vec3( base, 1. );

	} );

	const physical = vec2( bed.div( bedShadowScale ) ).toVar();
	const slope = property( "vec2" ).toVar();

	If( bedShadowLight.w.lessThan( .5 ), () => {

		slope.assign( bedShadowLight.xz.div( max( .001, bedShadowLight.y ) ) );
		slope.mulAssign( min( 1., div( 6., max( .001, length( slope ) ) ) ) );

	} ).Else( () => {

		slope.assign( bedShadowLight.xz.sub( physical ).div( max( .05, bedShadowLight.y.add( channel.x ) ) ) );

	} );

	const planePoint = vec2( bed.add( slope.mul( channel.x ).mul( bedShadowScale ) ) ).toVar();

	return vec3( mix( base, planePoint, wet ), mix( 1., exp( mul( - 2.6, channel.y ) ), wet ) );

}, 'vec3' );

const bedShadowUv = /*@__PURE__*/ Fn( ( [ base, uv, shifted ] ) => {

	const dx = vec2( dFdx( base ) ).toVar(), dy = vec2( dFdy( base ) ).toVar(), delta = vec2( shifted.sub( base ) ).toVar();
	const det = float( dx.x.mul( dy.y ).sub( dx.y.mul( dy.x ) ) ).toVar();

	If( abs( det ).lessThan( .000001 ), () => {

		return uv;

	} );

	return uv.add( dFdx( uv ).mul( delta.x.mul( dy.y ).sub( delta.y.mul( dy.x ) ) ).div( det ) ).add( dFdy( uv ).mul( dx.x.mul( delta.y ).sub( dx.y.mul( delta.x ) ) ).div( det ) );

}, 'vec2' );

const firAmbientShare = /*@__PURE__*/ Fn( ( [ world ] ) => {

	const point = vec2( world.div( contactScale ) ).toVar(), uv = vec2( point.sub( contactBounds.xy ).div( contactBounds.zw ) ).toVar();

	If( any( lessThan( uv, vec2( 0. ) ) ).or( any( greaterThan( uv, vec2( 1. ) ) ) ), () => {

		return 0.;

	} );

	const receiver = vec4( contactReceiver.sample( vec2( uv.x, sub( 1., uv.y ) ) ) ).toVar();

	If( receiver.a.lessThan( .5 ), () => {

		return 0.;

	} );

	const outdoor = float( step( .5, receiver.r ) ).toVar(), ambient = float( receiver.g.mul( 20. ).mul( mix( 1., contactSolar.y, outdoor ) ) ).toVar();
	const total = float( ambient.add( mul( 12., contactSolar.x ).mul( outdoor ) ) ).toVar();

	Loop( { start: 0, end: 32 }, ( { i } ) => {

		If( i.greaterThanEqual( contactFillCount ), () => {

			Break();

		} );

		const falloff = float( max( 0., sub( 1., length( point.sub( contactFillPosition.element( i ).xz ) ).div( max( .01, contactFillRange.element( i ) ) ) ) ) ).toVar();
		total.addAssign( contactFillPosition.element( i ).w.mul( falloff ).mul( falloff ) );

	} );

	return ambient.div( max( .0001, total ) );

}, 'float' );

const firSnowExposure = /*@__PURE__*/ Fn( ( [ world ] ) => {

	const uv = vec2( world.sub( snowShelterBounds.xy ).div( snowShelterBounds.zw ) ).toVar();

	If( any( lessThan( uv, vec2( 0. ) ) ).or( any( greaterThan( uv, vec2( 1. ) ) ) ), () => {

		return 1.;

	} );

	return snowShelter.sample( uv ).r;

}, 'float' );

const main = /*@__PURE__*/ Fn( () => {

	const bed = vec3( bedShadowReceiver( vWorld ) ).toVar();
	const shadowUv = vec2( bedShadowUv( vWorld, vUv, bed.xy ) ).toVar();

	If( any( lessThan( shadowUv, vec2( 0. ) ) ).or( any( greaterThan( shadowUv, vec2( 1. ) ) ) ), () => {

		Discard();

	} );

	const alpha = float( artwork.sample( shadowUv ).a.mul( surfaceOpacity ).mul( bed.z ) ).toVar();

	If( alpha.lessThan( .001 ), () => {

		Discard();

	} );

	If( ambientContact, () => {

		alpha.mulAssign( firAmbientShare( vWorld ) );

	} );

	const color = vec3( vec3( 0. ) ).toVar();

	If( snowSunShadow.or( ambientContact ).and( snowPresent ), () => {

		const uv = vec2( vWorld.sub( snowBounds.xy ).div( snowBounds.zw ) ).toVar();
		const inside = float( step( 0., uv.x ).mul( step( 0., uv.y ) ).mul( step( uv.x, 1. ) ).mul( step( uv.y, 1. ) ) ).toVar();
		const cover = float( snowAccumulation.sample( clamp( uv, 0., 1. ) ).r.mul( inside ) ).toVar();
		color.assign( select( ambientContact, vec3( .08, .14, .24 ), vec3( .16, .34, .60 ) ).mul( cover ) );

	} );

	gl_FragColor.assign( vec4( color, alpha ) );

	return gl_FragColor;

}, 'vec4' );

return main();
}
