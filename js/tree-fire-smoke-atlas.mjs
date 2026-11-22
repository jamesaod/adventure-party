import * as THREE from '../assets/vendor/three/three.module.min.js';
function hash(x,y){let n=Math.imul(x,374761393)+Math.imul(y,668265263);n=Math.imul(n^(n>>>13),1274126177);return ((n^(n>>>16))>>>0)/4294967295;}
function noise(x,y){const ix=Math.floor(x),iy=Math.floor(y);let a=x-ix,b=y-iy;a=a*a*(3-2*a);b=b*b*(3-2*b);return (hash(ix,iy)*(1-a)+hash(ix+1,iy)*a)*(1-b)+(hash(ix,iy+1)*(1-a)+hash(ix+1,iy+1)*a)*b;}
// Bake 16 distinct RGBA frames into each atlas once, then blend adjacent frames on GPU.
function atlas(smoke){const cell=128,canvas=document.createElement('canvas');canvas.width=canvas.height=cell*4;const ctx=canvas.getContext('2d'),data=ctx.createImageData(canvas.width,canvas.height);
 for(let f=0;f<16;f++)for(let y=0;y<cell;y++)for(let x=0;x<cell;x++){const u=x/(cell-1),v=1-y/(cell-1),t=f/16*Math.PI*2;let a,r,g,b;
  const n=noise(u*7+Math.cos(t)*.75,v*9+Math.sin(t)*.75)*.6+noise(u*17+3+Math.cos(t),v*19+Math.sin(t))*.28+noise(u*37,v*41)*.12;
  if(smoke){const dx=(u-.5)*2,dy=(v-.5)*2,edge=Math.max(0,1-dx*dx-dy*dy);a=Math.pow(edge,1.5)*Math.max(0,(n-.19))*1.6;const light=.38+n*.5+v*.07;r=light;g=light*.99;b=light*.97;}
  else{const bend=Math.sin(v*8-t)*v*.1+(n-.5)*.28,width=((1-v)*.40+.015)*(.12+.88*Math.min(1,v*6)),edge=Math.max(0,1-Math.abs(u-.5-bend)/width);a=Math.pow(edge,.7)*Math.min(1,Math.max(0,v-(.025+noise(u*12+Math.cos(t),Math.sin(t)+4)*.06))*10)*Math.min(1,(1-v)*8)*Math.max(0,(n-.25)*2.7);const hot=Math.max(0,edge*(1-v*.7));r=1;g=.13+hot*.76;b=.015+Math.pow(hot,3)*.3;}
  const k=(((Math.floor(f/4)*cell+y)*canvas.width)+(f%4)*cell+x)*4;data.data[k]=r*255;data.data[k+1]=g*255;data.data[k+2]=b*255;data.data[k+3]=Math.min(1,a)*255;
 }ctx.putImageData(data,0,0);const tex=new THREE.CanvasTexture(canvas);tex.minFilter=THREE.LinearFilter;tex.magFilter=THREE.LinearFilter;tex.generateMipmaps=false;return tex;}

export function createSmokeAtlas(){return atlas(true);}
