import bpy,sys,json,zipfile,hashlib
from pathlib import Path
from mathutils import Vector
root=Path(sys.argv[sys.argv.index('--')+1]).resolve(); scratch=root/'work/meshy-weapons-1'
report={}
for kind,archive in [('longbow-1',Path('C:/Users/james/Downloads/Meshy_AI_fantasy_longbow_lowpoly_20261123_texture_fbx.zip'))]:
 out=scratch/kind;out.mkdir(parents=True,exist_ok=True)
 with zipfile.ZipFile(archive) as z:
  for member in z.infolist():
   target=(out/member.filename).resolve()
   if not target.is_relative_to(out.resolve()):raise ValueError('Unsafe archive path')
  for member in z.infolist():
   if not member.is_dir():(out/Path(member.filename).name).write_bytes(z.read(member))
 bpy.ops.wm.read_factory_settings(use_empty=True)
 fbx=next(out.rglob('*.fbx'));bpy.ops.import_scene.fbx(filepath=str(fbx))
 objects=[o for o in bpy.context.scene.objects if o.type=='MESH']
 points=[o.matrix_world@v.co for o in objects for v in o.data.vertices]
 lo=Vector([min(p[i] for p in points) for i in range(3)]);hi=Vector([max(p[i] for p in points) for i in range(3)])
 print('SOURCE_BOUNDS',kind,list(lo),list(hi),flush=True)
 # Blender Z up -> glTF Y up. Keep source orientation and normalize height.
 center=(lo+hi)/2;center.z=lo.z; height=hi.z-lo.z
 for o in objects:
  transform=o.matrix_world.copy()
  for v in o.data.vertices:v.co=(transform@v.co-center)/height
  o.matrix_world.identity()
 mat=bpy.data.materials.new(kind);mat.use_nodes=True;n=mat.node_tree.nodes;l=mat.node_tree.links;p=n.get('Principled BSDF')
 base=fbx.with_suffix('.png')
 for suffix,socket in [('', 'Base Color'),('_roughness','Roughness'),('_metallic','Metallic'),('_normal','Normal')]:
  path=fbx.with_name(fbx.stem+suffix+'.png');im=bpy.data.images.load(str(path),check_existing=False)
  im.colorspace_settings.name='sRGB' if not suffix else 'Non-Color'
  _ = im.pixels[0] # Load source pixels; retain original resolution.
  tex=n.new('ShaderNodeTexImage');tex.image=im
  if suffix=='_normal':
   normal=n.new('ShaderNodeNormalMap');l.new(tex.outputs['Color'],normal.inputs['Color']);l.new(normal.outputs['Normal'],p.inputs[socket])
  else:l.new(tex.outputs['Color'],p.inputs[socket])
 triangles=0
 for o in objects:
  o.data.materials.clear();o.data.materials.append(mat);o.data.calc_loop_triangles();triangles+=len(o.data.loop_triangles)
 # Estimate shaft center at the grip and endpoints; bend in the bow's existing plane.
 bow=max(objects,key=lambda o:len(o.data.vertices))
 def section(z):
  pts=[v.co for v in bow.data.vertices if abs(v.co.z-z)<.012]
  if not pts:pts=[min(bow.data.vertices,key=lambda v:abs(v.co.z-z)).co]
  return sum(pts,Vector())/len(pts)
 rest=[section(.005),section(.995)];mid=section(.5)
 direction=(rest[0]+rest[1])/2-mid;direction.z=0
 if direction.length<.001:raise ValueError('Cannot determine bow bend plane')
 direction.normalize()
 bow.shape_key_add(name='Basis');draw=bow.shape_key_add(name='Draw')
 for v in draw.data:
  t=(v.co.z-.5)*2; amount=abs(t)**2
  v.co+=direction*(.12*amount);v.co.z-=.065*t*abs(t)
 def bend(p):
  p=p.copy();t=(p.z-.5)*2;p+=direction*(.12*abs(t)**2);p.z-=.065*t*abs(t);return p
 def gltf(p):return [p.x,p.z,-p.y]
 bow['bowStringAnchors']=json.dumps({'rest':[gltf(p) for p in rest],'drawn':[gltf(bend(p)) for p in rest]})
 print('BOW_ANCHORS',bow['bowStringAnchors'],flush=True)
 dest=root/f'assets/models/weapons/meshy-1/{kind}.glb';dest.parent.mkdir(parents=True,exist_ok=True)
 bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',export_yup=True,export_animations=False,export_extras=True)
 points=[v.co for o in objects for v in o.data.vertices]
 mn=[min(p[i] for p in points) for i in range(3)];mx=[max(p[i] for p in points) for i in range(3)]
 report[kind]={'bytes':dest.stat().st_size,'sha256':hashlib.sha256(dest.read_bytes()).hexdigest(),'triangles':triangles,'textureResolution':list(im.size),'bounds':{'min':[mn[0],mn[2],-mx[1]],'max':[mx[0],mx[2],-mn[1]]},'originalFilename':archive.name,'originalBytes':archive.stat().st_size,'originalSha256':hashlib.sha256(archive.read_bytes()).hexdigest()}
(root/'work/meshy-weapons-1/longbow-report.json').write_text(json.dumps(report,indent=2));print(json.dumps(report),flush=True)


