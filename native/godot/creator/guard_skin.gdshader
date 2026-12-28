shader_type spatial;
render_mode cull_disabled;
// Bind-space coordinates keep surface detail still when skinning the face.
uniform vec3 skin_color : source_color;
uniform vec3 brow_color : source_color;
uniform vec4 lip_color : source_color = vec4(0.);
uniform bool wearing_bob = true;
varying vec3 rest;
void vertex(){rest=vec3(UV2,COLOR.a*130.-30.);}
float seed(vec2 p){
    vec3 h=fract(p.xyx*vec3(.1031,.103,.0973));
    h+=dot(h,h.yzx+33.33);
    return fract((h.x+h.y)*h.z);
}
float noise2(vec2 p){
    vec2 i=floor(p),t=fract(p);
    t=t*t*(3.-2.*t);
    return mix(mix(seed(i),seed(i+vec2(1,0)),t.x),mix(seed(i+vec2(0,1)),seed(i+vec2(1)),t.x),t.y)-.5;
}
float fall(vec2 q){return exp(-dot(q,q));}
float stripe(float x,float w){return exp(-x*x/(w*w));}
void fragment(){
    vec2 p=vec2(abs(rest.x),rest.y);
    float f=smoothstep(17.,57.,rest.z);
    vec2 uv=rest.xy+rest.z*vec2(.35,.13);
    float micro=noise2(uv*3.3);
    float fine=noise2(uv*.92);
    float mottling=noise2(uv*.18)+.5*noise2(uv*.41);
    vec3 skin=mix(vec3(.904,.565,.391),vec3(.718,.415,.296),smoothstep(-145.,-84.,p.y));
    // Neutral cheek planes. No applied blush.
    skin*=skin_color/vec3(.92,.571,.371);
    skin*=1.+.092*mottling+.066*micro+.054*fine;
    // Sparse pigmentation breaks the even surface without cheek blush.
    vec2 jitter=vec2(seed(floor(uv*.37)+5.),seed(floor(uv*.37)-3.));
    float speck=1.-smoothstep(.06,.26,length(fract(uv*.37)-.27-.46*jitter));
    float freckles=step(.878,seed(floor(uv*.37)))*speck*fall((p-vec2(28.,-27.))/vec2(32.,22.));
    skin*=1.-.19*f*freckles*(1.-smoothstep(.7,1.8,fwidth(uv.x)+fwidth(uv.y)));
    vec2 eye=p-vec2(31.7,.4);
    float outer=fall((eye-vec2(12.,1.))/vec2(8.,5.));
    float socket=fall((eye-vec2(0.,4.))/vec2(23.,12.));
    float upper=eye.y-(5.62-.020*eye.x*eye.x);
    float lower=eye.y+4.9-.013*eye.x*eye.x;
    float arc=stripe(eye.x,16.);
    float lid=stripe(upper,1.89)*arc;
    float crease=stripe(upper-3.15,.86)*arc;
    float under=stripe(lower,1.93)*arc;
    float bag=stripe(lower+4.,2.6)*stripe(eye.x+4.,12.);
    skin*=1.-f*(socket*.346+bag*.217+.19*fall((p-vec2(13.,-12.))/vec2(5.,15.)));
    skin=mix(skin,vec3(.026,.012,.009),clamp(lid*1.41+crease*.42+under*.77+outer*.60,0.,1.)*f);
    float u=clamp((p.x-11.)/43.,0.,1.);
    float curve=11.7+4.74*sin(u*2.96)-2.*u;
    float width=.61+3.44*pow(1.-u,.76);
    float hair=noise2(vec2(p.x*2.1-p.y*(.77+u),p.y*.29));
    float brow=(1.-smoothstep(.34,1.32,abs(p.y-curve+hair*1.25)/width))*smoothstep(9.,14.,p.x)*(1.-smoothstep(49.,54.,p.x));
    skin=mix(skin,brow_color*.58*(1.+hair*.65),brow*f*.976);
    float nostril=fall((p-vec2(8.25,-37.42))/vec2(3.41,1.79));
    float alar=fall((p-vec2(14.1,-36.))/vec2(1.8,4.));
    float philtrum=fall((p-vec2(0.,-49.))/vec2(3.,6.));
    skin*=1.-f*(.98*nostril+.205*alar+.097*philtrum);
    float fold=fall(vec2((p.x-17.+(p.y+38.)*.48)/3.2,(p.y+46.)/9.));
    skin*=1.-.07*fold*f;
    float tip=fall((p-vec2(0.,-31.))/vec2(7.6,5.1));
    float wing=fall((p-vec2(11.,-34.))/vec2(4.5,3.2));
    float bridge=fall((p-vec2(9.,-20.))/vec2(4.4,13.));
    skin*=1.+(.063*tip+.10*wing-.10*bridge)*f;
    skin*=1.-f*.13*fall((p-vec2(6.,-40.))/vec2(11.,3.4));
    // A single vermilion border drawn across the three continuous materials.
    float x=p.x;
    float seam=-62.8+.00375*x*x-.45*stripe(x,4.5);
    float h=p.y-seam;
    float top=6.25+1.04*stripe(x-5.,4.6)-.0073*x*x;
    float bottom=8.55-.010*x*x;
    float end=1.-smoothstep(22.7,27.6,x);
    float lip=(1.-smoothstep(-2.3,1.9,max(h-top,(-h-bottom)*.76)+fine*.53))*end*f;
    vec3 pigment=mix(vec3(.535,.161,.152),vec3(.389,.093,.088),smoothstep(-2.,3.,h));
    pigment=mix(pigment,lip_color.rgb*mix(1.,.73,smoothstep(-2.,3.,h)),lip_color.a);
    pigment*=1.+.075*noise2(vec2(x*1.48,h*.21))+.055*micro;
    skin=mix(skin,pigment*mix(vec3(.49),vec3(1.),sqrt(clamp(skin_color.r,0.,1.))),.827*lip);
    skin*=1.-f*(.50*stripe(h,.75)*end+.344*fall(vec2((x-25.)/3.5,(h-.3)/2.1))+.103*fall(vec2(x/14.,(h+10.)/2.8)));
    float pores=1.-smoothstep(.18,.63,fwidth(uv.x)+fwidth(uv.y));
    float relief=(micro*.011+fine*.008)*pores;
    vec3 dx=dFdx(VERTEX), dy=dFdy(VERTEX);
    vec3 tangent=cross(dy,NORMAL), bitangent=cross(NORMAL,dx);
    float det=dot(dx,tangent);
    vec3 grad=(tangent*dFdx(relief)+bitangent*dFdy(relief))*sign(det);
    NORMAL=normalize(NORMAL-grad*.001/max(abs(det),1e-8));
    // Warm orbital half-tones and reflected light at the lower lid.
    float hollow=fall((eye-vec2(-3.,-6.))/vec2(18.,5.7));
    skin*=1.-f*hollow*vec3(.146,.254,.282);
    skin+=f*skin_color*.068*stripe(lower+.92,.58)*arc;
    float corner=fall((eye-vec2(11.,-2.))/vec2(6.,3.7));
    skin*=1.-f*.36*corner;
    float occlusion=wearing_bob ? pow(max(COLOR.r,.45),1.57) : 1.;
    float neck=1.-smoothstep(-148.,-104.,rest.y);
    ALBEDO=mix(skin*occlusion,skin_color*vec3(.944,.907,.887),neck);
    // Tint reflected light in the shadow of the nose and mouth, scaled to the selected complexion.
    float scatter=fall((p-vec2(0.,-39.))/vec2(16.,5.5))+.38*fall((p-vec2(0.,-73.))/vec2(23.,7.));
    ALBEDO*=1.+vec3(.098,.064,.048)*scatter*f;

    float t_zone=fall((p-vec2(0.,-17.))/vec2(14.,32.));
    ROUGHNESS=.625+.085*micro+.042*fine-.108*lip-.083*t_zone*f;
    ROUGHNESS=mix(ROUGHNESS,.69,neck);
    SPECULAR=mix(.19+.085*lip,.27,neck);
}

