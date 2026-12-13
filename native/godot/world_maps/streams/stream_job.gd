extends RefCounted
# Runs the editor adaptation of the combat stream generator and builds meshes off-thread.
var revision=0
var recipe={}
var cells={}
var rock_meshes={}
var map_width=12
var map_length=10
var node_path=""
var bake_path=""
var output_path=""
var mutex=Mutex.new()
var cancelled=false
func cancel():
 mutex.lock();cancelled=true;mutex.unlock()
func is_cancelled():
 mutex.lock();var result=cancelled;mutex.unlock();return result
func inside(c:Vector2i)->bool:
 var col=c.x+floori(c.y/2.)
 return col>=-map_width/2 and col<map_width-map_width/2 and c.y>=-map_length/2 and c.y<map_length-map_length/2
func ground_height(g,p:Vector3)->float:
 var c=g.from_world(p)
 return g.height(c,p) if g.cells.has(g.key(c)) else 0.
# Extend only the low ramp edge into its neighbouring bank. The support is
# continuous at the edge and falls smoothly to the stream's ground level.
func ramp_bank_height(g,p:Vector3,base:float,actual:float)->float:
 var cell=g.from_world(p)
 for dq in range(-1,2):
  for dr in range(-1,2):
   var c=cell+Vector2i(dq,dr)
   if not g.cells.has(g.key(c)) or not g.cells[g.key(c)].has("ramp"):continue
   if g.contains(c,p):continue
   var nearest=INF;var edge=Vector3.ZERO
   for j in 6:
    var a=g.corner(c,j);var b=g.corner(c,(j+1)%6)
    var q=a+(b-a)*clampf((p-a).dot(b-a)/(b-a).length_squared(),0.,1.)
    var d=Vector2(p.x-q.x,p.z-q.z).length()
    if d<nearest:nearest=d;edge=q
   if nearest>=.5:continue
   var h=g.height(c,edge)
   if h<base-.01 or h>base+.45:continue
   actual=maxf(actual,lerpf(h,base,smoothstep(0.,.5,nearest)))
 return actual
func distance_line(f:PackedFloat64Array,spacing:float)->PackedFloat64Array:
 var count=f.size();var sites=PackedInt32Array();sites.resize(count)
 var cuts=PackedFloat64Array();cuts.resize(count+1);cuts[0]=-INF;cuts[1]=INF
 var result=PackedFloat64Array();result.resize(count)
 var k=0;var w=spacing*spacing
 for q in range(1,count):
  var split=0.
  while true:
   var p=sites[k];split=((f[q]+w*q*q)-(f[p]+w*p*p))/(2.*w*(q-p))
   if split>cuts[k] or k==0:break
   k-=1
  k+=1;sites[k]=q;cuts[k]=split;cuts[k+1]=INF
 k=0
 for q in count:
  while cuts[k+1]<q:k+=1
  result[q]=w*(q-sites[k])*(q-sites[k])+f[sites[k]]
 return result
func final_shore(data:PackedFloat32Array,size:int,bounds:Vector4)->PackedByteArray:
 var field=PackedFloat64Array();field.resize(size*size)
 for k in field.size():field[k]=1.e10 if data[k*4+1]>.0065*.4921259843 else 0.
 var line=PackedFloat64Array();line.resize(size)
 for y in size:
  var row=distance_line(field.slice(y*size,(y+1)*size),bounds.z/size)
  for x in size:field[y*size+x]=row[x]
 var result=PackedFloat32Array();result.resize(size*size)
 for x in size:
  for y in size:line[y]=field[y*size+x]
  var column=distance_line(line,bounds.w/size)
  for y in size:result[y*size+x]=maxf(0.,sqrt(column[y])-.5*minf(bounds.z,bounds.w)/size)
 return result.to_byte_array()
