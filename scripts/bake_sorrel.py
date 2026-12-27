"""Run Blender in background with -- path/to/shrub_sorrel_01_1k.gltf (and adjacent .bin)."""
import bpy, sys
from pathlib import Path
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=sys.argv[-1])
bpy.ops.object.select_all(action='DESELECT')
for obj in list(bpy.context.scene.objects):
    if obj.type!='MESH' or obj.name[-2:] not in ('_b','_a','_e'):
        continue
    obj.select_set(True)
    obj.location=(0,0,0)
    obj.data.materials.clear()
    mod=obj.modifiers.new('Simplify','DECIMATE')
    mod.ratio=.45
    bpy.context.view_layer.objects.active=obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    print(obj.name,len(obj.data.polygons))
out=Path(__file__).resolve().parents[1]/'native/godot/sorrel/rosettes.glb'
bpy.ops.export_scene.gltf(filepath=str(out),use_selection=True,export_materials='NONE',export_tangents=True)
