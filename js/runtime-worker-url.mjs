// Workers do not inherit document import maps. Their generated graphs carry the same build token.
export function runtimeWorkerUrl(file,ownerUrl){
 const owner=new URL(ownerUrl),version=owner.searchParams.get('build');
 if(!version)return new URL(file,owner); // Standalone labs / Node fixtures use original sources.
 if(!/^[a-f0-9]{20}$/.test(version)||!/^\.\/[a-z0-9-]+\.mjs$/.test(file))throw Error('Invalid versioned worker URL');
 return new URL('./generated-workers/'+file.slice(2)+'?build='+version,owner);
}
