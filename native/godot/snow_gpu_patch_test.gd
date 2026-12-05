extends SceneTree
func _initialize():call_deferred("run")
func run():
 var field=preload("res://snow_gpu_field.gd").new();field.prepare(64)
 await process_frame;await RenderingServer.frame_post_draw
 var patch:=PackedInt32Array([0,0x10203040,63,-1,4095,-2147483648,200,0x12345678])
 field.apply(patch)
 await process_frame;await RenderingServer.frame_post_draw
 var bytes:PackedByteArray=field.texture.get_image().get_data()
 var expected:=PackedByteArray();expected.resize(64*64*4);expected.fill(0)
 for j in range(0,patch.size(),2):expected.encode_u32(patch[j]*4,patch[j+1]&0xffffffff)
 assert(bytes==expected,"Sparse GPU field differs from CPU bytes")
 field.apply(PackedInt32Array([0,-1]),true)
 await process_frame;await RenderingServer.frame_post_draw
 bytes=field.texture.get_image().get_data();expected.fill(0);expected.encode_u32(0,0xffffffff)
 assert(bytes==expected,"Clear/patch order incorrect")
 # Deposition and later contact/refill updates can touch the same texel.
 field.apply(PackedInt32Array([0,0x00112233]))
 field.apply(PackedInt32Array([0,-16777216+0x00112233]))
 await process_frame;await RenderingServer.frame_post_draw
 bytes=field.texture.get_image().get_data()
 assert(bytes.decode_u32(0)==0xff112233,"Track update lost to deposition dispatch")
 field.dispose();await process_frame;await RenderingServer.frame_post_draw
 print("SNOW_GPU_PATCH_PASS exact byte equality, edges, alpha, clear ordering, teardown");quit()
