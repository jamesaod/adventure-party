// Persistent compression with a small, scale-correct directional lean.
vec3 grass_trail_bend(vec3 vertex,mat4 model,vec4 state){
 float amount=state.g;
 // Zero history means exactly no bend; skip inverse/matrix work for untouched grass.
 if(amount==0.0)return vertex;
 vec2 direction=state.ba*2.-1.;
 direction=length(direction)>.02?normalize(direction):vec2(0.,1.);
 float height=max(vertex.y,0.);
 float world_height=height*length(model[1].xyz);
 float original_length=length((model*vec4(vertex,0.)).xyz);
 vertex.y*=1.-amount*.85;
 // Use world height for a world-space offset: local height exaggerated small clumps.
 vec3 push=vec3(direction.x,0.,direction.y)*world_height*amount*.08;
 vec3 bent=(model*vec4(vertex,0.)).xyz+push;
 float bent_length=length(bent);
 if(bent_length>original_length && bent_length>.00001)bent*=original_length/bent_length;
 return (inverse(model)*vec4(bent,0.)).xyz;
}
