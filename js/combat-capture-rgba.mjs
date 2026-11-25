// Capture consumers retain WebGL's packed bottom-up RGBA convention.
// Three r180 WebGPU readbacks include 256-byte row padding and start at the top.
export function packNativeCaptureRgba(source,width,height){
 if(!Number.isInteger(width)||width<1||!Number.isInteger(height)||height<1)throw Error('Invalid capture dimensions');
 const row=width*4,stride=Math.ceil(row/256)*256,required=(height-1)*stride+row;
 if(!(source instanceof Uint8Array)||source.length!==required)throw Error('Unexpected native RGBA readback layout');
 const packed=new Uint8Array(row*height);
 for(let y=0;y<height;y++)packed.set(source.subarray(y*stride,y*stride+row),(height-1-y)*row);
 return packed;
}
