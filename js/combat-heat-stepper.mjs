export function createHeatStepper(){
 const cells=new Map();
 return {clear(){cells.clear();},step(sources,now,apply){
  const rates=new Map();
  for(const source of sources)for(const key of source.keys)rates.set(key,(rates.get(key)||0)+Math.max(0,source.rate||0));
  for(const key of cells.keys())if(!rates.has(key))cells.delete(key);
  for(const [key,rate]of rates){if(!cells.has(key))cells.set(key,{last:now,rate});else cells.get(key).rate=rate;}
  // One coarse hex per presentation frame, oldest due first. No catch-up burst.
  let selected=null;
  for(const [key,cell]of cells)if(now-cell.last>=1&&(!selected||cell.last<selected[1].last))selected=[key,cell];
  if(!selected)return 0;
  const [key,cell]=selected,elapsed=Math.min(2,now-cell.last);cell.last=now;
  apply([key],1-Math.exp(-cell.rate*elapsed));return 1;
 }};
}
