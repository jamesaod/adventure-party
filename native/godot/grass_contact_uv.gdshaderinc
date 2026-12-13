// The CPU upload grows around disturbed texels; original world texel spacing is unchanged.
global uniform vec4 grass_contact_region;
vec2 grass_contact_uv(vec2 uv){return (clamp(uv,vec2(0.0),vec2(1.0))-grass_contact_region.xy)/grass_contact_region.zw;}
