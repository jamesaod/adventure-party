# Procedural Generator List

Adventure Party • 14 December 2026 • [Shahriar Shahrabi (IRCSS)](https://ircss.github.io/) • [Repositories](https://github.com/IRCSS?tab=repositories)

## French Town — Blender Geometry Nodes

[Source and documentation](https://github.com/IRCSS/Blender-Geometry-Node-French-Houses) · [Interactive demo](https://skfb.ly/pOr6q)

Use GeometryNodesFrenchHous.blend for the current assets. The Magic School demo is older. This index follows the author’s generator families. Names are preserved for Blender searches. The 46 entries include one grouped crop distributor. The author also describes reusable arches, columns, walls, doors, alcoves, flowers and Gothic supports.

### Housing

1. GenerateHouse
2. HousesOnCurves

### Towers and mills

3. Generate Tower
4. Generate Square Tower
5. WallTowerround
6. WindMill

### Gothic buildings

7. ChurchA-Front
8. GenerateChurchBuildingB
9. ChurchFrontTowers
10. DomaTower
11. Generate Cathedral Combined

### Fortifications

12. TownWall
13. TownWall_Climbing
14. CreateGate

### Terraces, stairs, bridges and roads

15. GenerateTerrace
16. Balkony
17. MakeStairs
18. GenerateStairCase
19. Generate Bridge Stone
20. Wooden Bridge — curve-driven timber crossing. See the inspection notes below.
21. Make Dirt Road

### Landscape

22. Generate Cliff Type A — Adventure Party cliff reference.
23. Generate Cliff Type 2
24. GenerateRockSlow
25. GeneratorBoulders
26. Generate Stones

### Water

27. Make River
28. Waterfall

### Vegetation and farming

29. MakeTree
30. Tree On Geo Points
31. MakeBush
32. MakeGrass
33. Distribute Wheat/Corn/Sunflower
34. Pumpkin

### Street furnishings

35. Stall
36. MakeStallCover
37. GenerateCover
38. Fence Type A
39. Banner
40. HangingBanners
41. Flag
42. Pole

### Architectural parts

43. WindowWalls
44. WindowFromEdges
45. CurvedDoorFromEdges
46. RailsFromEdge

## Other projects and supporting utilities

47. [Stylized Scene Generator](https://github.com/IRCSS/GeometryNodes-Stylized-Scene-Generator) — Seasonal landscape composition, roads, rivers, fences and smoke.
48. [Procedural Trees](https://github.com/IRCSS/Trees-With-Geometry-Nodes-Blender) — Low-poly tree geometry.
49. [Chinese Landscape Painting](https://github.com/IRCSS/Procedural-Chinese-Landscape-Painting-Blender-3D) — Seeded mountains, waterways and illustrated scenery.
50. [Islamic Dome Generator](https://github.com/IRCSS/Procedural-Islamic-Dome-Generator) — Dome geometry and patterned materials.
51. [Jigsaw Puzzle Generator](https://github.com/IRCSS/Blender-Jigsaw-Puzzle-Generator) — Image to interlocking pieces.
52. [Curve Wrapper](https://github.com/IRCSS/Blender-Curve-Wrapper) — Conform curves to mesh surfaces.
53. [Geometry Grass Shader](https://github.com/IRCSS/Geometry-Grass-Shader) — Unity volumetric grass prototype.
54. [Interactive Grass](https://github.com/IRCSS/Interactive-Grass) — Unity grass interaction proof of concept.
55. [GPU Fluid Dynamics](https://github.com/IRCSS/Compute-Shaders-Fluid-Dynamic-) — Compute shader fluid simulation.
56. [Procedural Painting](https://github.com/IRCSS/Procedural-painting) — Evolutionary image synthesis.
57. [Procedural Sound](https://github.com/IRCSS/Procedural-Sound) — Runtime synthesis in Unity.
58. [Character Generation Batcher](https://github.com/IRCSS/comfy-UI-character-generation-batcher) — ComfyUI batch automation.
59. [ComfyUI Blender Wrapper](https://github.com/IRCSS/comfyUI-blender-wrapper) — Blender automation from ComfyUI.

## Wooden Bridge inspection

Inspected the Wooden Bridge curve object and modifier in the local GeometryNodesFrenchHous.blend in Blender 5.1.1. The example has a width setting of approximately 15 ft 2 in. The node default is approximately 4 ft 11 in. Seed 24 drives the example. The curve defines the route. No automatic terrain target was exposed on the modifier.

- Foundation height, beam spacing and spacing irregularity
- Bridge width, material, color and seed
- Support density, separate left and right fences
- Beam thickness and height, number of inner beams
- Rotation randomness and period, beam spacing randomness, inner beam randomness, scale variance and height limits

The example has visible gaps between boards. For combat, use a continuous walkable deck and fit both endpoints to the banks. These are proposed integration steps. No bridge has been added to the game.

Local Blender Workbench previews use one neutral wood color to show geometry.

[Isometric preview](C:/Users/james/Tools/IRCSS-Cliff-Inspection/wooden-bridge.png) · [Top view](C:/Users/james/Tools/IRCSS-Cliff-Inspection/wooden-bridge-top.png)
