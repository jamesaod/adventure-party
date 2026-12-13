extends RefCounted
## Opt-in main-thread scopes; inclusive costs overlap. No GPU attribution implied.
static var enabled:=false
static var current:Dictionary={}
static var history:Array=[]
static func start()->int:return Time.get_ticks_usec() if enabled else 0
static func finish(label:String,stamp:int)->void:
 if stamp==0 or not enabled:return
 if not current.has(label):current[label]={"ms":0.0,"calls":0}
 current[label].ms+=(Time.get_ticks_usec()-stamp)/1000.0
 current[label].calls+=1
static func reset(value:bool)->void:
 enabled=value;current.clear();history.clear()
static func frame()->void:
 if not enabled:return
 history.append(current);current={}
 if history.size()>120:history.pop_front()
static func snapshot()->Array:
 var sums:Dictionary={}
 for row in history:
  for label in row:
   if not sums.has(label):sums[label]={"label":label,"ms":0.0,"calls":0.0,"max":0.0}
   sums[label].ms+=row[label].ms/maxi(1,history.size())
   sums[label].calls+=float(row[label].calls)/maxi(1,history.size())
   sums[label].max=maxf(sums[label].max,row[label].ms)
 var rows:Array=sums.values();rows.sort_custom(func(a,b):return a.ms>b.ms)
 return rows
