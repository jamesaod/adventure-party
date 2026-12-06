// Shared local tuning between the simulator and Workshop. Mass affects drag, not gravity.
export const FLAIL_TUNING_KEY='adventure-party.flail-tuning.v1';
export function normalizeFlailTuning(v={}){return {length:Number.isFinite(+v.length)?Math.max(.25,Math.min(1.2,+v.length)):.5,radius:Number.isFinite(+v.radius)?Math.max(.01,Math.min(.5,+v.radius)):.15,damping:Number.isFinite(+v.damping)?Math.max(0,Math.min(10,+v.damping)):1,bodyScales:Object.fromEntries(Object.entries(v.bodyScales||{}).filter(([k,n])=>/^[a-zA-Z]+:[a-zA-Z]+$/.test(k)&&Number.isFinite(n)).map(([k,n])=>[k,Math.max(.1,Math.min(2,n))])),mass:Number.isFinite(+v.mass)?Math.max(.25,Math.min(8,+v.mass)):1.5};}
export function readFlailTuning(){try{return normalizeFlailTuning(JSON.parse(localStorage.getItem(FLAIL_TUNING_KEY)||'{}'))}catch{return normalizeFlailTuning()}}
export function writeFlailTuning(v){const t=normalizeFlailTuning(v);localStorage.setItem(FLAIL_TUNING_KEY,JSON.stringify(t));return t;}

export function validateFlailPhysics(value){
 if(value==null)return;
 const fail=()=>{throw Error('Invalid saved flail physics. Regenerate the flail bakes.');};
 if(value.version!==1||!value.tuning||!value.bakes||typeof value.bakes!=='object')fail();
 const t=value.tuning;
 if(!Number.isFinite(t.length)||t.length<.25||t.length>1.2||!Number.isFinite(t.mass)||t.mass<.25||t.mass>8)fail();
 if(t.radius!==undefined&&(!Number.isFinite(t.radius)||t.radius<.01||t.radius>.5))fail();
 if(t.damping!==undefined&&(!Number.isFinite(t.damping)||t.damping<0||t.damping>10))fail();
 if(t.bodyScales!==undefined&&(t.bodyScales===null||Array.isArray(t.bodyScales)||typeof t.bodyScales!=='object'||Object.entries(t.bodyScales).some(([k,n])=>!Number.isFinite(n)||n<.1||n>2||!/^[a-zA-Z]+:[a-zA-Z]+$/.test(k))))fail();
 for(const b of Object.values(value.bakes)){
  if(!b||typeof b.signature!=='string'||typeof b.clipId!=='string'||b.space!=='workshop-world-metres'||!Array.isArray(b.frames)||b.frames.length<2||b.frames.length>22000)fail();
  for(let i=0;i<b.frames.length;i++){const f=b.frames[i];if(!f||!Number.isFinite(f.t)||f.t<0||(i&&f.t<=b.frames[i-1].t)||!['hand','tip','ball'].every(k=>Array.isArray(f[k])&&f[k].length===3&&f[k].every(Number.isFinite)))fail();}
 }
}
