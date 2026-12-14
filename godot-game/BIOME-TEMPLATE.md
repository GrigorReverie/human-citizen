# Biome template

How to make a new place like Halden Flats. Every biome **reuses** the same parts and **adds** only what makes
it different. Halden is the reference (spacing, landing-area size, look). Written after the Halden pond, 2026-12-13.

## What every biome reuses (don't rebuild these)

| Part | File | What it gives you |
|---|---|---|
| Place script shape | `places/halden/halden.gd` | `height_at(x, z)`, `normal_at`, `surface_at(p)`, `ground_y(p)`, `free_spot(x, z)`, `build_ground()`, `build_props()`. Copy the shape, not the numbers. |
| Seeded scatter | `halden.gd` `_put`, `_clump`, `_thicket`, `_plants`, `_rocks` | Plant communities chosen by moisture, rock families by distance to cliffs, clutter under plants. One seed, so the place is the same every visit. |
| Biome kit pipeline | `blender/export_halden_kit.py`, `tools/import_kit.gd`, `tools/lighten_kit.gd`, `tools/add_kit.gd` | Blender builders (`biome-kit/src/kit.py`, `bklib.py`) to one binary to a Godot MeshLibrary, plus the lighter copy the game loads. `add_kit.gd` appends new pieces without rebuilding the kit. |
| Foliage | `world/foliage.gd` | MultiMesh chunks (32 m), kinds `rock / clutter / bush / grass / stiff / cactus / tree / deadtree` (sway, flutter, shake, shadow, lift), cover record for every bush. |
| Weather | `world/weather.gd` | clear, breeze, gale, rain, storm, sandstorm, devils, fog; wind, sight and sound numbers; light colours. |
| Cover and watchers | `world/cover.gd`, `world/watcher.gd` | Hiding by stance, bushes, rocks, weather and water depth. |
| Effects | `fx/fx.gd` | Prints, dust, puddles, wet clothes, splashes, wake, rings. Hook it with `fx.surface_fn`, `fx.ground_fn`, `fx.water_fn` and `fx.register_water(material)`. |
| Water bodies | `game/mechanics/` (see its README) | Ponds, lakes and flooded caves (`WaterPool`), rivers with current (`WaterRiver`), all in one `Waters` registry hooked to Fx. Wading, swimming, treading, currents and floating bits work in every body. The Halden pond is a `WaterPool`. |
| World rules + body mechanics | `game/mechanics/` | `WorldRules` (gravity, air, temperature, liquids) per world or region, `BodyState` (water, snow, mud, ice, weather, blast, clothes) for the captain and NPCs, and `MoveBook`, the shared captain + NPC moves. |
| Terrain shader | `shaders/terrain.gdshader` | Four paint masks in the vertex colour (wash bed, gravel, crust, road), weather layers, and the pond bank. |
| Captain in the world | `scripts/captain.gd`, `people/captain/` | Walk, run, kneel, crawl, the ground moves (sand, mud, snow, ice, wade, swim), the weather moves and the clothes state. |

The quality bar applies to every biome: real scale, nothing floats or clips, nothing hides the captain, the
45° corner view, Halden spacing, greybox first, the painted look with thin lines, no overlays in the live view.

## What each new biome adds

1. **A palette region** in `bklib.REG`: wood, leaf, grass, rock layers, ground tiles. Saltpan, canyon and cold
   desert already exist.
2. **A land shape**: its own `height_at`, meaning relief, any wash or channel, cliff bands and flat landing
   ground. Keep a pad and apron flat at height 0.
3. **A plant community table**: which plants grow where (by moisture, gravel, shade) and how dense. Reuse kit
   builders with the new palette. Add new builders only for plants the biome really has. Halden's water plants
   are an example: they live in `blender/water_plants.py` and are added with `add_kit.gd`.
4. **Ground types**: map the place's ground to the `FxSurfaces` keys (`hard`, `dust`, `sand`, `salt`, `mud`,
   `snow`). Add a new key only if prints, puffs or wading need to behave differently.
5. **Water, if any**: ponds, seeps, streams or ice. Water stays matter, so it is painted 2D: flat tones by depth,
   crisp lines, effects lines on top.
6. **Hand-made landmarks**: a few places you remember, such as a thicket, a lone tree, a rock or a pond.
   Use real sizes.
7. **Weather weights**: how often each kind of weather comes, its temperature, and how hard the wind blows.
8. **Building look** for any outposts. Each planet has its own.
9. **Tests and stills**: copy `tests/halden_test.gd`, `tests/pond_test.gd` and `tests/halden_shots.gd`, and
   give the place its own Pip checks.

## Checklist for a new biome

- [ ] palette region + kit export (and `add_kit.gd` for extra pieces)
- [ ] place script: land shape, surface types, free spots, scatter, landmarks
- [ ] water bodies through the mechanics library (`WaterPool`, `WaterRiver`, `Waters`), world rules via `fx.set_world(key, region)`
- [ ] weather weights + light colours
- [ ] hooks: Fx (surface, ground, water), Cover (water), Foliage movers
- [ ] playtest + stills, Pip pass against the quality bar
