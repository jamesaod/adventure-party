# Run from repository root with Blender --background --python this_file.
# Requires the original Human Melee Animations.zip in the user's Downloads.
import zipfile
from pathlib import Path
out=Path('work/weapon-size-reference');out.mkdir(parents=True,exist_ok=True)
with zipfile.ZipFile(Path.home()/'Downloads/Human Melee Animations.zip') as archive:
 name='Animations/Male/Combat/Polearm/HumanM@CombatIdlePolearm01.fbx'
 (out/Path(name).name).write_bytes(archive.read(name))
import bpy,json
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=bpy.path.abspath("//work/weapon-size-reference/HumanM@CombatIdlePolearm01.fbx"))
a=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE');bpy.context.scene.frame_set(1)
for side in ['R','L']:
 h=a.pose.bones['B-hand.'+side];p=a.pose.bones['B-handProp.'+side]
 print(side,'prop relative hand',list((h.matrix.inverted()@p.matrix).translation),'axes',[(p.matrix.to_3x3()@Vector(v)).normalized()[:] for v in [(1,0,0),(0,1,0),(0,0,1)]])
 print('fingers',[(b.name,list(h.matrix.inverted()@b.head)) for b in a.pose.bones if side in b.name and any(w in b.name for w in ['indexFinger01','pinky01','middleFinger01'])])
print('between hands',list((a.pose.bones['B-handProp.L'].head-a.pose.bones['B-handProp.R'].head).normalized()))

from mathutils import Matrix
out={}
for side in ['R','L']:
 h=a.pose.bones['B-hand.'+side];prop=a.pose.bones['B-handProp.'+side]
 pts=[h.matrix.inverted()@a.pose.bones['B-'+f+'01.'+side].head for f in ['indexFinger','middleFinger','ringFinger','pinky']]
 center=sum(pts,Vector())/4
 y=(pts[0]-pts[3]).normalized();x=(center-y*center.dot(y)).normalized();z=x.cross(y).normalized();frame=Matrix((x,y,z)).transposed()
 local=h.matrix.inverted()@prop.matrix
 out['right' if side=='R' else 'left']={'position':list(frame.transposed()@local.translation/center.length),'rotationColumns':[list(frame.transposed()@local.to_3x3().col[i].normalized()) for i in range(3)]}
out['supportSpacingMetres']=(a.matrix_world@a.pose.bones['B-handProp.L'].head-a.matrix_world@a.pose.bones['B-handProp.R'].head).length
open('data/kevin-reference-grip.json','w').write(json.dumps(out,indent=2))
print('REFERENCE',json.dumps(out))
