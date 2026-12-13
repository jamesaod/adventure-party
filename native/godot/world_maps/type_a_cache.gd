extends RefCounted
static func fill(tree:SceneTree,material:ShaderMaterial,lo:Vector3,hi:Vector3,resolution:int=2048):
 var ranges=[Vector4(lo.x,lo.y,hi.x-lo.x,hi.y-lo.y),Vector4(lo.x,lo.z,hi.x-lo.x,hi.z-lo.z),Vector4(lo.y,lo.z,hi.y-lo.y,hi.z-lo.z)]
 var vp=SubViewport.new();vp.use_hdr_2d=true;vp.transparent_bg=true;vp.render_target_update_mode=SubViewport.UPDATE_DISABLED;tree.root.add_child(vp)
 var rect=ColorRect.new();vp.add_child(rect)
 var mat=ShaderMaterial.new();mat.shader=load("res://world_maps/type_a_cache.gdshader");rect.material=mat
 for pair in [["stone","stone_color"],["moss_tint","moss_color"]]:
  var tint=material.get_shader_parameter(pair[1])
  if tint is Vector4:mat.set_shader_parameter(pair[0],Vector3(tint.x,tint.y,tint.z))
  elif tint is Color:mat.set_shader_parameter(pair[0],Vector3(tint.r,tint.g,tint.b))
 # Canvas blending must not premultiply the packed roughness channel.
 var bytes=0
 for plane in range(3):
  var bounds=ranges[plane];var max_side=maxf(bounds.z,bounds.w)
  vp.size=Vector2i(maxi(128,int(ceil(resolution*bounds.z/max_side))),maxi(128,int(ceil(resolution*bounds.w/max_side))));rect.size=vp.size
  mat.set_shader_parameter("bounds_min",Vector2(bounds.x,bounds.y));mat.set_shader_parameter("bounds_extent",Vector2(bounds.z,bounds.w))
  material.set_shader_parameter("cache_bounds_%d"%plane,bounds)
  for channel in range(2):
   mat.set_shader_parameter("channel",channel)
   vp.render_target_update_mode=SubViewport.UPDATE_ONCE
   await tree.process_frame;await RenderingServer.frame_post_draw
   var im=vp.get_texture().get_image()
   im.generate_mipmaps()
   bytes+=im.get_data_size()
   material.set_shader_parameter("cache_%d_%d"%[plane,channel],ImageTexture.create_from_image(im))
 tree.root.remove_child(vp);vp.queue_free()
 material.set_shader_parameter("use_material_cache",true)
 print("TYPE_A_CACHE_BYTES=",bytes)
 return bytes
