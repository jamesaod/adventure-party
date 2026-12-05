# Silhouette material-group audit — 2026-12-01

Production archer test: scripts/check-combat-outline-groups.cjs; raw inventory and results: outline-groups-experiment.json. No runtime changes.

Candidate temporarily replaces array materials with one silhouette material only when visible geometry groups cover the complete active draw range. Geometry, skeletons, transforms and sampling are preserved; original materials are restored in finally. The original and candidate silhouettes and resulting outlines matched pixel-for-pixel.

However, reference and candidate both submitted nine GPU draws. Median isolated CPU submission was 0.048 ms versus 0.050 ms, including candidate traversal. The inspected meshes already use single materials. Bowstring geometry has groups, but single-material rendering already avoids group-driven submissions. This is therefore not a useful production optimization and was not enabled.

The inventory contains one skinned body and separate bow, strings and other meshes. Reducing these draws further requires combining distinct geometry with different transforms/deformation, rather than merely collapsing material groups. Any follow-up should identify visible attachment ownership and deformation requirements, then measure preparation/upload costs as well as draw submission. Do not merge unit animation state or assume a premerged pose stays valid as equipment animates.

This isolated one-pose test does not establish animation-wide parity or a full-frame performance gain. Existing body/silhouette sampling remains unchanged; production stays R238C500. No push.
