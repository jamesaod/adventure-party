# G071 — finer snow and continuous falling flakes

User's "default window" interpreted as wind: new outdoor encounters start at 50%; wind audio gain multiplied by 2/3. Rain and combat audio unchanged.
Snow grid doubles on each axis, 2048 to 4096 over the same map bounds. Brush samples are half the previous linear size; four times the cells. Original coating/depth stages and source brush shapes retained. Grain batch cap now matches source 131072.
Falling flakes use a main-thread continuous animation clock, never overwritten by worker results. Worker receives that clock for expiry. Flakes spawn over water as well as land, terminate at water surface, and never accumulate on water. Transparent flake draw priority 5.
The removed camera-following displacement patch stays removed.

Cost: RGBA coat texture grows 16 to 64 MiB; other grid fields also quadruple. Full-snowfall sample on this machine: worker 328.228 ms, upload/apply 7.239 ms. These are individual samples, not benchmark averages. Fine-grid CPU updates remain a performance optimization target; independent flake animation does not remove upload hitches.
Validation: snow_fall_test deterministically spawned 168 water flakes, verified surface height and no water deposits. Full snow_test checks coating gates, foot/body masks, manual depth, water exclusion, clear ordering and teardown (see local g071-snow.log).

Full integration run reached and passed snowfall, water exclusion, clearing, manual depth and foot-shape checks, then stalled in the corpse phase and was stopped. Full SNOW_PASS was NOT achieved. Working set observed ~2.25 GiB for this test process. Prior G070 corpse pass does not establish G071 regression success.
