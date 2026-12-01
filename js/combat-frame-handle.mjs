// Browser consumers retain an actual blank image for legacy fallback paths.
export function loadBrowserFrameImage({src}){
 return new Promise((resolve,reject)=>{const image=new Image();image.onload=()=>resolve(image);
  image.onerror=()=>reject(Error('Cannot initialize direct model frame handle.'));image.src=src;});
}
// Worker-only identity/dimensions for direct geometry. Not a CanvasImageSource.
export function createDirectFrameHandle({src,width,height}){
 return Object.freeze({src,width,height,naturalWidth:width,naturalHeight:height,complete:true});
}
