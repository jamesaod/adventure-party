# Traveling grass wind — 7 December 2026

Replaces repeating sine-wave gusts with a shared, world-space two-scale field. Inspired by Sucker Punch's two-layer scrolling gust description: https://blog.playstation.com/?p=345372 . This is an adaptation, not their implementation.

A seeded 256-square seamless FastNoiseLite texture is generated once and reused. Broad sampling spans 64 world units, moving along (0.8,0.6) at 1.8 units/sec. Fine sampling spans 13 units at 2.4 units/sec. Texture detail creates irregular gust patches; broad pressure drives bending, with smaller lateral ripple and per-position flutter. Wind intensity scales bend amplitude, including zero. Velocity remains fixed to avoid phase jumps when adjusting intensity. No per-blade CPU update, texture regeneration per frame, new geometry or extra render pass. Two texture fetches per vertex replace previous gust math; GPU timing remains unmeasured.

Original/cards/blades/shell grass share wind.gdshaderinc; fresh and restored alternatives use the same field with their existing strength controls and geometry. Persistent trail masks are untouched. Shared grass lowering and restored-cover length limiting reduce stretching. Fresh grass retains its existing curved blade construction. The field uses the cloud drift's direction but is independent of cloud density. Trees are unchanged in this pass.

Verification: grass_wind_test.gd renders the field at two times and checks spatial/time variation, exercises actual WeatherWIND control at 0/100/50, then renders all alternate shader variants and verifies persistent grass history via the existing trail fixture. Passed without shader/runtime errors; existing debugger-port-in-use diagnostic remains unrelated. User visual tuning pending. Build scope identifies traveling gusts; prior executable retained for comparison.

ROLLED BACK at user request: reported approximately 3 FPS. All traveling-wind shaders, global texture and resource setup removed; prior sine/noise formulas restored. Earlier functional tests did not establish acceptable GPU performance. Do not reintroduce this implementation.
