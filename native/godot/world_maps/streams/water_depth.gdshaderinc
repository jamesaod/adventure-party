// Shared depth response for streambed and submerged actor surfaces.
// Depth is in the original authored channel scale, independent of native scale.
// Preserve the requested 40% initial tint; increase linearly to full tint.
vec3 water_depth_multiplier(float depth){
 float amount=0.4+0.6*clamp(max(depth,0.0)/1.8,0.0,1.0);
 return mix(vec3(1.0),vec3(0.08,0.22,0.32),amount);
}

