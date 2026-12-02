# G022 tree rendering audit

Scope: inspect native visual differences after the water color/wet-bank pass; no tree geometry or scale changed.

Source references: js/combat-fir-trees.mjs and js/combat-tree-foliage-material.mjs. Native adapter: outdoor_view.gd.

1. Canopy shading is missing. Browser computes a per-vertex canopyExposure from 16 height bands and radial position. Indirect diffuse is scaled by mix(.16,.55,exposure), with a small exposure-dependent fill. Native currently uses the imported standard material without this response. This is the leading explanation for flat/open-looking crowns.
2. Leaf specular is disabled explicitly in the browser; native sets roughness to 1 but retains the standard material specular response. Color multipliers also differ, requiring color-space-aware comparison rather than blindly copying numbers.
3. Bark darkening is missing. Browser scales textured beech bark by .30, other bark by .45. Native does not apply that species/material rule.
4. Canopy shadows differ. Browser uses filled shadow cards for green foliage, alpha-cutout depth materials for winter branches. Native inherits imported alpha-card shadow behavior. This needs a deliberate native shadow implementation, not changing tree assets.
5. Scene lighting differs: browser uses solar-colored sunlight and sky/ground hemisphere fill. Native uses fixed white ambient and a fixed directional light.
6. Native duplicates materials for each placed tree; shared immutable material variants per specimen would avoid that unnecessary ownership/memory cost.

Recommended order: canopy exposure/ambient shading and matte leaf response; bark response; then shadow coverage and lighting calibration. Preserve all six source specimens, current hex-relative scale, positions, and original textures. Wind and seasonal/snow systems remain separate migrations.
