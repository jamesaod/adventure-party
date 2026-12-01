// Payload estimates, not driver/VRAM measurements. Shared arrays/images count once.
export function estimateModelSourceBytes(asset){
 const buffers=new Set(),images=new Set(),geometries=new Set();let bytes=0;
 const array=value=>{if(ArrayBuffer.isView(value)){if(!buffers.has(value.buffer)){buffers.add(value.buffer);bytes+=value.buffer.byteLength;}}else if(Array.isArray(value))bytes+=value.length*8;};
 asset.scene.traverse(object=>{
  const geometry=object.geometry;
  if(geometry&&!geometries.has(geometry)){geometries.add(geometry);array(geometry.index?.array);for(const attribute of Object.values(geometry.attributes||{}))array(attribute.array||attribute.data?.array);for(const list of Object.values(geometry.morphAttributes||{}))for(const attribute of list)array(attribute.array);}
  for(const material of [object.material].flat().filter(Boolean))for(const texture of Object.values(material))if(texture?.isTexture){
   for(const image of [texture.image].flat().filter(Boolean)){if(images.has(image))continue;images.add(image);if(image.data)array(image.data);else bytes+=(image.width||0)*(image.height||0)*4;}
  }
 });
 for(const clip of asset.animations||[])for(const track of clip.tracks||[]){array(track.times);array(track.values);}
 for(const mesh of Object.values(asset.shadowPack?.meshes||{}))for(const values of Object.values(mesh))if(Array.isArray(values)||ArrayBuffer.isView(values))array(values);
 return bytes;
}
export function disposeModelSource(asset){
 const resources=new Set();asset.scene.traverse(object=>{if(object.geometry)resources.add(object.geometry);for(const material of [object.material].flat().filter(Boolean)){resources.add(material);for(const value of Object.values(material))if(value?.isTexture)resources.add(value);}});
 // Cloned textures can share decoded image pixels. Never close those images here.
 for(const resource of resources)resource.dispose();
}
