extends SceneTree
func _initialize():call_deferred("run")
func run():
 var caps=load("res://bare_tree_snow.gd").new();root.add_child(caps)
 var previous:=0.
 for radius in [.005,.025,.1,.25]:
  var source:=MeshInstance3D.new();var cylinder:=CylinderMesh.new()
  cylinder.top_radius=radius;cylinder.bottom_radius=radius;cylinder.height=2.;cylinder.radial_segments=16
  source.mesh=cylinder;root.add_child(source);source.rotation.z=PI*.5
  var result=caps.build_cap(source,0);assert(result!=null)
  var uvs:PackedVector2Array=result.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
  var capacity:=0.
  for uv in uvs:capacity=maxf(capacity,uv.x)
  assert(capacity>=previous);assert(capacity>previous or previous>=.04499);assert(capacity<=.045001)
  print("DIAMETER_CAPACITY ",radius*2.," -> ",capacity);previous=capacity
  source.queue_free()
 var flat:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(.4,2.);flat.mesh=plane;root.add_child(flat)
 var flat_cap=caps.build_cap(flat,0);assert(flat_cap!=null)
 assert(flat_cap.surface_get_array_len(0)>0)
 print("PLANAR_BRANCH_COVERAGE_PASS")
 print("DIAMETER_CAPACITY_PASS");quit()
