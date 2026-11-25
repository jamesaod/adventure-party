// Asynchronous elapsed GPU queries. Never wait for the GPU or overlap queries.
export function createGpuPerformance(gl){
 let ext=gl.getExtension('EXT_disjoint_timer_query_webgl2');
 let pending=[],history=[],frame=0,sampling=false,current=null,active=false;
 function clear(release=true){
  if(release){for(const f of pending)for(const q of f.queries)gl.deleteQuery(q.query);for(const q of current?.queries||[])gl.deleteQuery(q.query);}
  pending=[];history=[];current=null;sampling=false;active=false;frame=0;
 }
 function contextLost(){clear(false);ext=null;}
 function contextRestored(){clear(false);ext=gl.getExtension('EXT_disjoint_timer_query_webgl2');}
 return {
 contextLost,contextRestored,
 begin(){
  sampling=false;current=null;if(gl.isContextLost()){contextLost();return;}if(!ext)return;
  // Poll only on sampled frames; diagnostic readbacks must not tax every frame.
  if(++frame%15!==0)return;
  if(gl.getParameter(ext.GPU_DISJOINT_EXT)){clear();return;}
  while(pending.length&&pending[0].queries.every(q=>gl.getQueryParameter(q.query,gl.QUERY_RESULT_AVAILABLE))){
   const f=pending.shift(),times={};for(const q of f.queries){times[q.name]=(times[q.name]||0)+gl.getQueryParameter(q.query,gl.QUERY_RESULT)/1e6;gl.deleteQuery(q.query);}history.push(times);if(history.length>30)history.shift();
  }
  sampling=pending.length<2;if(sampling)current={queries:[]};
 },
 measure(name,fn){
  if(!sampling||active||!ext)return fn();const query=gl.createQuery();if(!query)return fn();
  const batch=current,timer=ext;active=true;gl.beginQuery(timer.TIME_ELAPSED_EXT,query);
  try{return fn();}finally{
   if(gl.isContextLost())contextLost();
   else if(current===batch){gl.endQuery(timer.TIME_ELAPSED_EXT);active=false;batch.queries.push({name,query});}
  }
 },
 end(){if(sampling&&current?.queries.length)pending.push(current);sampling=false;current=null;},
 snapshot(){const times={};for(const row of history)for(const [k,v] of Object.entries(row))times[k]=(times[k]||0)+v/history.length;return {supported:!!ext,samples:history.length,times};},
 dispose(){clear(!gl.isContextLost());ext=null;}
 };
}
