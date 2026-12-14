# Mechanics library

Grigor's rule (2026-12-13): mechanics live in shared libraries, not inside one place, and the engine combines
them for each world. One shared animation library serves the captain and every NPC, and it works in both
directions. The captain, the effects walker and the NPCs all move by the same rules. A new place plugs in. It
doesn't copy anything.

## What is in the library

| Mechanic | File | What it does |
|---|---|---|
| World rules | `world_rules.gd` `WorldRules` | Gravity, air, temperature, breathable, the default liquid, the ground. Liquids table: water, brine, liquid methane (density, thickness, freeze, boil). Derived: float height, swim speed, wading drag, knock-down by current (depth x speed, scaled by gravity), safe fall height, low-gravity lope, breath fog, wind push. `fx.set_world(&"tessaly", {"temp": -4.0})` for a region. |
| Water body | `water/water_body.gd` `WaterBody` | The base every pond, lake, river and flooded cave extends: `depth_at`, `surface_y`, `water_y`, `flow_at`, `carve`, `surface`, `keep_out`, `drift_spot`, a baked depth map and the painted water. |
| Still water | `water/water_pool.gd` `WaterPool` | An oval basin with a wading shelf and a deep part. Its level sits under the lowest shore. Use it for ponds, lakes, tarns and flooded cave floors. The Halden seep pond is a `WaterPool` (`places/halden/pond.gd`). |
| Running water | `water/water_river.gd` `WaterRiver` | A channel along a line, with the surface, width and depth given per point. Speed comes from the discharge, so riffles run fast and pools are nearly still. The middle runs faster than the edges. The camera side has a gentle gravel bar and the far side a cut bank. It draws as a painted ribbon whose sheen runs downstream. |
| Registry | `water/waters.gd` `Waters` | All the bodies in a place. `waters.hook_fx(fx)` connects every body to the effects (Fx's `water_fn` and `flow_fn`). `add_mover`, `depth_over` (cover), `surface`, `keep_out`, `carve`. A liquid that can't lie open here (a vacuum, frozen, boiling) leaves the bed dry. |
| Floating bits | `water/water_drift.gd` `WaterDrift` | Leaves, duckweed, reed bits and fluff on any body. They drift downwind and downstream and part round movers. Rooted lily pads and weed rafts get pushed aside, squash, and ease back home. |
| Body in water | `water/water_mover.gd` `WaterMover` | One copy of swim, wade, tread, current and knock-down. A body swims from 1.3 m of water and stands again at 1.15 m. Afloat, the feet hang 1.22 m under the surface (1.36 m treading). Swimming speed is 0.6 m/s, with a ring every 0.9 m stroke. No kneeling or crawling past 0.35 m. The feet ride up a rising bed. A body swept along a shallow riffle lies in the water, not on it. |
| Steep ground | `slope_grip.gd` `SlopeGrip` | How well the feet hold on a slope (grip angle by ground: rock 38, litter 33, dust 32, gravel/sand/snow 30, mud 22, ice 12; wet rock and litter lose up to 10; down +4, across x0.75, standing -4, running +6), the steep walks (`slope_up` / `slope_down` from 24 deg), recoverable slips near the limit, falls past it, the slide down the fall line (friction by ground, heels and hands dig in) and the get-up. Needs only `fx.ground_fn` + `fx.surface_at`. `BodyState.slope`. |
| Body state | `body_state.gd` `BodyState` | What the world does to one body: water, how the ground takes the feet (sink into snow and mud, mud suction, ice), the weather move, the engine blast (a duck as it arrives, then braced), and the clothes context for `CaptainCoat`. |
| NPC driver | `body_driver.gd` `BodyDriver` | Runs an NPC's body from `BodyState` + `MoveBook`. The NPC keeps its own brain (beats, routines, talk). Used by `world/watcher.gd`, `scripts/person.gd` and `world/beat_walker.gd`. |
| Move catalogue | `anim/move_book.gd` `MoveBook` | The shared animation library: move names, stride lengths, heel strikes, where the feet land, the pace of each move, the picking order, and the FALLBACK chain so a rig without a move shows the nearest one it has. The captain's sprites (`CaptainSprite`) and the greybox people (`Body.POSES`) both pick from it. |
| Ground feel, prints, snow, mud | `fx/fx.gd`, `fx/fx_feet.gd`, `fx/fx_surfaces.gd`, `fx/fx_deform.gd` | (unchanged, already shared) Ground types (new: `litter`, `gravel`), prints, puffs, snow tracks, mud suction, wakes and rings. |
| Clothes state | `people/captain/captain_coat.gd` `CaptainCoat` | (unchanged) Wet, mud, dust and snow per body spot, always gradual, and injuries. Any body that wears the shared base body can carry one. Feed it with `BodyState.wear_ctx`. |

## How a place plugs in

```gdscript
var waters := Waters.new()
var lake := WaterPool.new()          # half_len, half_wid, shelf_w, shelf_d, deep, patch
lake.setup(centre, angle, base_height)
waters.add(lake)
var river := WaterRiver.new()
river.setup(points, surface_heights, half_widths, depths, discharge)   # discharge: one number or one per point
waters.add(river)
# height_at(x, z) = waters.carve(x, z, base_height(x, z))
add_child(lake); lake.cell = 0.25; lake.bake(height_at, lake.shore_out); lake.build_water()
add_child(river); river.build_water()
fx.set_world(&"tessaly", {"temp": -4.0})       # the region's rules
waters.hook_fx(fx)
waters.add_mover(captain)                      # and every NPC
cover.water_fn = waters.depth_over
# surface_at: waters.surface(x, z, h) first; scatter: skip waters.keep_out(x, z, margin)
```

## How a body plugs in

- **Captain** (`scripts/captain.gd`): `state.update(...)` each physics frame, then speed from `state.top_speed`,
  current from `state.water.drift()`, floating from `state.water.float_vy`, strokes, and the sprite's ground,
  weather, sink and clothes from the state. Place weather events go in `captain.sky` (`{"dust": 0..1, "hail": bool}`).
- **Effects walker** (`fx/lab/fx_lab_walker.gd`): the same calls on a floating body.
- **NPCs**: a `BodyDriver` (see its header). `BeatWalker` is the plain background walker.

## Tests

`tests/mechanics_test.gd` (world rules, pond + river, walker swept by the current, brine, vacuum, the NPC wading
and swimming, the pad hand in the landing blast, the move book). The captain's water rules are in
`tests/pond_test.gd`, the walker's in `fx/tests/fx_test.gd`. Stills: `tests/mechanics_shots.gd`.

## Not in yet (later rounds)

Freezing over time (ice that holds you, thin ice), diving under water and holding breath, cold water chilling the
body (forest round 4, warmth), the current's look (foam, eddies, waterfalls: forest round 3), and NPC sprites
(the move book is ready for them).
