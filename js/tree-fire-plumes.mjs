import * as T from '../assets/vendor/three/three.module.min.js';

// Smoke rises from branches; embers shed across the crown with cycle-varying paths.
export function createBranchPlumes(scene,anchors,smokeAtlas,trees){
 const group=new T.Group();scene.add(group);
 const spriteScale={value:1},windDirection={value:new T.Vector2(1,0)},clock={value:0},wind={value:1.2},density={value:1},intensity={value:1};
 function layer(ember){
  const copies=ember?12:8,quad=new T.PlaneGeometry(1,1),geo=new T.InstancedBufferGeometry();
  geo.index=quad.index;geo.attributes=quad.attributes;
  const positions=[],seeds=[],targets=[];
  if(ember){
   for(const tree of trees){
    const points=tree.crownSamples.length?tree.crownSamples:tree.samples.filter(p=>p.y>7);
    for(let i=0;i<144;i++){
     const a=points[Math.floor(Math.random()*points.length)],b=points[Math.floor(Math.random()*points.length)];
     positions.push(a.x,a.y,a.z);targets.push(b.x,b.y,b.z);seeds.push(Math.random(),Math.random());
    }
   }
  }else anchors.forEach((p,i)=>{for(let j=0;j<copies;j++){positions.push(p.x,p.y,p.z);targets.push(p.x,p.y,p.z);seeds.push(((i*73+j*37)%997)/997,j/copies);}});
  geo.setAttribute('target',new T.InstancedBufferAttribute(new Float32Array(targets),3));
  geo.setAttribute('anchor',new T.InstancedBufferAttribute(new Float32Array(positions),3));
  // WGSL reserves target; the alias shares the original buffer without an upload.
  geo.setAttribute('plumeTarget',geo.getAttribute('target'));
  geo.setAttribute('seed',new T.InstancedBufferAttribute(new Float32Array(seeds),2));geo.instanceCount=seeds.length/2;
  const material=new T.ShaderMaterial({transparent:true,depthWrite:false,blending:ember?T.AdditiveBlending:T.NormalBlending,
   uniforms:{spriteScale,windDirection,clock,wind,density,intensity,atlas:{value:smokeAtlas},ember:{value:+ember}},
   vertexShader:`attribute vec3 anchor,target;attribute vec2 seed;uniform float clock,wind,ember,spriteScale;uniform vec2 windDirection;varying vec2 vUv;varying float age,rnd,groundFade;
   float hash(float n){return fract(sin(n)*43758.5453);}
   void main(){
    vUv=uv;rnd=seed.x;float lifetime=mix(11.,5.,ember)+seed.x*3.;age=fract(clock/lifetime+seed.y+seed.x);
    float t=age*lifetime;vec3 p=anchor;
    if(ember>.5){
     // Change origin and flutter only at respawn, while alpha is zero.
     float cycle=floor(clock/lifetime+seed.y+seed.x);
     float r=hash(seed.x*957.+cycle*17.);
     p=mix(anchor,target,hash(seed.x*371.+cycle*31.));
     p.x+=(sin(t*(1.2+r)+r*6.28)-sin(r*6.28))*.45;
     p.z+=(cos(t*(.9+r)+r*9.)-cos(r*9.))*.55;
     p.y-=(.9+r*.9)*t;
     p.xz+=windDirection*wind*(.12+seed.x*.06)*t;
    }else{
     p.y+=t*1.65;
     float drift=max(0.,t-1.2);
     p.xz+=windDirection*wind*.16*drift*drift;
    }
    groundFade=smoothstep(0.,.6,p.y);
    p.y=max(.04,p.y);
    p.z+=sin(t*1.1+seed.x*40.)*min(t*.17,1.3)*mix(1.,.15,ember);
    p.x+=sin(t*1.5+seed.x*25.)*min(t*.1,.65)*mix(1.,.15,ember);
    float size=mix(1.2+t*.65,.12+seed.x*.16,ember);
    vec4 view=modelViewMatrix*vec4(p,1.);view.xy+=position.xy*size*spriteScale;gl_Position=projectionMatrix*view;
   }`,
   fragmentShader:`uniform sampler2D atlas;uniform float clock,density,intensity,ember;varying vec2 vUv;varying float age,rnd,groundFade;
   vec4 frame(float f){vec2 cell=vec2(mod(f,4.),3.-floor(f/4.));return texture2D(atlas,(cell+clamp(vUv,.008,.992))/4.);}
   void main(){
    float fade=smoothstep(0.,.08,age)*(1.-smoothstep(.55,1.,age));
    if(ember>.5){float r=length(vUv-.5);float glow=exp(-r*r*22.)*(1.-smoothstep(.35,.5,r));
     float flicker=.65+.35*sin(clock*13.+rnd*60.);
     gl_FragColor=vec4(mix(vec3(1.,.18,.015),vec3(1.,.85,.3),exp(-r*r*90.)),glow*fade*flicker*intensity*groundFade);return;}
    float f=mod(clock*3.+rnd*16.,16.);vec4 c=mix(frame(floor(f)),frame(mod(floor(f)+1.,16.)),fract(f));
    float a=1.-exp(-c.a*fade*density*.65);if(a<.003)discard;
    vec3 color=mix(vec3(.09,.075,.065),vec3(.23,.24,.25),age)*(.65+c.r*.5);
    gl_FragColor=vec4(color,a);
   }`});
  material.userData.combatTreeFire='plume';
  const mesh=new T.Mesh(geo,material);mesh.frustumCulled=false;group.add(mesh);return mesh;
 }
 const smoke=layer(false),embers=layer(true);
 return {group,smoke,embers,update(options){spriteScale.value=options.scale||1;windDirection.value.copy(options.windDirection);clock.value=options.time;wind.value=options.wind;density.value=options.density;intensity.value=options.intensity;
  group.visible=options.mode==='library'&&options.onBranches;
  smoke.visible=options.smoke&&options.density>0;embers.visible=options.embers;
 }};
}