func run()->Dictionary:
 var input=output_path+".input"
 var f=FileAccess.open(input,FileAccess.WRITE)
 if f==null:return {"revision":revision,"error":"Cannot write stream bake input."}
 var request=recipe.duplicate(true)
 var obstacles=[];var seen={};var footprints=[]
 var terrain=preload("res://world_maps/terrain_generator.gd").new();terrain.cells=cells
 for key in rock_meshes:
  var source:Mesh=rock_meshes[key]
  for surface in source.get_surface_count():
   var arr=source.surface_get_arrays(surface)
   var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var tags:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV2]
   # Project low rock faces, not just isolated vertices, into a solid shoreline footprint.
   for t in range(0,vertices.size(),3):
    if tags.is_empty() or tags[t].y<.5:continue
    var middle=(vertices[t]+vertices[t+1]+vertices[t+2])/3.
    var nearest=INF;var base=0.
    for q in recipe.points:
     var distance=Vector2(middle.x-q.x,middle.z-q.y).length_squared()
     if distance<nearest:nearest=distance;base=ground_height(terrain,Vector3(q.x,0,q.y))
    var poly=[vertices[t],vertices[t+1],vertices[t+2]];var clipped=[]
    for j in 3:
     var a:Vector3=poly[j];var b:Vector3=poly[(j+1)%3]
     if a.y<=base+1.5:clipped.append(a)
     if (a.y<=base+1.5)!=(b.y<=base+1.5):clipped.append(a.lerp(b,(base+1.5-a.y)/(b.y-a.y)))
    if clipped.size()>=3:
     var projected=[]
     for v in clipped:projected.append({"x":v.x,"y":v.z})
     footprints.append(projected)
   for i in vertices.size():
    if tags.is_empty() or tags[i].y<.5:continue
    var p=vertices[i];var nearest=INF;var base=0.
    for q in recipe.points:
     var distance=Vector2(p.x-q.x,p.z-q.y).length_squared()
     if distance<nearest:nearest=distance;base=ground_height(terrain,Vector3(q.x,0,q.y))
    if p.y<base-.7 or p.y>base+1.:continue
    var bucket=Vector2i(roundi(p.x/.15),roundi(p.z/.15))
    if seen.has(bucket):continue
    seen[bucket]=true;obstacles.append({"x":p.x,"y":p.z})
 request["obstacles"]=obstacles
 request["footprints"]=footprints
 f.store_string(JSON.stringify(request));f.close()
 var output=[]
 var result=OS.execute(node_path,[bake_path,input,output_path],output,true)
 var info_path=output_path+".json"
 var info=JSON.parse_string(FileAccess.get_file_as_string(info_path)) if FileAccess.file_exists(info_path) else {}
 if not info is Dictionary:info={}
 if result!=0 or info.has("error"):
  cleanup();return {"revision":revision,"error":str(info.get("error","Stream generator failed: "+str(output)))}
 var size:int=info.size;var bounds=Vector4(info.bounds[0],info.bounds[1],info.bounds[2],info.bounds[3])
 var data=FileAccess.get_file_as_bytes(output_path+".field").to_float32_array()
 var shore=FileAccess.get_file_as_bytes(output_path+".shore")
 cleanup()
 var g=preload("res://world_maps/terrain_generator.gd").new();g.cells=cells
 # Check the actual smoothed path, not only the clicked hexes. No uphill streams or cliff jumps.
 var trace_heights=[]
 var previous=Vector3.ZERO;var first=true
 for point in info.trace:
  var p=Vector3(point.x,0,point.y)
  if not inside(g.from_world(p)):return {"revision":revision,"error":"Stream curve leaves the map. Move its points inward."}
  p.y=ground_height(g,p)
  if not first and (p.y>previous.y+.025 or absf(p.y-previous.y)>maxf(.25,Vector2(p.x-previous.x,p.z-previous.z).length()*2.)):
   return {"revision":revision,"error":"Stream must run level or downhill over connected ground/ramps; cliff drops need a waterfall."}
  trace_heights.append(p.y)
  previous=p;first=false
 var rock_depths=data.duplicate()
 var heights=PackedFloat32Array();heights.resize(size*size)
 var water_heights=PackedFloat32Array();water_heights.resize(size*size)
 var restored_wet_pockets=0
 var points=PackedVector3Array();points.resize(size*size)
 var valid=PackedByteArray();valid.resize(size*size)
 for y in size:
  if is_cancelled():return {"revision":revision,"cancelled":true}
  for x in size:
   var k=y*size+x;var p=Vector3(bounds.x+(x+.5)*bounds.z/size,0,bounds.y+(y+.5)*bounds.w/size)
   var actual=ground_height(g,p)
   var along=data[k*4+2];var segment=0
   while segment<info.trace.size()-2 and float(info.trace[segment+1].distance)<along:segment+=1
   var d0=float(info.trace[segment].distance);var d1=float(info.trace[segment+1].distance)
   var base=lerpf(trace_heights[segment],trace_heights[segment+1],clampf((along-d0)/maxf(d1-d0,.0001),0.,1.))
   water_heights[k]=base
   # Preserve upper terraces. The bed continues beneath their cliff rocks instead
   # of deleting quads at the cliff boundary and exposing the background.
   heights[k]=actual
   actual=ramp_bank_height(g,p,base,actual)
   # The apron meets the real ramp height instead of dropping to the stream centerline.
   # Upper terraces are not excavated; rock bodies have a separate foot-extension pass.
   var connection=1.-smoothstep(base+.04,base+.55,actual)
   data[k*4]*=connection
   if connection<=0.:data[k*4+1]=0.
   p.y=actual if actual<=base+.6 else base+.55
   valid[k]=1 if inside(g.from_world(p)) else 0
   p.y-=data[k*4]
   # A projected rock silhouette must not dry exposed bed below an overhang.
   # Actual bed elevation decides submersion; solid rock occludes the water naturally.
   var physical_depth=maxf(0.,base+float(recipe.settings.level)-along*.0015-p.y) if data[k*4]>.0001 else 0.
   if data[k*4+1]<=.0001 and physical_depth>.0001:restored_wet_pockets+=1
   data[k*4+1]=physical_depth
   points[k]=p
 print("RESTORED_SUBMERGED_POCKETS=",restored_wet_pockets)
 shore=final_shore(data,size,bounds)
 var vertices=PackedVector3Array();var normals=PackedVector3Array();var uvs=PackedVector2Array()
 # 256px field for banks, 128x128 mesh lattice to keep stream geometry modest.
 var step=2
 for y in range(0,size-step,step):
  if is_cancelled():return {"revision":revision,"cancelled":true}
  for x in range(0,size-step,step):
   var a=y*size+x;var b=a+step;var c=a+size*step;var d=c+step
   if max(data[a*4],data[b*4],data[c*4],data[d*4])<.0001:continue
   for tri in [[a,b,c],[b,d,c]]:
    var n=(points[tri[2]]-points[tri[0]]).cross(points[tri[1]]-points[tri[0]]).normalized()
    var polygon=PackedVector2Array()
    for i in tri:polygon.append(Vector2(points[i].x,points[i].z))
    var pieces=[]
    var interior=min(valid[a],valid[b],valid[c],valid[d])==1
    if interior:
     for i in tri:
      var owner=g.from_world(points[i])
      for direction in g.DIRS:
       if not inside(owner+direction):interior=false
    if interior:
     pieces.append(polygon)
    else:
     var cell=g.from_world((points[tri[0]]+points[tri[1]]+points[tri[2]])/3.)
     for dq in range(-1,2):
      for dr in range(-1,2):
       var h=cell+Vector2i(dq,dr)
       if not inside(h):continue
       var hex=PackedVector2Array()
       for j in 6:
        var corner=g.corner(h,j);hex.append(Vector2(corner.x,corner.z))
       pieces.append_array(Geometry2D.intersect_polygons(polygon,hex))
    for piece in pieces:
     var indices=Geometry2D.triangulate_polygon(piece)
     for index in indices:
      var q=piece[index]
      var origin=points[tri[0]]
      var py=origin.y-(n.x*(q.x-origin.x)+n.z*(q.y-origin.z))/n.y
      var position=Vector3(q.x,py,q.y)
      vertices.append(position);normals.append(n);uvs.append(g.grass_uv(g.from_world(position),position)/3.)
 var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uvs
 var mesh=ArrayMesh.new()
 if not vertices.is_empty():mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 var lowered={};var lowered_vertices=0;var skirt_triangles=0;var support_sites={}
 for key in rock_meshes:
  if is_cancelled():return {"revision":revision,"cancelled":true}
  var source:Mesh=rock_meshes[key];var replacement=ArrayMesh.new();var changed=false
  for surface in source.get_surface_count():
   var arr=source.surface_get_arrays(surface).duplicate(true)
   var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var tags:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV2]
   for i in v.size():
    # Cut tops and the walking surface keep their original positions.
    if tags.is_empty() or tags[i].y<.5 or tags[i].y>1.5:continue
    var p=v[i];var uv=Vector2((p.x-bounds.x)/bounds.z,(p.z-bounds.y)/bounds.w)
    if uv.x<=0 or uv.y<=0 or uv.x>=1 or uv.y>=1:continue
    var k=clampi(int(uv.y*size),0,size-1)*size+clampi(int(uv.x*size),0,size-1)
    var depth=rock_depths[k*4]
    # A foot at the rock boundary still needs support when water is masked inside the rock.
    for oy in range(-3,4):
     for ox in range(-3,4):
      var sample_k=clampi(int(uv.y*size)+oy,0,size-1)*size+clampi(int(uv.x*size)+ox,0,size-1)
      depth=maxf(depth,rock_depths[sample_k*4])
    var weight=1.-smoothstep(water_heights[k]+.15,water_heights[k]+.65,p.y)
    if depth<.002 or weight<=0.:continue
    p.y-=depth*weight;v[i]=p;changed=true;lowered_vertices+=1
   arr[Mesh.ARRAY_VERTEX]=v
   # Terrain meshes use unindexed triangles; recompute normals for extended feet.
   if arr[Mesh.ARRAY_INDEX]==null or arr[Mesh.ARRAY_INDEX].is_empty():
    var rock_normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
    for i in range(0,v.size(),3):
     var n=(v[i+2]-v[i]).cross(v[i+1]-v[i]).normalized()
     for j in 3:
      if tags[i+j].y>.5 and tags[i+j].y<1.5:rock_normals[i+j]=n
    arr[Mesh.ARRAY_NORMAL]=rock_normals
   # Add the same authored rock forms beneath overhangs, rather than stretching
   # their entire silhouette into vertical columns.
   var original=source.surface_get_arrays(surface)
   var ov:PackedVector3Array=original[Mesh.ARRAY_VERTEX]
   var sn:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
   var su:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
   var sc:PackedColorArray=arr[Mesh.ARRAY_COLOR]
   var candidates={}
   for i in ov.size():
    if tags[i].y<.5 or tags[i].y>1.5:continue
    var p=ov[i];var uv=Vector2((p.x-bounds.x)/bounds.z,(p.z-bounds.y)/bounds.w)
    if uv.x<=0 or uv.x>=1 or uv.y<=0 or uv.y>=1:continue
    var k=clampi(int(uv.y*size),0,size-1)*size+clampi(int(uv.x*size),0,size-1)
    if rock_depths[k*4]<.04 or p.y<water_heights[k]+.05 or p.y>water_heights[k]+1.5:continue
    var bucket=Vector2i(roundi(p.x/.45),roundi(p.z/.45))
    if support_sites.has(bucket):continue
    if not candidates.has(bucket) or p.y>candidates[bucket].p.y:candidates[bucket]={"p":p,"k":k}
   for bucket in candidates:
    support_sites[bucket]=true
    var site=candidates[bucket];var p:Vector3=site.p;var k:int=site.k
    var bottom=water_heights[k]-maxf(rock_depths[k*4],float(recipe.settings.depth))-.1
    var top=minf(p.y+.12,water_heights[k]+1.05)
    var template=g.rocks[posmod(bucket.x*73856093+bucket.y*19349663,g.rocks.size())]
    var lo=Vector3(INF,INF,INF);var hi=-lo
    for raw in template.vertices:
     var q=Vector3(raw[0],raw[1],raw[2]);lo=lo.min(q);hi=hi.max(q)
    var rv=[]
    for raw in template.vertices:
     var q=Vector3(raw[0],raw[1],raw[2]);var unit=(q-lo)/(hi-lo)
     rv.append(Vector3(p.x+(unit.x-.5)*.65,lerpf(bottom,top,unit.z),p.z+(unit.y-.5)*.55))
    for triangle in template.triangles:
     var a:Vector3=rv[int(triangle[0])];var b:Vector3=rv[int(triangle[1])];var c:Vector3=rv[int(triangle[2])]
     var n=(c-a).cross(b-a).normalized()
     for q in [a,b,c]:
      v.append(q);sn.append(n);su.append(Vector2(q.x,q.z));tags.append(Vector2(water_heights[k],1.))
      if not sc.is_empty():sc.append(Color(n.x*.5+.5,n.y*.5+.5,n.z*.5+.5,1.))
     skirt_triangles+=1
    changed=true
   arr[Mesh.ARRAY_VERTEX]=v;arr[Mesh.ARRAY_NORMAL]=sn;arr[Mesh.ARRAY_TEX_UV]=su;arr[Mesh.ARRAY_TEX_UV2]=tags
   if not sc.is_empty():arr[Mesh.ARRAY_COLOR]=sc
   arr[Mesh.ARRAY_TANGENT]=null # Shader uses world-space normals; old tangents cannot cover new skirt vertices.
   replacement.add_surface_from_arrays(source.surface_get_primitive_type(surface),arr)
  if changed:lowered[key]=replacement
 return {"rock_channel":rock_depths,"skirt_triangles":skirt_triangles,"lowered":lowered,"lowered_vertices":lowered_vertices,"water_heights":water_heights,"revision":revision,"size":size,"bounds":bounds,"data":data,"heights":heights,"shore":shore,"mesh":mesh,"triangles":vertices.size()/3,"recipe":recipe}
func cleanup():
 for suffix in [".input",".json",".field",".shore"]:
  var path=output_path+suffix
  if FileAccess.file_exists(path):DirAccess.remove_absolute(path)
