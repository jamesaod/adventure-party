# Corpse occupancy and ranged blood

Corpse settlement selects the death variant once, then measures its cached final
support geometry at the chosen facing. Reservations use that footprint's center
and conservative radius instead of the old standing origin and height estimate.
Candidate root positions still obey map bounds, blocked cells and blocked edges.
Search prefers positions clear of corpse footprints and living-unit hexes/body
clearance. When no fully clear candidate exists within the bounded search, it
minimizes corpse overlap first, then prefers avoiding living units. Giants use
the same bounded search. Combat cells and living actors are never moved.

Ranged impact blood reverses the incoming projectile tangent: it sprays out of
the entry side toward the source. Melee keeps its existing weapon tangent.
Blood albedo is now dark red (.16,.003,.006 linear), with roughness .65 and
specular .12. Normal scene lighting still applies; color remains visual QA.

Native regression verifies living-unit preference, blocked fallback, final-pose
separation, a second unit dying at an existing settled corpse origin, actual
ranged-impact spray direction, idempotence, and encounter teardown.
