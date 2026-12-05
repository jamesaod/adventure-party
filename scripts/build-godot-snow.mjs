import fs from 'node:fs';
import {SNOW_BRUSHES} from '../js/snow-grain-brushes.mjs';
import {createStreamSnowLimit} from '../js/stream-snow-limit.mjs';
const dir='native/godot/generated/outdoor',map=JSON.parse(fs.readFileSync(dir+'/map.json'));
const b=fs.readFileSync(dir+'/stream.bin'),data=new Float32Array(b.buffer,b.byteOffset,b.length/4),limit=createStreamSnowLimit();
limit.configure({revision:1,size:map.size,bounds:map.bounds,data,settings:{enabled:true}});
const size=4096,r=map.render_bounds,bounds=[r.left,r.top,r.right-r.left,r.bottom-r.top],out=new Float32Array(size*size),stream=new Float32Array(size*size*4);
for(let y=0;y<size;y++)for(let x=0;x<size;x++){
 const wx=bounds[0]+(x+.5)*bounds[2]/size,wz=bounds[1]+(y+.5)*bounds[3]/size,i=y*size+x;
 out[i]=limit.fraction(wx,wz);
 const fx=(wx-map.bounds[0])/map.bounds[2]*map.size-.5,fz=(wz-map.bounds[1])/map.bounds[3]*map.size-.5;
 if(fx<0||fz<0||fx>=map.size-1||fz>=map.size-1)continue;
 const ix=Math.floor(fx),iz=Math.floor(fz),u=fx-ix,v=fz-iz;
 for(let c=0;c<2;c++)stream[i*4+c]=data[(iz*map.size+ix)*4+c]*(1-u)*(1-v)+data[(iz*map.size+ix+1)*4+c]*u*(1-v)+data[((iz+1)*map.size+ix)*4+c]*(1-u)*v+data[((iz+1)*map.size+ix+1)*4+c]*u*v;
}
const oldWear=fs.readFileSync(dir+'/wear.bin'),wear=Buffer.alloc(size*size*4);
for(let y=0;y<size;y++)for(let x=0;x<size;x++){const wx=bounds[0]+(x+.5)*bounds[2]/size,wz=bounds[1]+(y+.5)*bounds[3]/size,ix=Math.max(0,Math.min(1023,Math.floor((wx+64)*8))),iy=Math.max(0,Math.min(1023,Math.floor((wz+64)*8)));oldWear.copy(wear,(y*size+x)*4,(iy*1024+ix)*4,(iy*1024+ix)*4+4);}
writeChanged(dir+'/snow-wear.bin',wear);
writeChanged(dir+'/snow-grid.json',JSON.stringify({size,bounds,source:'combat-snow.mjs: source target caps at 4096; native 4096 grid',texel:bounds[2]/size}));
writeChanged(dir+'/snow-stream.bin',Buffer.from(stream.buffer));
writeChanged(dir+'/snow-limit.bin',Buffer.from(out.buffer));writeChanged(dir+'/snow-brushes.json',JSON.stringify(SNOW_BRUSHES));console.log('SNOW_SOURCE_DATA_PASS',out.length,SNOW_BRUSHES.length);

function writeChanged(path,data){const bytes=Buffer.isBuffer(data)?data:Buffer.from(data);if(!fs.existsSync(path)||!fs.readFileSync(path).equals(bytes))fs.writeFileSync(path,bytes);}
