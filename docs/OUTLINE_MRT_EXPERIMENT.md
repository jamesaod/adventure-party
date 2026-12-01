# Dedicated outline coverage during body rendering — 2026-12-01

Status: feasibility tested; rejected for unchanged-appearance production rollout. Runtime stays R238C500.

The isolated Chrome test intercepts one production Wood Elf Archer body and clones its current materials, preserving their shader hooks. The fragment shaders write constant white coverage into a second color attachment in the same geometry submission. The first attachment remains body color. Original scene material references are restored before the separate legacy silhouette reference is rendered. All private targets/materials are disposed. No production source, unit timing, or antialiasing settings are changed.

At the aligned 128x128 crop, production 2x MSAA yielded zero differing body-color channels but 90 differing silhouette pixels and 264 differing outline pixels (maximum outline alpha difference 132/255). A private no-MSAA control produced zero body, silhouette or outline differences. This establishes feasibility of a second output, but not preservation of current outline appearance under production sampling.

WebGL2 framebuffer completeness requires compatible attachment sample counts: https://registry.khronos.org/webgl/specs/2.0/ . A multisampled body attachment cannot simply share this framebuffer with a single-sampled outline attachment. Coverage written into a second attachment still inherits multisample rasterization and resolution. Writing an opaque value does not recover the legacy single-sample coverage decision. Body-material discard/culling/environmental clipping also remain additional compatibility concerns beyond this tested dry pose.

The isolated reference silhouette used nine GPU draws versus one copy of the dedicated attachment. Reference CPU submission measured approximately 0.036 ms versus 0.002 ms for that copy; this EXCLUDES added MRT body rendering/resolve/bandwidth cost and must not be presented as a net performance improvement. We stopped before integration because pixel parity failed.

Reproduce scripts/check-combat-outline-mrt.cjs and its --no-msaa control using the established isolated Chrome environment. Raw reports: outline-mrt-experiment.json and outline-mrt-control.json. Syntax, generated runtime graph and diff whitespace checks passed. No gameplay regression suite needed for this test/documentation-only addition; no runtime edits or push.

Next decision: retain exact current outlines and seek savings elsewhere, or separately evaluate whether an MSAA-derived outline is visually acceptable. Do not silently disable body AA or roll out the changed outline. A more elaborate coverage reconstruction is not proven worthwhile by this experiment.

## Coverage-threshold follow-up

Tested nine cutoffs from 0.01 to 0.99 on the dedicated coverage attachment using the same production archer fixture and unchanged outline edge shader. Best results still differed in 139 outline pixels (maximum alpha difference 132/255); lower cutoffs differed in 164. Body output remained identical.

The resolved coverage value 127 occurred at 48 reference-outside pixels and 40 reference-inside pixels. Coverage 255 also occurred at two reference-outside pixels and 697 inside pixels. Thus a deterministic pointwise mapping of resolved coverage alone cannot reconstruct this reference silhouette. This rules out the simple threshold approach; it does not prove all spatial or geometry-aware reconstruction impossible. No such complex reconstruction is justified by the small isolated submission saving yet.

Reproduce: scripts/check-combat-outline-mrt-thresholds.cjs. Raw output: outline-mrt-thresholds.json. Production remains unchanged. Script syntax, runtime graph and whitespace checks passed. No full-game or net MRT performance improvement claimed.
