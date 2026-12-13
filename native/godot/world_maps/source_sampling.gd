extends RefCounted
# Native implementation of the source generator's arithmetic and sampling rules.
const MASK=0xffffffff
static func f32(x:float)->float:return PackedFloat32Array([x])[0]
static func rot(x:int,k:int)->int:return ((x<<k)|(x>>(32-k)))&MASK
static func finish(a:int,b:int,c:int)->int:
 c=((c^b)-rot(b,14))&MASK;a=((a^c)-rot(c,11))&MASK;b=((b^a)-rot(a,25))&MASK
 c=((c^b)-rot(b,16))&MASK;a=((a^c)-rot(c,4))&MASK;b=((b^a)-rot(a,14))&MASK
 return ((c^b)-rot(b,24))&MASK
static func hash2(x:int,y:int)->int:
 var s=(0xdeadbeef+21)&MASK;return finish((s+x)&MASK,(s+y)&MASK,s)
static func hash3(x:int,y:int,z:int)->int:
 var s=(0xdeadbeef+25)&MASK;return finish((s+x)&MASK,(s+y)&MASK,(s+z)&MASK)
static func float_bits(x:float)->int:
 var bytes=PackedByteArray();bytes.resize(4);bytes.encode_float(0,x);return bytes.decode_u32(0)
static func point_id(bary:Vector3,index:int)->int:
 var value=hash2(hash3(float_bits(bary.x),float_bits(bary.y),float_bits(bary.z)),index)
 return value if value<0x80000000 else value-0x100000000
static func field(id:int,seed:int,lo:float,hi:float)->float:
 var t=f32(f32(float(hash2(seed,id)))/f32(4294967295.))
 return f32(f32(t*f32(hi-lo))+lo)
var state:int
func _init(seed:int=0):state=((seed&0xffffffff)<<16)|0x330e
func next()->float:
 state=(state*0x5deece66d+11)&0xffffffffffff
 return f32(f32(float(state>>17))/2147483648.)
func count(value:float)->int:
 return int(value)+int(f32(value-floorf(value))>next())
func barycentric()->Vector3:
 var a=next();var b=next()
 if f32(a+b)>1.:a=f32(1.-a);b=f32(1.-b)
 return Vector3(a,b,f32(f32(1.-a)-b))

