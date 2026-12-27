shader_type canvas_item;
uniform float cloud_scale=12.192;
uniform float coverage=0.5;
uniform float cloud_opacity=1.0;
uniform float cloud_sharpness=0.85;
uniform vec2 weather_origin=vec2(0.0);
uniform vec3 sun_direction=vec3(0.0,1.0,0.0);
float hash_value(vec2 p){
 uvec2 q=uvec2(ivec2(p));uint n=q.x*2246822519u ^ q.y*3266489917u;
 n=(n^(n>>16u))*2146121005u;n=(n^(n>>15u))*2221713035u;n=n^(n>>16u);
 return float(n)/4294967295.0;
}
float noise_value(vec2 p){
 vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
 return mix(mix(hash_value(i),hash_value(i+vec2(1,0)),f.x),mix(hash_value(i+vec2(0,1)),hash_value(i+vec2(1,1)),f.x),f.y);
}
float fractal(vec2 p){
 float sum=0.0,weight=0.516129;
 mat2 rotation=mat2(vec2(0.8,-0.6),vec2(0.6,0.8));
 for(int i=0;i<5;i++){sum+=noise_value(p)*weight;p=rotation*p*2.03+vec2(17.1,9.2);weight*=0.5;}
 return sum;
}
void fragment(){
 // Thin cloud layer at the existing cloud base. World-space, independent of camera/hexes.
 vec2 ground=(UV-0.5)*256.0+weather_origin;
 vec2 layer=ground+sun_direction.xz*24.0/max(sun_direction.y,0.12);
 float n=fractal(layer/cloud_scale+vec2(31.7,19.3));
 float threshold=mix(0.85,0.15,coverage);
 float width=mix(0.35,0.002,cloud_sharpness*cloud_sharpness);
 float cloud=smoothstep(threshold-width*0.5,threshold+width*0.5,n);
 if(coverage<=0.0)cloud=0.0;
 if(coverage>=1.0)cloud=1.0;
 float transmission=1.0-cloud*cloud_opacity;
 COLOR=vec4(vec3(transmission),1.0);
}
