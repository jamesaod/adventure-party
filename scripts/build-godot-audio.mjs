import fs from 'node:fs';import path from 'node:path';import vm from 'node:vm';import crypto from 'node:crypto';import {createRequire} from 'node:module';
import {extractCombatFunction,readCombatFixture} from './combat-test-source.mjs';
const require=createRequire(import.meta.url);
const out='native/godot/generated/audio';fs.mkdirSync(out,{recursive:true});
const sha=b=>crypto.createHash('sha256').update(b).digest('hex');
const manifest={schema:1,sourceHashes:{},pools:{},clips:{},unitProfiles:{}};
const read=p=>{const text=fs.readFileSync(p,'utf8');manifest.sourceHashes[p]=sha(text);return text;};
function cleanWave(bytes){
 if(bytes.toString('ascii',0,4)!=='RIFF')return bytes;
 const chunks=[];
 for(let at=12;at+8<=bytes.length;){const id=bytes.toString('ascii',at,at+4),size=bytes.readUInt32LE(at+4);if(at+8+size>bytes.length)throw Error('Truncated source WAV');if(id==='fmt '||id==='data'){const chunk=Buffer.alloc(8+size+(size%2));bytes.copy(chunk,0,at,at+8+size);chunks.push(chunk);}at+=8+size+(size%2);}
 if(chunks.length!==2)throw Error('Expected WAV fmt/data');
 const header=Buffer.alloc(12);header.write('RIFF');header.writeUInt32LE(4+chunks.reduce((n,c)=>n+c.length,0),4);header.write('WAVE',8);return Buffer.concat([header,...chunks]);
}
const copy=(key,file,gain=1)=>{const bytes=fs.readFileSync(file),name=sha(bytes).slice(0,16)+path.extname(file),output=cleanWave(bytes);fs.writeFileSync(path.join(out,name),output);manifest.clips[key]={file:name,gain,source:file,sha256:sha(bytes),generatedSha256:sha(output),processing:'WAV metadata removed; original fmt and sample bytes unchanged'};return key;};
const selected=read('js/combat-selected-audio.js');const ctx={};vm.createContext(ctx);vm.runInContext(selected.slice(selected.indexOf('const selectedCombatAudioPools='),selected.indexOf('const selectedCombatAudioClips='))+';globalThis.pools=selectedCombatAudioPools;',ctx);
for(const [key,files] of Object.entries(ctx.pools)){
 if(!key.startsWith('step-')||key==='step-hill-giant')continue;
 const kind=key.slice(5),gain={grass:.48,dirt:.24,mud:.15,water:.30}[kind];
 manifest.pools[key]=files.map((file,i)=>copy(key+'-'+i,file,gain));
}
const bow=read('js/bow-audio.js');vm.runInContext(bow.slice(bow.indexOf('const bowAudioClips='),bow.indexOf('const bowAudioVoices='))+';globalThis.bow=bowAudioClips;',ctx);
for(const [key,clip] of Object.entries(ctx.bow))copy('bow-'+key,'assets/audio/sfx/bow/'+clip.file,clip.gain);
const dqk=read('js/candidate-rev10-dqk-sfx.js');vm.runInContext(dqk.slice(dqk.indexOf('const CANDIDATE_REV10_DQK_SFX='),dqk.indexOf('const candidateRev10DqkRawBuffers='))+';globalThis.dqk=CANDIDATE_REV10_DQK_SFX;',ctx);
copy('melee-miss',ctx.dqk.meleeMiss.url,ctx.dqk.meleeMiss.gain);
// Render the actual browser synthesis functions with OfflineAudioContext, not a substitute sound.
const source=readCombatFixture('js/adventure-party.js','utf8');manifest.sourceHashes['js/adventure-party.js']=sha(source);
const functions=['noiseVoice','playAttackSound','playAgonySound','playDeathSound','playCriticalMissSound','playCriticalHitSound'];
const code=functions.map(n=>extractCombatFunction(source,n)).join('\n');
const synthKey=sha(code+'offline-48000-seed8276-v1');
const cachePath=path.join(out,'synthesis-cache.json');let cache=fs.existsSync(cachePath)?JSON.parse(fs.readFileSync(cachePath)):{};
if(cache.key!==synthKey||Object.values(cache.clips||{}).some(c=>!fs.existsSync(path.join(out,c.file)))){
 const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'C:/Users/james/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules/playwright');
 const browser=await chromium.launch({headless:true,executablePath:process.env.BROWSER_EXECUTABLE||'C:/Program Files/Google/Chrome/Application/chrome.exe'});
 cache={key:synthKey,clips:{}};
 try{
  const page=await browser.newPage();
  for(const [key,fn] of Object.entries({'melee-hit':'playAttackSound',agony:'playAgonySound',death:'playDeathSound','critical-miss':'playCriticalMissSound','critical-hit':'playCriticalHitSound'})){
   const samples=await page.evaluate(async({code,fn})=>{
    const audioCtx=new OfflineAudioContext(1,48000*2,48000),audioReady=true,sfxGain=audioCtx.createGain();sfxGain.connect(audioCtx.destination);
    const noiseBuffer=audioCtx.createBuffer(1,48000*2,48000);let seed=8276;const data=noiseBuffer.getChannelData(0);
    for(let i=0;i<data.length;i++){seed=(Math.imul(seed,1664525)+1013904223)>>>0;data[i]=seed/2147483648-1;}
    const queueSfx=f=>f(),showUnitReaction=()=>{};
    eval(code+'\n'+fn+'({id:"native"});');
    const result=await audioCtx.startRendering();return Array.from(result.getChannelData(0));
   },{code,fn});
   let count=samples.length;while(count>1&&Math.abs(samples[count-1])<1e-8)count--;
   const data=Buffer.alloc(44+count*2);data.write('RIFF');data.writeUInt32LE(data.length-8,4);data.write('WAVEfmt ',8);data.writeUInt32LE(16,16);data.writeUInt16LE(1,20);data.writeUInt16LE(1,22);data.writeUInt32LE(48000,24);data.writeUInt32LE(96000,28);data.writeUInt16LE(2,32);data.writeUInt16LE(16,34);data.write('data',36);data.writeUInt32LE(count*2,40);
   let peak=0;for(let i=0;i<count;i++){peak=Math.max(peak,Math.abs(samples[i]));data.writeInt16LE(Math.round(Math.max(-1,Math.min(1,samples[i]))*32767),44+i*2);}
   if(!(peak>0&&peak<1))throw Error('Invalid synth output '+key+' '+peak);
   const file='source-'+key+'.wav';fs.writeFileSync(path.join(out,file),data);cache.clips[key]={file,gain:1,source:fn,sha256:sha(data),peak};
  }
 }finally{await browser.close();}
 fs.writeFileSync(cachePath,JSON.stringify(cache,null,2)+'\n');
}
Object.assign(manifest.clips,cache.clips);
read('js/combat-audio-rules.js');read('js/combat-snow-footprints.mjs');read('js/combat-puddle-effects.mjs');read('js/combat-result-panel.js');
for(const unit of JSON.parse(fs.readFileSync('native/godot/generated/manifest.json')).units)manifest.unitProfiles[unit.id]={schema:1,source:unit.packagePath,packageSha256:unit.packageSha256,profile:'original-physical',actions:{meleeHit:'melee-hit',meleeMiss:'melee-miss',agony:'agony',death:'death',bow:'bow'},timing:'exported Workshop assignments'};
fs.writeFileSync(path.join(out,'manifest.json'),JSON.stringify(manifest,null,2)+'\n');console.log('AUDIO_BRIDGE_PASS',Object.keys(manifest.clips).length,'verified original recordings/synthesized cues; Workshop profile contract');
