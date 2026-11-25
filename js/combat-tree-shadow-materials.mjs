import * as THREE from '../assets/vendor/three/three.module.min.js';
import {TREE_MOTION_GLSL} from './tree-motion.mjs?v=environment-architecture2';
export function createTreeBlurMaterial(){
 const material=new THREE.ShaderMaterial({depthTest:false,depthWrite:false,transparent:false,
    uniforms:{source:{value:null},step:{value:new THREE.Vector2()}},
    vertexShader:'varying vec2 vUv;void main(){vUv=uv;gl_Position=vec4(position.xy,0.,1.);}',
    fragmentShader:`uniform sampler2D source;uniform vec2 step;varying vec2 vUv;
      void main(){float a=texture2D(source,vUv).a*.25;
        a+=(texture2D(source,vUv+vec2(step.x,0.)).a+texture2D(source,vUv-vec2(step.x,0.)).a+texture2D(source,vUv+vec2(0.,step.y)).a+texture2D(source,vUv-vec2(0.,step.y)).a)*.125;
        a+=(texture2D(source,vUv+step).a+texture2D(source,vUv-step).a+texture2D(source,vUv+vec2(step.x,-step.y)).a+texture2D(source,vUv+vec2(-step.x,step.y)).a)*.0625;
        gl_FragColor=vec4(0.,0.,0.,a);}`
  });

 material.userData.combatTreePass='blur';return material;
}
export function createTreeShadowMaterial(shadowDirection,motionUniforms){
 const material=new THREE.ShaderMaterial({
    uniforms:{sunDirection:shadowDirection,...motionUniforms},side:THREE.DoubleSide,depthTest:false,depthWrite:false,
    vertexShader:TREE_MOTION_GLSL+`uniform vec3 sunDirection;
      void main(){vec4 p=modelMatrix*vec4(treeDeform(position),1.0);
        p.xz-=max(0.0,p.y)*sunDirection.xz/max(.08,sunDirection.y);p.y=0.0;
        gl_Position=projectionMatrix*viewMatrix*p;}`,
    fragmentShader:'void main(){gl_FragColor=vec4(0.0,0.0,0.0,1.0);}'
  });

 material.userData.combatTreePass='shadow';return material;
}
