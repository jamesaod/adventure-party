extends RefCounted
# Art rules are deterministic and local to this lab.
const SEED=41723
const GRASS_DENSITY=.24
const TUFT_CANDIDATES=1600
const ROCK_CLUSTERS=7
const SHRUB_CLUSTERS=9
const INK_COLOR=Color("344c3c")
const QUIET_AREA_TARGET="75–85% visually quiet; assess in the rendered view, not as occupied cells."
static func path_offset(x:float,z:float,river_x:float)->float:return x-river_x+5.6+sin(z*.34)*.5
