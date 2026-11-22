import * as THREE from '../assets/vendor/three/three.module.min.js';
// Baked corpse meshes have immutable positions. Three caches their local boxes;
// only box corners are transformed/projected when the view or slope changes.
const box=new THREE.Box3(),point=new THREE.Vector3();
export function settledModelCrop(root,camera,{x,y,width,height,anchor},paddingWorld=0){
 root.updateMatrixWorld(true);camera.updateMatrixWorld(true);box.setFromObject(root);
 if(box.isEmpty())return null;
 if(paddingWorld>0)box.expandByScalar(paddingWorld);
 let left=Infinity,right=-Infinity,top=Infinity,bottom=-Infinity;
 for(const px of [box.min.x,box.max.x])for(const py of [box.min.y,box.max.y])for(const pz of [box.min.z,box.max.z]){
  point.set(px,py,pz).project(camera);
  const sx=x-width*anchor.x+(point.x+1)*width/2,sy=y-height*anchor.y+(1-point.y)*height/2;
  left=Math.min(left,sx);right=Math.max(right,sx);top=Math.min(top,sy);bottom=Math.max(bottom,sy);
 }
 if(![left,right,top,bottom].every(Number.isFinite))return null;
 // Fixed screen margin covers raster edges; pixel-grid padding is added by the renderer.
 return {x:left-2,y:top-2,width:right-left+4,height:bottom-top+4};
}

