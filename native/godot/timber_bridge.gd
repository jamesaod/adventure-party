extends RefCounted

# Outdoor test crossing along the q axis. Stations are shared by the planks,
# the deck collider and continuous actor grounding.
const WEST=1
const EAST=5
const HALF_WIDTH=0.81
const COUNT=32
var stations:=PackedVector2Array()

func setup(world:Callable,ground:Callable):
 var start:float=world.call(Vector2i(WEST,0)).x
 var finish:float=world.call(Vector2i(EAST,0)).x
 var left:float=ground.call(start,0.0)
 var right:float=ground.call(finish,0.0)
 for i in COUNT+1:
  var t:=float(i)/COUNT
  var x:=lerpf(start,finish,t)
  var y:=lerpf(left,right,t)+1.44*t*(1.0-t)
  for z in [-HALF_WIDTH,0.0,HALF_WIDTH]:
   y=maxf(y,ground.call(x,z))
  stations.append(Vector2(x,y+.009))

func contains(x:float,z:float)->bool:
 return absf(z)<=HALF_WIDTH and x>=stations[0].x and x<=stations[-1].x

func height(x:float)->float:
 var u:=clampf((x-stations[0].x)*COUNT/(stations[-1].x-stations[0].x),0,COUNT)
 var i:=mini(int(u),COUNT-1)
 return lerpf(stations[i].y,stations[i+1].y,u-i)

static func crosses_rail(a:Vector2i,b:Vector2i)->bool:
 return a.y!=b.y and ((a.y==0 and a.x>WEST and a.x<EAST) or (b.y==0 and b.x>WEST and b.x<EAST))

func beam(parts:Array,a:Vector3,b:Vector3,h:float,w:float,color:Color):
 var axis:=(b-a).normalized()
 var side:=axis.cross(Vector3.UP if absf(axis.y)<.99 else Vector3.BACK).normalized()
 parts.append([Transform3D(Basis(b-a,side.cross(axis)*h,side*w),(a+b)*.5),color])

func build()->Node3D:
 var root:=StaticBody3D.new()
 root.name="MillbrookFootbridge"
 var snow:=preload("res://bridge_snow.gd").new()
 var parts:=[]
 var faces:=PackedVector3Array()
 var rng:=RandomNumberGenerator.new()
 rng.seed=319
 var oak:=Color(.34,.175,.078)
 var dark:=Color(.16,.072,.034)
 for i in COUNT:
  var a:=stations[i];var b:=stations[i+1]
  var p:=Vector3(a.x,a.y,-HALF_WIDTH);var q:=Vector3(b.x,b.y,-HALF_WIDTH)
  var span:=Vector3.BACK*HALF_WIDTH*2
  snow.deck_segment(p,q,span,i==0,i==COUNT-1)
  faces.append_array(PackedVector3Array([p,q,q+span,p,q+span,p+span]))
  var width:=2*HALF_WIDTH+rng.randf_range(.0,.09)
  var center:=(p+q+span)*.5-Vector3.UP*.048
  parts.append([Transform3D(Basis(Vector3.BACK*width,Vector3.UP*.096,p-q),center),oak*rng.randf_range(.78,1.26)])
  for s in [-1,1]:
   var nail:=center+Vector3(0,.048,s*.57)
   beam(parts,nail,nail+Vector3.UP*.006,.027,.027,Color(.05,.042,.032))
   if i%4==0:
    var base:=Vector3(a.x,a.y-.14,s*.59)
    beam(parts,base,Vector3(stations[i+4].x,stations[i+4].y-.14,s*.59),.16,.14,dark)
 for s in [-1,1]:
  var last:=Vector3.ZERO
  for i in range(2,COUNT,4):
   var post:=Vector3(stations[i].x,stations[i].y,s*.738)
   var top:=post+Vector3.UP*rng.randf_range(.56,.62)
   beam(parts,Vector3(post.x,-1.5,post.z),top,.123,.123,dark*1.28)
   snow.post_cap(top)
   if i>2:
    for rise in [.23,.48]:
     beam(parts,last+Vector3.UP*rise,post+Vector3.UP*rise,.084,.077,oak*.78)
     var lip:Vector3=Vector3.UP*(rise+.042)
     snow.strip(last+lip,post+lip,.076,.058 if rise>.3 else .018)
   last=post
 var shape:=ConcavePolygonShape3D.new()
 shape.backface_collision=true
 shape.set_faces(faces)
 var collider:=CollisionShape3D.new()
 collider.shape=shape
 root.add_child(collider)
 var wood:=ShaderMaterial.new()
 wood.shader=preload("res://bridge_wood.gdshader")
 var box:=BoxMesh.new()
 box.material=wood
 var batch:=MultiMesh.new()
 batch.transform_format=MultiMesh.TRANSFORM_3D
 batch.use_colors=true
 batch.mesh=box
 batch.instance_count=parts.size()
 for i in parts.size():
  batch.set_instance_transform(i,parts[i][0])
  batch.set_instance_color(i,parts[i][1])
 var mesh:=MultiMeshInstance3D.new()
 mesh.multimesh=batch
 root.add_child(mesh)
 snow.finish()
 root.add_child(snow)
 return root
