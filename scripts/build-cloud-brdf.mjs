import fs from 'node:fs';
// Godot 4.6 integrate_dfg.glsl B channel; 128² / 1024 Hammersley samples.
const size=128,samples=1024,out=Buffer.alloc(size*size*4),sin=new Float64Array(samples),xi=new Float64Array(samples);
for(let i=0;i<samples;i++){sin[i]=Math.sin(2*Math.PI*i/samples);let n=i,r=0,f=.5;while(n){r+=(n&1)*f;n>>>=1;f*=.5;}xi[i]=r;}
for(let y=0;y<size;y++){const rough=(y+.5)/size,a=rough*rough,k=a/2;for(let x=0;x<size;x++){const nv=(x+.5)/size,vx=Math.sqrt(1-nv*nv),gv=nv/(nv*(1-k)+k);let b=0;for(let i=0;i<samples;i++){const hz=Math.sqrt((1-xi[i])/(1+(a*a-1)*xi[i])),hx=sin[i]*Math.sqrt(1-hz*hz),vh=Math.max(0,vx*hx+nv*hz),nl=Math.max(0,2*vh*hz-nv);if(nl>0)b+=gv*(nl/(nl*(1-k)+k))*vh/(hz*nv);}out.writeFloatLE(b/samples,(y*size+x)*4);}}
fs.writeFileSync(new URL('../native/godot/generated/clouds/dfg-energy.bin',import.meta.url),out);console.log('CLOUD_DFG_PASS',out.length,'bytes');
