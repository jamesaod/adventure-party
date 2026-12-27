import {transferRules} from './transfer-rules.mjs';
import fs from 'node:fs';
import path from 'node:path';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
export function packageExploration(repo,dist){
 fs.writeFileSync(path.join(dist,'workshop/js/transfer-rules.mjs'),transferRules());
 const turf=path.join(dist,'workshop/assets/uniform_grass');
 fs.mkdirSync(turf,{recursive:true});
 for(const name of ['albedo','normal','roughness','height','ao'])
  fs.copyFileSync(path.join(repo,'native/godot/world_maps/assets/uniform_grass',name+'.png'),path.join(turf,name+'.png'));
 const gateDir=fs.mkdirSync(path.join(dist,'exploration-editor'),{recursive:true})||path.join(dist,'exploration-editor');
 fs.copyFileSync(path.join(repo,'scripts/godotjs-battlefield/create_gate.py'),path.join(gateDir,'create_gate.py'));
 fs.copyFileSync(process.env.IRCSS_FRENCH_HOUSES||path.join(process.env.USERPROFILE,'Tools/IRCSS-Cliff-Inspection/GeometryNodesFrenchHous.blend'),path.join(gateDir,'GeometryNodesFrenchHous.blend'));
 const sdk=path.join(repo,'.local/webview-sdk'), zip=path.join(sdk,'sdk.zip');
 fs.mkdirSync(sdk,{recursive:true});
 const ps=cmd=>execFileSync('powershell.exe',['-NoProfile','-Command',"$ErrorActionPreference='Stop';"+cmd],{cwd:sdk,windowsHide:true});
 if(!fs.existsSync(zip))ps("Invoke-WebRequest -UseBasicParsing https://api.nuget.org/v3-flatcontainer/microsoft.web.webview2/1.0.2903.40/microsoft.web.webview2.1.0.2903.40.nupkg -OutFile sdk.zip");
 if(createHash('sha256').update(fs.readFileSync(zip)).digest('hex')!=='ef128016dd1e51c59178c827ed5b8aa3322c57afa8675d930f8109505542ad74')throw Error('WebView2 SDK checksum mismatch');
 execFileSync('tar.exe',['-xf','sdk.zip','-C',fs.mkdirSync(path.join(sdk,'package'),{recursive:true})||path.join(sdk,'package')],{cwd:sdk,windowsHide:true});
 const out=path.join(dist,'exploration-editor');
 fs.mkdirSync(out,{recursive:true});
 for(const rel of ['lib/net462/Microsoft.Web.WebView2.Core.dll','runtimes/win-x64/native/WebView2Loader.dll','LICENSE.txt','NOTICE.txt'])
  fs.copyFileSync(path.join(sdk,'package',rel),path.join(out,path.basename(rel)));
 execFileSync(path.join(process.env.SystemRoot,'Microsoft.NET/Framework64/v4.0.30319/csc.exe'),['/nologo','/target:winexe','/platform:x64','/out:EditorHost.exe','/reference:Microsoft.Web.WebView2.Core.dll',path.join(repo,'scripts/godotjs-battlefield/EditorHost.cs')],{cwd:out,stdio:'inherit',windowsHide:true});
 for(const rel of ['data/exploration','data/mob-library.json','assets/textures/exploration','assets/textures/skies','assets/models/weapons/meshy-1/arrow-color.png','assets/models/weapons/meshy-1/arrow-shadow.png'])
  fs.cpSync(path.join(repo,rel),path.join(dist,'workshop',rel),{recursive:true,filter:file=>!/^(house|roof)-(door|wall|window|[0-9]+x[0-9]+)(-alt)?\.bin$/.test(path.basename(file))});
}

