# Production-map migration: G010

The encounter setup now offers **Old Tollhouse — closed-door encounter** alongside the validation field. This imports the checked-in `data/exploration/old-tollhouse.json`, using the browser's `terrainForEncounter` at encounter entry (3,6), radius-five cell crop and production 64/31.5 tactical projection. It is an encounter slice, not the complete exploration map.

## Authority and ownership

`scripts/build-godot-map.mjs` runs the existing browser converter and extracted production wall/visibility functions. It exports floor polygons, actual wall and closed-door segments, floor-domain membership, wall-cut blocked hexes, blocked adjacent steps and per-origin architectural visibility polygons. Map and rule hashes accompany the generated artifact. The regular native launcher rebuilds it; generated artifacts stay out of Git. The source map and browser runtime are unchanged.

`production_map.gd` consumes this immutable geometry. Movement retains native occupied-cell checks, movement budgets and the previously verified wading rules; this indoor map is dry. Deployment picks distinct cells in the entry's reachable component, ordered toward the party entry and authored encounter spawn. It does not impose the validation field's artificial ten-hex separation. Custom native group counts remain supported; production campaign/player persistence and saved encounter survivors are not migrated.

Architectural visibility uses the browser's actual thick-wall visibility polygons, not just thin-line collision. Projectile blocking separately retains the browser's centerline rule. Friendly observers determine visible enemy actors and floor patches. CPU visibility also gates native targeting and the baseline AI's knowledge. Camera rotation does not change these queries. The offline visibility calculation uses bounds enclosing the entire encounter, avoiding viewport-limited gameplay sight.

`production_map_view.gd` draws authored floor boundaries and wall/door positions. Floor patches are clipped and triangulated once. Visibility shading updates on unit state changes, not every rendered frame. Actors retain their own skeletons, animation clocks and equipment; the existing actor pipeline is unchanged.

## Verification

`production_map_test.gd` checks native polygon containment and projectile intersection against 62,001 browser-derived origin/target pairs, plus 27,401 movement costs over all 249 legal origins and 48 distinct legal deployments. The reference movement flood uses the production wall-step query directly, independently of exported native blocked edges. JSON domain lookup uses string keys to avoid numeric array comparison differences after parsing.

`production_map_view_test.gd` exercises live map loading, hidden-target rejection, animated movement, rotation and teardown under Vulkan. Both tests are required by `scripts/run-godot.mjs` test modes, with explicit success markers and rejection of script errors. The existing movement, initiative, melee, ranged, independent animation/death, AI, UI and repeated teardown gates continue to run.

## Deliberate remaining scope

- Doors are closed and static. No native door interaction or visibility/nav invalidation for opening doors yet. Regenerate the artifact when source geometry changes; do not modify walls at runtime with stale polygons.
- Materials are simple native colors; original stone artwork, torches, ceilings/cutaways and illumination are not yet migrated. Wall presentation does not yet implement the browser's unseen-wall shading. This is not visual parity with the browser map.
- No Darkness, fog, invisibility, spell illumination, persistent explored-state, variable footprint sizes or alternate map schemas are supported in this slice. The current two production unit definitions use single-hex footprints.
- The existing bounded native enemy policy is still a baseline, not the full browser tactical decision system. It may wait when no enemy is visible and does not explore unseen rooms.
- Sight refresh occurs at completed action boundaries; continuous visibility during an animated step still needs a separate visual-position adapter. Command state remains authoritative and no extra per-frame rule loop was added.

Next map increment: dynamic doors with atomic movement/sight invalidation and tests, followed by the production lighting/visibility layers and wall presentation. Do not silently enable unsupported map features by falling back to validation-field rules.
