# Stream flow and submerged sediment

The ordered stream path defines downstream from its first point (-1,-40) toward
its last (5,40). Local direction interpolates neighboring path tangents, choosing
the closest segment; speed uses the stream setting and diminishes toward shallow
banks. This is a presentation current, not a fluid solver or movement modifier.

The mud foot-contact signal emits four soft instanced puffs per planted/sliding
contact in submerged terrain. They drift with the local current, spread gently,
rise slowly and disperse in 2.5–4 seconds. Persistent footprints are unchanged.
The pool is bounded to 256 quads; idle clouds consume no processing. Current
velocity is reevaluated during travel so clouds follow bends. Dry-bank entry is
rejected. Sizes derive from the cached foot dimensions and are capped.

Every fragment samples the stream's existing channel texture and uses the exact
water vertex equation, including its small blue-channel variation. Fragments at
or above the water level, and outside water, are discarded. Surface proximity
and scene depth soften intersections. The separate water surface remains intact.

--stream-sediment-test verifies path ordering, signal integration, downstream
travel, CPU center height, dry exclusion, pool bounds and expiry. A framebuffer
capture verifies the visible effect; shader fragment clipping is authoritative
for the whole billboard rather than only its center. User visual QA remains.

Soft-shadow revision: replaced alpha-hashed shadow-map casting with separate
instanced oval contact shadows on the streambed. Smooth radial transparency and
cloud age/height control opacity. These are an artistic contact-shadow approximation,
not sun-projected volumetric shadows. No cloud casts into the shadow atlas.
