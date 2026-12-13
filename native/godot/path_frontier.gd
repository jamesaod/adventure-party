extends RefCounted
# Immutable parent records retain each candidate's exact route, including ties.
static func route(node:Dictionary)->Array:
 var result:Array=[]
 while not node.is_empty():
  result.append(node.p);node=node.get("parent",{})
 result.reverse();return result
static func before(a:Dictionary,b:Dictionary,use_priority:bool)->bool:
 if use_priority and a.priority!=b.priority:return a.priority<b.priority
 if a.cost!=b.cost:return a.cost<b.cost
 return a.steps<b.steps if a.steps!=b.steps else a.order<b.order
static func push(heap:Array,node:Dictionary,use_priority:bool)->void:
 var i:=heap.size();heap.append(node)
 while i>0:
  var parent:int=(i-1)/2
  if not before(node,heap[parent],use_priority):break
  heap[i]=heap[parent];i=parent
 heap[i]=node
static func pop(heap:Array,use_priority:bool)->Dictionary:
 var result:Dictionary=heap[0];var tail:Dictionary=heap.pop_back()
 if heap.is_empty():return result
 var i:=0
 while i*2+1<heap.size():
  var child:=i*2+1
  if child+1<heap.size() and before(heap[child+1],heap[child],use_priority):child+=1
  if not before(heap[child],tail,use_priority):break
  heap[i]=heap[child];i=child
 heap[i]=tail;return result
