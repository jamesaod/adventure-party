# Four branch snow methods — DEV-JS-24.30

Local comparison only. Launch `Launch Four Snow Methods.cmd` in dist-24.30.
The launcher enters environment setup directly. Click A–D (or keys 1–4), choose
Bare/Light/Medium/Heavy, use the mouse wheel to zoom, and Rotate view to inspect
another angle. No method is enabled on the forest or changes ground snow.

The same continuous wood fixture, camera, material, lighting, and branch scale
are used for every method. This replaces the rejected elliptical tube experiment.
The comparison changes the algorithm, not just its noise or material.

## Sources and implementation boundaries

1. [NVIDIA / Dudash, Snow Accumulation](https://download.nvidia.com/developer/SDK/Individual_Samples/DEMOS/Direct3D9/src/SnowAccumulation/Docs/SnowAccumulation.pdf).
   A renders the fixture and test shelter from above into a 512-square exposure
   target, filters nine depth comparisons, combines exposure with upward normal,
   adds three frequencies of noise, and displaces supporting vertices in the
   shader. Unlike the sample's acknowledged limitation, normals are reconstructed
   from displaced neighboring surface positions. This is a static exposure-driven
   demonstration: toggling shelter changes coverage immediately. A must not become
   production accumulation without persistent storage. Depth is encoded in color;
   sRGB decoding is required before comparing heights.

2. [Fearing, Computer Modelling of Fallen Snow (2000)](https://graphics.stanford.edu/courses/cs448-01-spring/papers/fearing.pdf).
   B launches 24 upward flutter paths per surface site, deposits projected-area
   snow, and redistributes unstable mass to downhill neighbors using a 55-degree
   repose limit. Mass shed off the isolated fixture is counted separately. The
   generator asserts input = retained + shed. Regular fixed sites replace adaptive
   Voronoi sites. Optional implicit bridging and lower-object avalanche landing
   are omitted. Output is baked after redistribution; this is not an on-frame
   full-scene implementation.

3. [Hinks and Museth, Wind-Driven Snow Buildup Using a Level Set Approach (2009)](https://www.museth.org/Ken/Publications_files/Hinks-Museth_EG09.pdf).
   C has separate static wood and dynamic wood-plus-snow fields. Incoming packages
   intersect the dynamic field, slide toward stable normals, and apply the paper's
   parabolic/linear local shape function with alpha .8 and its -5 C repose formula.
   Tangent-circle tests retreat the deposition origin into support. The snow
   surface is extracted outside the static wood. This bounded calm-weather trial
   uses a dense grid, trilinear field queries, and marching tetrahedra. It omits
   Navier–Stokes wind, DT-Grids, fast-marching reinitialization and residual-package
   volume transport. Consequently package dose is NOT calibrated equal snowfall
   mass. These omissions prevent claiming a full reproduction or physical validation.

4. [Reynolds, Real-time rendering and simulation of trees and snow (2014), chapter 4](https://ueaeprints.uea.ac.uk/id/eprint/53359/).
   The complete thesis was retrieved; chapter 4's method, equations, implementation
   and tree-specific limitations were inspected. D maps exposure into two alternating
   GPU accumulation targets, applies upward-normal deposition, retention, Gaussian
   smoothing, and displaced-surface normal reconstruction. The chart belongs to the
   fixture, so existing deposits do not follow moving shelter. This one-chart upper
   surface uses direct gathering rather than the thesis's multi-object ID/UV scatter
   pass. Fixed dense geometry substitutes for adaptive tessellation. Arbitrarily
   overlapping branch levels, full UV unwrapping, and rotating/deforming objects
   are not implemented by this fixture.

5. [Helbig et al., Snow processes in mountain forests (2020)](https://hess.copernicus.org/articles/24/2545/2020/hess-24-2545-2020.html).
   This is canopy-scale interception research, not a branch mesh algorithm. Its
   openness/structure and storm-history treatment supports testing actual intercepted
   deposits, rather than hiding uniform snow. Its fitted coefficients describe
   forest sites and are NOT transplanted onto this single deciduous branch.

6. [Lehtonen et al., Modelling crown snow loads in Finland (2014)](https://silvafennica.fi/article/1120).
   Its methods distinguish dry/wet/frozen snow and rime, with retention affected by
   weather, wind and thaw. This comparison fixes weather to separate geometry from
   those effects. No universal diameter-to-snow-depth physical law is claimed, and
   its crown-scale load equations are not misrepresented as a branch shape formula.

## Controls and interpretation

- A/B/D Light, Medium, Heavy use .03/.08/.16 world-unit input depths. C uses
  540/1440/2880 incoming packages. Read C as a shape/algorithm trial, NOT an equal
  retained-volume comparison. Scale and camera are identical.
- B/C are independently generated baked simulation snapshots. Switching stages
  does not measure a real-time simulator; generation timings are in the manifest.
- D's +1 cm button advances its live GPU state. Shelter A/D affects the next
  exposure capture. D retains existing deposits; changing the stage explicitly
  resets D to that experiment's initial condition. Switching A–D does not reset D.
- D's charts are 221 square RGBA16F ping-pong targets (about .75 MiB total), plus
  the 512-square exposure target and static RGBA32F surface chart. There is no
  per-frame GPU-to-CPU readback in the interactive prototype.
- The original tree clearance, assets, gameplay snow/tracks, shelters, snowfall
  particles and external helper are unchanged. The comparison hides nearby tree
  visuals only while its explicit test flag is active.

## Reproduction

`node scripts/build-snow-methods.mjs`

`node scripts/run-godot.mjs script res://snow_methods_test.gd --snow-methods --snow-baseline-trial`

Source files: scripts/build-snow-methods.mjs and native/godot/snow_methods*.gd*.
Generated runtime assets: native/godot/generated/snow-methods. The generator is
independent of scripts/build-branch-pillow.mjs and its rejected cap field.

## Validation

Generator conservation assertion passes for B at all stages. Retained volume at
heavy input is .0836977 world-unit cubed; shed volume .1772731, total .2609708.
Common wood has 72,036 triangles; A/D supporting surface 4,737. B uses 4,308–4,372;
C uses 7,152–17,838 snow triangles. These are fixture counts, not a forest budget.
B generation per stage measured 42–59 ms; C 228–354 ms, excluding shared setup.

Rendered all four methods at three stages and two zooms. Corrected model/world
height handling in exposure capture and sRGB conversion before depth comparison.
D shelter test: sheltered site stayed 0; removing shelter left it 0; subsequent
.02 input grew it to .01979. Tested map history independently of visible masking.
Repeated static display medians were approximately 11.6–12.0 ms/frame on RTX3070.
This is one fixture in the existing battlefield, not a full-forest scaling result.
User visual acceptance remains pending; no forest rollout is authorized here.

Final executable checks: release export clean; two entry/exit cycles passed with
worker counts started=2, stopped=2, active=0. Dawn/noon/midnight captures inspected.
Live D update median 11.812 ms/frame, p95 12.241 ms (includes the battlefield).
Normal snow rollback regression passed. A uses smooth value noise rather than
gradient Perlin noise, and multiplies exposure by slope to reject occluded faces.
These are explicit sample adaptations, not a verbatim port.
