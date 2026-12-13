// Port of js/combat-webgl.mjs: two virtual foam sheets, original equations.
// Angled world-space patterns; independent 1.13 / .797 vertical oscillations.
// Both sheets evaluated in one pass, without displaced water geometry.
float water_foam(vec2 point,float distance_to_contact,float time_seconds,float flow_speed,float fringe_strength){
 float travel=time_seconds*flow_speed;
 float t=time_seconds*max(0.35,flow_speed)*2.0;
 float a=dot(point,vec2(0.94,0.34));
 float b=dot(point,vec2(0.57,-0.82));
 float level_a=0.065+0.025*sin(t*1.13)+0.014*sin(a*1.7);
 float level_b=0.12+0.035*sin(t*0.797+2.1)+0.016*sin(b*1.3);
 float aa=max(0.006,fwidth(distance_to_contact));
 float band_a=1.0-smoothstep(0.012,0.025+aa,abs(distance_to_contact-level_a));
 float band_b=1.0-smoothstep(0.010,0.024+aa,abs(distance_to_contact-level_b));
 float phase_a=a*7.0-travel*0.7+sin(b*2.3);
 float phase_b=b*9.0+travel*0.43+sin(a*1.9);
 float break_a=smoothstep(0.18,0.72,abs(sin(phase_a)*0.65+sin(a*2.1+1.0)*0.35));
 float break_b=smoothstep(0.25,0.76,abs(sin(phase_b)*0.65+sin(b*2.7)*0.35));
 float fringe=clamp(band_a*break_a/(1.0+pow(fwidth(phase_a),2.0))+band_b*break_b/(1.0+pow(fwidth(phase_b),2.0)),0.0,1.0);
 fringe*=(1.0-smoothstep(0.20,0.28,distance_to_contact))*min(1.0,fringe_strength*2.0);

 return fringe;
}
