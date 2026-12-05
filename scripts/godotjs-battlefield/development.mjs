import fs from 'node:fs';import path from 'node:path';import {createHash} from 'node:crypto';
export const toolsRoot='C:/Users/james/Tools/GodotJS-evaluation';
export const developmentRoot='C:/Users/james/Tools/GodotJS-development';
export const developmentProject=developmentRoot+'/battlefield';
export function verifyToolchain(){
 const lock=JSON.parse(fs.readFileSync(new URL('./toolchain-lock.json',import.meta.url)));
 for(const [file,expected] of Object.entries(lock.files)){
  const actual=createHash('sha256').update(fs.readFileSync(path.join(toolsRoot,file))).digest('hex');
  if(actual!==expected)throw Error('Pinned GodotJS tool mismatch: '+file);
 }
 const patch=createHash('sha256').update(fs.readFileSync(new URL('./worker-finalizer.patch',import.meta.url))).digest('hex');
 if(patch!==lock.workerPatchSHA256)throw Error('Worker patch differs from the tested build');
 const editorPatch=createHash('sha256').update(fs.readFileSync(new URL('./editor-resource-scope.patch',import.meta.url))).digest('hex');
 if(editorPatch!==lock.editorResourceScopePatchSHA256)throw Error('Editor resource scope patch differs from the tested build');
 return lock;
}
