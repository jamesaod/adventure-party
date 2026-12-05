# Giant rock studio

Open http://127.0.0.1:8276/giant-rock-test.html . The frame hosts production walking, pathfinding, pickup and throw animations; the round scheduler is held by terrainLab mode.

## Physics prototype — November 20, 2026

The studio opts into Rapier 0.17.3 (local vendored JS/WASM). Ordinary combat is unchanged pending visual approval. A fixed 120 Hz simulation is calculated once per throw and interpolated through the existing combat presentation loop. Each boulder has a sampled convex hull from its authored geometry. No per-frame mesh collision or additional permanent animation loop.

Release position and quaternion come from the rendered hand attachment, corrected out of view rotation. Recent hand rotation contributes to angular velocity with adjustable forward tumble. Analytic launch velocity targets the selected ground point. Ground friction, restitution, damping, CCD and hull contact produce landing and settling. The two-hex maximum uses controlled braking, not unconstrained physics. Final orientation and subhex resting position are retained; no unwinding or snapping to a stable-face preset. The simulation world is disposed after baking. Sleeping ends the trajectory; a 15-second bound prevents runaway simulation.

Randomize creates five spaced, reachable candidate rock sites. Pick up rock selects a specific instance; Boulder selects its mesh variant. Starting facing tests initial turns. Target direction and distance select a marked ground point; wall and tree choices show simple collision proxies at that point. These are intentional test obstacles, not full map collision. Existing terrain trees/walls affect walking, but the isolated throwing physics currently includes a flat ground plane, the selected proxy, nearby tree-trunk proxies and other ground boulders. It does not yet simulate slopes, water, architectural wall geometry, or unit damage. Combat rules still use the existing implementation outside this studio.

Reset when idle restores the same layout for comparison; while running it reloads the frame to cancel safely. Randomize explicitly changes layout. Separate pickup and throw buttons allow changing target while holding. Out-of-map and over-ten-hex targets report errors. Sound cues use the supplied flight/impact MP3s; positive delays are after release/contact. Save tuning persists slider values locally. Release defaults to 43%, pickup and throw speed to 50%.

Validation: fixed-step repeatability, four headings, normalized rotations, stable settling, roll budget and obstacle collision pass in scripts/test-boulder-physics.mjs. Existing combat-boulder and startup tests pass. Headless Chrome completed production walking/pickup followed by the new physics flight and settling; both audio cues played. Visual and listening acceptance remain with James. No push or deployment.

Map-click targeting: left-click a ground hex while idle or holding a rock to place the target without moving the camera or issuing a combat move. Uses the production inverse projection, including zoom and rotation. Changing target kind preserves the clicked location; changing direction/distance returns to directional placement. Clicks during playback are ignored. Existing throw-range checks still apply.

Pickup handoff fix: the action records the boulder's original ground pose relative to the giant. The rendered attachment now consumes gripBlend with a smoothstep position/quaternion blend from that fixed ground pose to the moving palm. Each sample restores the authored grip first to prevent cumulative drift; full grip is retained for holding and throwing. The blend occupies the existing 15% of pickup duration after the contact slider.

Repeat-throw fix: clear the prior resting-position override on release, and only use physicsGround for grounded rocks. Otherwise a second throw can animate vertically above its old rest point and teleport on landing. The studio now displays a cyan 10-hex range perimeter calculated from the giant footprint using the same hex-distance rule as throws; projection follows camera zoom/rotation.

Automatic arc (default): extra apex height smoothly increases from 0 at one hex, .2m at two, .7m at four, 2m at seven, to 4m at ten. Uses actual hand-to-target horizontal distance and release height to solve initial velocity/time under gravity. Loft multiplier adjusts the curve; manual duration remains an explicit override. Both are saved with local tuning. Existing combat default trajectories are unchanged.

Whoosh rule: actual release-to-target horizontal distance (metres / 3.048), silent at <=3 hexes, linear gain from 3 to 6, full configured volume at >=6. First collision cancels delayed flight audio and fades active flight audio in ~80ms, regardless of impact-sound delay. Impact volume is unchanged. Preview flight remains full configured volume for auditioning.

Pickup projection correction: the ground and actor renderers have separate calibrated frame/camera origins. The blend start now converts the original map-screen boulder center through the actor camera, preserving screen position at handoff. The direct draw supplies its actual anchor and dimensions; held-boulder bounds are expanded to avoid clipping during the approach. Shared combat regressions pass; visual acceptance remains with the user.

Pickup dirt/dust restored: 800-particle bounded pool, original lab soft brown dust shader plus heavier grit, source follows the actual blended rock position. Particles fall to its corrected ground plane and all pickup dust tapers out within half a second after pickup finishes. Existing impact dust remains. No extra animation loop.
