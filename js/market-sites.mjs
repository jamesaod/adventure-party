const sites=[[28,28,4],[35,28,5],[30,27,0],[36,30,3],
 [27,32,2],[29,32,1],[34,32,0],[36,32,1],[28,35,3],[30,36,0],[35,36,2],[27,37,0]];
export function stalls(map){
 return map.id==='alderwick'?sites.filter(([x,z])=>map.ground[z]?.[x]==='k'):[];
}
export function stallAt(map,x,z){
 return map.id==='alderwick'&&stalls(map).some(([a,b])=>a===x&&b===z);
}


export function streetSites(map){
 return map.id==='alderwick'?[[30,29,'Cart'],[34,35,'Wagon'],[34,26,'Forge'],[35,26,'Smithy']].filter(([x,z])=>map.ground[z]?.[x]==='k'):[];
}
