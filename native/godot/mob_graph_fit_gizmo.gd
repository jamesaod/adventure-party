extends RefCounted
var mode:=""
var shapes:Array=[]
var screen_ring:Node3D
func material(color:Color)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=color;m.no_depth_test=true;return m
func geometry(parent:Node3D,mesh:Mesh,color:Color)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=material(color);n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(n);return n
func rebuild(t):
 mode=t.fit_mode;shapes.clear();screen_ring=null
 for c in t.fit_axes.get_children():c.free()
 t.fit_axes.mesh=ArrayMesh.new()
 if mode=="none":return
 for axis in 3:
  var direction:=Vector3.ZERO;direction[axis]=1
  var color:Color=[Color("f25959"),Color("67e56a"),Color("559aff")][axis]
  if mode=="rotate":
   var torus:=TorusMesh.new();torus.inner_radius=.975;torus.outer_radius=1.025;torus.rings=128;torus.ring_segments=12
   var ring=geometry(t.fit_axes,torus,color);ring.quaternion=Quaternion(Vector3.UP,direction)
   var points:Array=[]
   for i in 129:points.append(ring.quaternion*Vector3(cos(TAU*i/128),0,sin(TAU*i/128)))
   shapes.append({"kind":"ring","axis":axis,"points":points})
  else:
   var cylinder:=CylinderMesh.new();cylinder.top_radius=.015;cylinder.bottom_radius=.015;cylinder.height=.85
   var shaft=geometry(t.fit_axes,cylinder,color);shaft.quaternion=Quaternion(Vector3.UP,direction);shaft.position=direction*.425
   var cone:=CylinderMesh.new();cone.top_radius=0;cone.bottom_radius=.065;cone.height=.18
   var arrow=geometry(t.fit_axes,cone,color);arrow.quaternion=shaft.quaternion;arrow.position=direction*.94
   shapes.append({"kind":"axis","axis":axis,"points":[Vector3.ZERO,direction]})
   var plane:=BoxMesh.new();var extent:=Vector3(.22,.22,.22);extent[axis]=.006;plane.size=extent
   var panel=geometry(t.fit_axes,plane,color);var center:=Vector3(.30,.30,.30);center[axis]=0;panel.position=center
   shapes.append({"kind":"plane","axis":axis,"center":center})
 if mode=="rotate":
  var torus:=TorusMesh.new();torus.inner_radius=1.18;torus.outer_radius=1.21;torus.rings=128;torus.ring_segments=8
  screen_ring=geometry(t.fit_axes,torus,Color("eeeeee"))
 else:
  var box:=BoxMesh.new();box.size=Vector3.ONE*.13;geometry(t.fit_axes,box,Color.WHITE)
func update(t):
 if mode!=t.fit_mode:rebuild(t)
 if is_instance_valid(screen_ring):screen_ring.global_basis=Basis(Quaternion(Vector3.UP,t.editor.camera.global_basis.z)).scaled(t.fit_axes.global_basis.get_scale())
func pick(t,p:Vector2)->Dictionary:
 var camera:Camera3D=t.editor.camera;var best:=12.0*2;var found:Dictionary={}
 var origin:Vector2=camera.unproject_position(t.fit_axes.global_position)
 if mode=="move" and p.distance_to(origin)<14:return {"kind":"screen","axis":-1}
 for shape in shapes:
  if shape.kind=="plane":
   var normal:Vector3=t.fit_axes.global_basis[shape.axis].normalized()
   var hit=Plane(normal,t.fit_axes.global_position).intersects_ray(camera.project_ray_origin(p),camera.project_ray_normal(p))
   if hit==null:continue
   var local:Vector3=t.fit_axes.to_local(hit)-shape.center
   local[shape.axis]=0
   if maxf(absf(local.x),maxf(absf(local.y),absf(local.z)))<.12:return shape
  else:
   var points:Array=shape.points
   for i in points.size()-1:
    var a:Vector2=camera.unproject_position(t.fit_axes.to_global(points[i]));var b:Vector2=camera.unproject_position(t.fit_axes.to_global(points[i+1]))
    var distance:=p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))
    if distance<best:best=distance;found=shape
 if mode=="rotate" and is_instance_valid(screen_ring):
  for i in 128:
   var a:Vector2=camera.unproject_position(screen_ring.to_global(Vector3(cos(TAU*i/128),0,sin(TAU*i/128))*1.195))
   var b:Vector2=camera.unproject_position(screen_ring.to_global(Vector3(cos(TAU*(i+1)/128),0,sin(TAU*(i+1)/128))*1.195))
   var distance:=p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))
   if distance<best:best=distance;found={"kind":"screen_ring","axis":-1}
  if found.is_empty() and p.distance_to(origin)<camera.unproject_position(t.fit_axes.to_global(Vector3.RIGHT)).distance_to(origin)*.8:return {"kind":"free","axis":-1}
 return found
