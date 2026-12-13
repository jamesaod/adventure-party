# Cloud performance assessment — 7 December 2026

User reports temporary single-digit FPS. Diagnostic-only change: native/godot/cloud_performance_profile.gd. No production rendering behavior changed.

Test: pinned Godot Forward+ on RTX 3070, default encounter, AI stopped, fixed camera, no wind drift, actual coverage slider 0/50%. Existing shader/driver caches retained: this is not a fresh-machine/cold-cache benchmark. A separate water-splash lab was running throughout; absolute FPS is not an isolated-machine baseline. Console wrapper and child are the same profiling launch, not independent game runs.

First run: clear median 22.191 ms, cloud first activation median 22.409 ms / maximum 207.149 ms, settled clouds 21.565 ms, cloud lookup disabled with same materials 21.632 ms. Restored original materials 20.908 ms. Second activation maximum 22.756 ms. No sustained single-digit interval reproduced after encounter readiness.

Second run records pipeline counters. First cloud activation converts 54 materials using 17 source shader variants; compilation counter increments canvas/mesh/surface/draw/specialization = 2/0/44/19/19. Maximum frame 199.551 ms. Settled-cloud median 21.230 ms with zero additional compilations. Clear initial also had a 141.171 ms frame and 11 draw / 11 specialization compilations, so startup stalls are not exclusively clouds.

Forced rebake stress (not normal behavior): rebuild raw cloud map and filtered map every frame for four seconds. Median frame 21.535 ms, maximum 34.598 ms. Last measured raw-map GPU pass 0.086 ms; default-50%-sharpness filter 0.010 ms. These are individual sampled pass times, not independently averaged benchmarks. Actual normal initial activation baked once, settled stages did not bake. Clouds without grass measured 15.216 ms median vs ~21 ms with grass; indicates baseline grass cost, not the reverted traveling-wind effect.

Conclusion: steady cloud shading and cached map generation do not explain sustained single-digit FPS in these runs. First-use cloud material decoration/compilation is a measured hitch and the leading cloud-specific suspect for a colder run, but full reported duration is unconfirmed. Cloudiness zero leaves spatial cloud material switching inactive. Recommend prewarming reusable cloud shader/pipeline variants during loading, avoiding expensive first-use work after combat becomes visible, and instrumenting startup frame times/compilation counters before promising this resolves the prolonged slowdown. Keep map caching and current visuals; do not reduce quality on this evidence.

Detailed stage data: .local/cloud-performance-detail.json. Timing logs: .local/cloud-performance.log and .local/cloud-performance-detail.log.
