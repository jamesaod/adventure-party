# Orc roster slowdown investigation — 7 December 2026

User reported 2 FPS after adding 18 orcs in DEV-JS-24.86. Exact stalled state has not been reproduced. No gameplay/render-quality changes made.

Reproducer: native/godot/orc_roster_profile.gd. Creates 2 elves and 24 flail orcs, disables AI, samples frame/GPU/render submission timing, and isolates actor animation, actor visibility, grass, and outdoor visibility. --small-roster uses 2 orcs. Isolation changes apply only to this test scene.

Latest screenshot-sized test: world viewport 1440x922, camera size 12.958, 45 warmup frames then 40 samples/mode. Median frame/GPU ms: baseline 24.144/22.696; paused actors 24.263/22.931; hidden actors 24.086/23.320; grass hidden 18.174/17.259; outdoor hidden 6.949/0.423. All-actor direct sample CPU 0.866 ms, grass contact query CPU 3.126 ms. These are diagnostic measurements, not delivered performance gains.

Earlier runs while the user game was also open measured 119–139 ms and are not a fair solo comparison. A later isolated default-window 24-orc test measured 16.119 ms. Water-splash-lab process 43852 was observed, but user disputed it being active; do not attribute the issue to that process without evidence. The user combat process was absent during final runs. No user processes were stopped.

Next evidence needed: F2 detailed timing overlay captured while the actual 2 FPS state is present, plus current F3/environment settings. Existing F2 overlay separates GPU, CPU, and outline timings. Do not claim the slowdown fixed or caused by animation count from this investigation.
