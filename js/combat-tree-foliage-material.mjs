import * as THREE from '../assets/vendor/three/three.module.min.js';
export function installCombatTreeFoliage(material,{fill,snowCoverage,foliageReflectivity,broadleaf=false}){
material.userData.combatTreeFoliage={fill,snowCoverage,foliageReflectivity,broadleaf};
          material.onBeforeCompile=shader=>{
            shader.uniforms.foliageFill=fill;shader.uniforms.snowCoverage=snowCoverage;
            shader.uniforms.foliageReflectivity=foliageReflectivity;
            // Apply the foliage ceiling after tone mapping, in display color.
            if(!broadleaf)shader.fragmentShader=shader.fragmentShader.replace('#include <colorspace_fragment>',
              '#include <colorspace_fragment>\ngl_FragColor.rgb=min(gl_FragColor.rgb,mix(vec3(0.36,0.72,0.24),vec3(1.0),snowMask));');
            shader.vertexShader='varying vec3 vSnowNormal; attribute float canopyExposure; varying float vCanopyExposure;\n'+shader.vertexShader;
            shader.vertexShader=shader.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\nvCanopyExposure=canopyExposure;vSnowNormal=normalize(mat3(modelMatrix)*normal);');
            shader.fragmentShader='uniform float snowCoverage; varying vec3 vSnowNormal; uniform float foliageReflectivity; uniform float foliageFill; varying float vCanopyExposure;\n'+shader.fragmentShader;
            shader.fragmentShader=shader.fragmentShader.replace('#include <color_fragment>', '#include <color_fragment>\nfloat snowMask=smoothstep(0.0,0.15,snowCoverage)*smoothstep(1.0-snowCoverage,1.18-snowCoverage,abs(normalize(vSnowNormal).y)*0.65+vCanopyExposure*0.35); diffuseColor.rgb=mix(diffuseColor.rgb,vec3(0.82,0.88,0.94),snowMask);');
            shader.fragmentShader=shader.fragmentShader.replace('#include <lights_fragment_begin>',
              THREE.ShaderChunk.lights_fragment_begin
                // Use full cached self-shadow strength on direct sunlight.
                // Foliage-only local diffuse response; sunlight and bark keep their lighting.
                .replace('getPointLightInfo( pointLight, geometryPosition, directLight );',
                  'getPointLightInfo( pointLight, geometryPosition, directLight ); directLight.color *= 0.5;'));
            // Ambient canopy fill is independent of direct-sun visibility; no extra shadow lookup.
            shader.fragmentShader=shader.fragmentShader.replace('#include <lights_fragment_end>',
              '#include <lights_fragment_end>\nreflectedLight.directSpecular *= foliageReflectivity; reflectedLight.indirectSpecular *= foliageReflectivity; reflectedLight.indirectDiffuse *= mix(0.16,0.55,vCanopyExposure); reflectedLight.indirectDiffuse += diffuseColor.rgb * mix(0.025,0.08,vCanopyExposure) * foliageFill;');
          };
          material.customProgramCacheKey=()=> broadleaf?'combat-oak-foliage-v1':'combat-fir-foliage-canopy-shading-v2';
}
