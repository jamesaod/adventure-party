// Bulk native CPU mirror plus sparse GPU patch. RGB is the original worker result;
// alpha comes from the latest native foot/body contacts supplied with this job.
export function mergeNativeDeposit(coats,patch){
 const count=coats.byteLength/4,out=new Uint32Array(count+patch.length);
 out.set(new Uint32Array(coats));
 for(let j=0;j<patch.length;j+=2){const i=patch[j],rgba=(patch[j+1]&0xffffff)|(out[i]&0xff000000);out[i]=rgba;out[count+j]=i;out[count+j+1]=rgba;}
 return out.buffer;
}
