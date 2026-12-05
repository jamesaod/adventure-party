extends RefCounted
# Trial-only presentation profiles. Uses original eligible root positions, never navigation.
const NAMES=["Original", "Short field", "Meadow", "Woodland"]
static func rank(x: float,z: float) -> float:
 return fposmod(sin(x*127.1+z*311.7)*43758.5453,1.0)
static func patch(x: float,z: float) -> float:
 return clampf(0.5+0.25*sin(x*0.71+sin(z*0.39))+0.25*sin(z*0.83-x*0.21),0,1)
static func canopy(x: float,z: float,trees: Array) -> float:
 var result:=0.0
 for site in trees:
  result=maxf(result,1.0-smoothstep(1.2,4.5,Vector2(x,z).distance_to(Vector2(site.x,site.z))))
 return result
static func density(mode: int,p: float,cover: float) -> float:
 if mode==1:return 0.28
 if mode==2:return lerpf(0.05,0.32,smoothstep(0.3,0.7,p))
 if mode==3:return lerpf(0.22,0.035,cover)
 return 1.0
static func height(mode: int,p: float,cover: float) -> float:
 if mode==1:return 0.16
 if mode==2:return lerpf(0.13,0.29,smoothstep(0.3,0.7,p))
 if mode==3:return lerpf(0.16,0.12,cover)
 return 0.22
static func visible_fraction(mode: int,camera_size: float,pixels: float) -> float:
 if mode==0:return 1.0
 # Orthographic size, not camera distance. Keep a stable nested subset per chunk.
 var blade_pixels:=0.20*pixels/maxf(camera_size,0.01)
 return clampf(pow(blade_pixels/7.0,1.3),0.12,1.0)
