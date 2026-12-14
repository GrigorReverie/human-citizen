# Human Citizen: the Godot game

The future game, in Godot 4.7 (Compatibility renderer, so it runs in a phone browser).
First slice: the round 14 Brask (from `brask-r10/export.py`) parked on the Halden Flats pad.
The live HTML game is untouched; the older `godot-starter/` (placeholder Brask you can walk into) stays as it was.

**Play:** open `web/index.html` from a web server, or the GitHub Pages link once merged:
https://grigorreverie.github.io/human-citizen/godot-game/web/

## The playable slice (walk, board, fly, stand up, land, crew)

One loop on the Halden Flats pad, greybox where the art is missing:

1. **Walk** the captain (drag on the left of the screen, WASD on a computer; pinch or wheel to zoom). He is the
   8-direction painted sprite set (idle, walk, run), lit by the game's sun and shadowed like everything else.
2. **Board** up the stern ramp. Past the sill the hull gives way to the cutaway interior (the interior thread's
   whole-ship picture, laid on the decks so people stand on it). Stairs lead from the hold to the upper corridor.
3. **SIT** in the captain's chair on the flight deck. **TAKE OFF**: ramp up, off her knees, pods down, lift.
4. **Fly** with the stick: push toward a spot on the screen and the nose turns there (35 deg/s, 32 picture steps);
   she only gains speed once the nose points that way, and sideways drift bleeds off. UP / DOWN hold buttons.
   The camera never turns.
5. **STAND UP** in flight: the outside goes dark first, then the ship steps round to the interior heading, then the
   interior shows. Ines holds the course; the small FLYING dial shows the real heading. **SIT** reverses it.
6. **LAND**: below 30 m she lines up on the one landing heading (090) at 10 deg/s, the stick only slides her,
   she holds at 2 m until lined up, then sets down, kneels and drops the ramp.
7. **People.** Seven crew work their stations aboard, eight pad people work and take breaks round the ship.
   Tap one (or the TALK button when close): a card with Talk, Report, With me, Hold here, Back to post for crew;
   Greet, Small talk, Ask around, Lend a hand, Brush off for pad people, who remember what you did and tell each other.
   "With me" puts a face in the squad bar: they follow in single file on the captain's own path, down the ramp too.
   Tap a face, then a spot, to send them there. Take-off is refused while crew are still on the pad; they are called aboard.

Phone layout (tests/ui_test.gd checks 8 states at 4 phone sizes for overlaps: run tests/ui_test_all.sh):
top left = one read-out line while flying, then one hint or message line, then what people say; top right = TEST and
the FLYING dial; left thumb = the stick wherever the thumb lands; right thumb = one round context button (amber) with
up to two small round buttons beside it and the UP / DOWN rocker above it while flying; squad faces in a column on
the left edge (upright) or a row bottom centre (sideways); the talk card is a bottom sheet and the thumb buttons step
aside while it is up. On a phone one interface unit is one screen point.

Keys on a computer: E sit / stand, T talk, F take off, L land, Space / C up / down, Esc closes a card.

Slice link options: `?start=hold|deck|seat|air` (`&alt=60&hdg=200&x=-120&z=90`), `&stand=1`, `&squad=rook,kaia`,
`&card=odile`, `&dbg=walk` (walk areas on the decks).

Slice files: `scripts/flight.gd` (flight, landing heading, stand-up sequence), `scripts/interior.gd` (decks, walk
areas, cutaway, ramp), `scripts/captain.gd` (sprite captain: pad, ship, seat), `scripts/people.gd` + `person.gd` +
`body.gd` + `nav.gd` (crew, pad people, paths), `scripts/hud.gd` (action buttons, flight chips, talk card, squad bar),
`tests/slice_test.gd` (headless playthrough of the whole loop).

Greybox gaps, on purpose: crew and pad people are placeholder bodies (8-direction painted sprites come later);
the glb has no separate ramp or gear, so the ramp is a plain plate, the shut ramp is cut out by the paint shader and
the gear stays down in flight; the interior picture still has painted people baked in; the lower deck is not walkable;
the old hover test in TEST > ENGINES now points to the chair.

Walk: drag on the left of the screen (WASD on a computer). Zoom: pinch or the mouse wheel.
Everything else is behind the **TEST** button (top right). A tap outside the panel closes it.

| tab | what it does |
|---|---|
| DAMAGE | each of the 13 zones at clean / light / heavy / wrecked, the round 13 story stages, the 4 named mixes, and **HIT THE SHIP**: tap a part and that zone goes up one level |
| EFFECTS | what the damage does, from `damage_model.json`: thrust per engine, wing lift, hover thrust/weight, landing run-in speed, power, sensors, O2, fuel leak, breaches, what the ship says, parts to fix it |
| PANELS | the 10 maintenance panels (side bays, wing panels, engine cowls); a damaged zone can't open its panel |
| PAINT | factory or used trader (Halden Haulage) |
| ENGINES | pods to flight or hover pose, and the **hover test**: pods swing down, burners light per engine, the ship lifts only if hover thrust/weight is at least 1.05; otherwise it strains and sits back down |
| AIR | outside = landed / thin air / space; cabin pressure per room vents live through the breaches (same formulas as `damage_model.vent_network`), hatches shut 4 s after a fast drop, plumes at the holes |
| LIGHT | shadows from the live height buffer, the Blender bake, or off; sun presets and a sun sweep; thin lines on/off; phone quality; a view of the height buffer |

Link options (for tests and quick looks): `?dmg=story2`, `?dmg=hold raid`, `?dmg=pod_2:3,roof:2`, `&livery=factory`,
`&panels=all`, `&tilt=1&now=1`, `&env=space`, `&sun=0..3`, `&zoom=40`, `&at=x,z` (captain position), `&shadows=baked`,
`&hover=1`, `&tab=EFFECTS`.

## Gear, engine swing and engine blast (round 16, 2026-12-12)

Grigor: "see a little bit more of the animation of the gear... set when to deploy the gear and put them up...
rotate the engines when I want... see the effects of how the engines blow and glow."

- **Moving parts from Blender.** `brask-r10/moving.py` rebuilds the ship at a run of poses and fits, for each of the
  98 leg / bay-door / ramp pieces, the affine transform that carries its rest shape onto the posed one (worst error
  7.6 mm). Four channels that meet end to end: `hang` (0..3 m above landed: legs stretch until they hang free),
  `fold` (bay doors open, legs fold in, doors close), `kneel` (hips drop 2.6 m), `ramp` (upper door lifts, leaf and
  toe come down). `export.py` puts them in `brask_export.json` (`moving`) and each piece under a `pivot_move_<piece>`.
  `brask.gd` sets `gear`, `hang`, `kneel`, `ramp_shut`; exactly one channel drives the pivots each frame.
- **Ship controls in the chair.** A small SHIP button (next to STAND UP) opens three rows: GEAR down/up,
  ENGINES hover/flight, AUTO on/off. AUTO (default) = today's behaviour: gear down and pods down below 30 m, gear up
  and pods back above. A manual order switches AUTO off; LAND puts gear down and pods to hover. Rules (team): the gear
  only moves above 4 m; with the gear not down she holds at 4 m and says why; with the engines swung back she can't
  hover lower than 8 m; pods down above 30 m halve her top speed. Keys: G gear, V engines.
- **Engine blast** (`scripts/engines.gd`, `shaders/plume|ground_glow|heat`): a plume out of each nozzle that follows
  the pod (longer and hotter with power, throbbing), a warm pool of light where the jet meets the ground (much
  stronger at night: TEST > Sun > NIGHT, or `&sun=4`), heat shimmer, and below 28 m the fx thread's ground wash
  (dashes, rolling clouds, grit, swept rings). `fx.blast_film = &"dust"`: the desert pad's drifted dust lifts off
  the paving. At touchdown the pads press prints into soft ground. Power = `flight.engine_power` (climb > hover >
  sink) x each pod's thrust, so a dead pod stays dark.
- Link options: `&gear=up|down&pods=hover|flight&auto=1` (with `start=air`), `&gearpos=0.4`, `&panel=1`.

## How it works

```
game/
  ships/brask/   brask.glb + brask_export.json + damage_model.json (copied from the round 14 export),
                 P14_walk_top_h_rg.png (the Blender walk-top height map, re-packed to the game's encoding)
  scripts/brask.gd          loads the glb, switches the groups, liveries, pivots, decals, collision, hit boxes
  scripts/damage_model.gd   state(), hover(), landing_speed() and the live venting, ported from damage_model.py
  scripts/height_field.gd   the global height buffer: two orthographic passes (top and underside) over 112 m
  scripts/main.gd           scene, sun, hover test, effects (vents, fire, smoke, fuel leaks), link options
  scripts/ui.gd             the TEST panel (design system: dark glass, cream hairline, caps, amber main action)
  shaders/light_common.gdshaderinc   painted light + the ray-march through the height buffer + capsule shadows
  shaders/paint.gdshader    ship and props: real material colours, livery wear, zone decals
  shaders/outline.gdshader  the thin lines (depth based, orthographic)
  tests/pip_test.gd         headless playtest (run: godot --headless -s res://tests/pip_test.gd; it parks the ship standing, ramp shut)
  tests/shots.gd            stills (xvfb-run godot --rendering-driver opengl3 -s res://tests/shots.gd -- out=a.png dmg=story3)
web/             the browser build
```

- **Groups.** One of `dmg_<zone>_L0..L3` per zone. `open_<panel>` replaces `dmg_<zone>_L0` while that zone is clean.
  `livery_<name>` stencils; an engine's stencil goes at pod level 2+. Collision is built for the parts that reach
  captain height and is switched with them.
- **Pivots.** `pivot_tilt_pod_N`: Blender -90° about Y = Godot +90° about Z (3.5 s, eased). `pivot_break_<wing>` turns
  `wrecked_deg` about X when the wing is wrecked (1.2 s). Paint noise and decals sit in ship rest space, so they ride
  with the pods and wings.
- **Decals.** `brask_export.json` decals per zone and level (scorch, soot, scrape, bare, graze, primer) are drawn by the
  paint shader on that zone's own meshes. Level 1 is decals only.
- **Shadows (project rule: live shadows from height maps).** Every caster keeps a copy of its mesh on render layer 2.
  Two orthographic cameras draw world height into 1024² buffers, 16-bit in red + green, the same encoding as the
  Blender bakes: the top layer and the underside (back-face) layer. They redraw only when something moved. Each pixel
  ray-marches towards the sun through both layers (40 steps, 24 on phones), so light passes under the wings and the belly.
  People are not in the buffer: they are shadowed as capsules. Sun floor 15°.
  The Blender bake mode uses `P14_walk_top_h` (top layer only). It was rendered in the parked pose (kneeling, ramp
  down), 2.6 m lower than the glb, so it is lifted 2.6 m; the live buffer follows the real pose.
- **Camera.** Orthographic, 45° to the corner, 35° down: the same view the Blender art is rendered with.

## Rebuild the web version

```
godot --headless --path godot-game/game --export-release "Web" ../web/index.html
```

## Round 16: art pass (textures + shading, 2026-12-13)

Why the game looked flat next to the Blender stills: no crease shadows, no panel seams, and a paint recipe that was a
rough stand-in. Round 16 brings the Blender look into the game without painting a single texture by hand.

- **One baked map** (`ships/brask/brask_bake.png`, 2048 px, about 7 cm per texel): R = form shadow (how much open sky a
  point sees within 3.5 m: wing roots, pod gaps, recesses), G = crease dirt (the same within 45 cm), B = flatness (drops
  near a convex edge: that is where paint wears to bare metal). Baked in Blender by `brask-r10/bake.py` from the scene
  `export.py` saves (`brask_export_scene.blend`); it also writes the final `brask.glb`.
  `python export.py -- <dir>` then `python bake.py -- <dir> size=2048 samples=4 ao=16` (bpy module or `blender -b -P`).
- **UVs made for the job.** Flat projections in 18 directions, true scale, cut into 6 m tiles and shelf-packed. A face
  that also exists in the clean mesh (most of every damage level) shares its texels; faces that look into closed spaces
  get a third of the texels. Small parts (frames, pipes, cables: 40k faces) carry R and G in their vertex colours
  instead. Glass, glows and livery stencils are left alone.
- **Paint stays live.** The colours, both liveries, wear, grime, rust, swapped panels and the damage decals are still
  computed in `shaders/paint.gdshader`, now with the same recipe as `brask-r10/art_look.py`: brick-laid panels (2.9 x
  1.45 m on the sides, 2.9 x 1.9 m on top) with a dark seam and a batch tint per plate, swapped primer / white / grey
  panels, sun fade on top, soft mottling, grime runs down the sides, road dust under the belly, chips, rust runs, bare
  metal on the worn edges (B), dirt in the creases (G), primer on the inside of torn skin.
- **Light.** The ship's own light (`ship_light`): the same painted sun and live height-buffer shadows, plus the form
  shadow (in soft steps, so it reads as painted shadow shapes) on the fill light, crease shadow under the sun, warm
  bounce from the sunlit pad onto down faces and only a little fill where the pad below lies in the ship's own shadow
  (a few height-buffer taps per vertex), and a small sun glint on worn edges.
- **16b, deeper and richer (Grigor: push it toward the Blender still).** Two causes of the washed-out look: the
  distance fog (the orthographic camera sits 400 m out, so it laid about 30% beige over everything; now off, as on the
  slice branch), and the paint shader multiplying display values. The art pass now turns the paint colour into linear,
  runs the recipe and adds up the light there (sun as Lambert in soft steps x 1.22, sky x 0.64, pad bounce x 0.9), and
  only then goes back to display values. With the sun of the Blender stills (`?sunat=38,-4`) the sunlit ochre, the
  grey roof plates and the shadow side measure within a few percent of `A14_P_trader`. Decal colours stay display
  values. Rust no longer tints the tops (it runs down the sides).
- **Before / after:** TEST > Paint > ART PASS / BEFORE, or `?art=0`.
- No ground in the bake (the ship flies), and no baked sun: everything stays right at any sun angle and in the air.

## Round 15 (Grigor's look, 2026-12-11)

- **Removed armour lies on the pad.** Service panels no longer hang open on hinges: the wing access panel, the engine
  armour cheek and the cowl door are unbolted and laid flat on the pad, outer face up (`brask-r10/art.py`
  `MAINT_GROUND`, `ground_lay()`). The side-bay door stays a hinged door. Panels open only when landed; lift-off bolts
  them back on.
- **Ground groups.** `export.py` puts loose parts on the pad (debris, removed plates) in `<group>_ground` groups in the
  ship frame; the JSON lists them in `zones[z].ground[level]` and `panels[p].ground`. The game keeps them in the world
  (they stay on the pad when the ship lifts off) and shows damage debris only once the ship has landed, falling off it.
- **Broken wings sag only when landed with the engines off** (`Brask.settled`): in the air the pod's own thrust holds
  the broken wing level.
- **Sparks** (15b, Grigor: very minimal, tiny lines, from exactly where the damage is): spots on the torn cables (or the
  bare-metal hole rims) of heavy and wrecked zones, riding on their part; a burst is 2-5 hair-thin streaks (1 px lines,
  ImmediateMesh) that fade within half a second, every few seconds. Six spots at most.



## Special effects (`game/fx/`)

Footprints, dust, puddles, water reactions, breath and thruster blast, driven by ground type, weather,
temperature and gravity. Greybox: plain shapes and colours, no art pass yet.

**Try it:** `web/fx.html` (the effects range; after merge https://grigorreverie.github.io/human-citizen/godot-game/web/fx.html).
The **FX** button (top right) switches world (Tessaly / Pell), weather, time speed, lands the Brask and jumps between
spots. The button bottom right switches stand, kneel and crawl.

| what | how it behaves |
|---|---|
| footprints | pressed into dust, sand, salt crust, mud, snow and moon dust; a lit and a shadowed rim that follow the sun; nothing on hard ground |
| crawl and kneel | crawling leaves a body smear with two knee furrows and no boot prints; taking a knee leaves a knee, toe and boot mark |
| how long they last | each ground has a calm-air life; wind wears dust, sand and snow; rain washes; snowfall fills; frost holds; baked mud lasts; Pell keeps them for ever |
| dust | Tessaly: small low puffs that drift with the wind (bigger when running, none on wet ground). Pell: a bright fan of grains on a clean arc that lies where it lands |
| water in prints | rain fills prints in mud, salt crust and damp dust; it dries by warmth and wind, freezes below 0 C |
| puddles | the ground gets wet in rain, puddles grow in the low spots, rain rings on them, a step in one splashes |
| water reactions | wading sends rings and a wake, entering splashes, rain and wind ripple the surface (`fx_water.gdshaderinc` for any water shader) |
| wet trail | wet boots leave dark prints on hard ground until they dry off, a soaked walker drips, prints carry indoors and stay out of the rain |
| carried dirt | mud and dust come along onto paving for a few steps |
| breath | fog under 6 C outdoors, with air and an open visor |
| gusts | strong wind lifts dust off loose dry ground |
| thruster blast | `fx.wash()`: a dust ring races outward (spray on water, far-flying grains on Pell) and wipes the prints; gear presses dents that stay |

**Plug it into a scene** (the pad scene `main.gd` already does, with the paved apron hard and the plain dust):

```gdscript
var fx := Fx.new()
add_child(fx)
fx.camera = rig.camera
fx.surface_fn = func(p): return &"sand"     # ground type at a world position: hard, dust, sand, salt, mud, snow, regolith
fx.ground_fn = func(p): return 0.0          # ground height
fx.water_fn = func(p): return -INF          # water surface height, -INF where there is none
fx.indoor_fn = func(p): return false        # under a roof
var feet := fx.follow(captain)              # prints, wading, drips, breath; set feet.stance = 0 stand, 1 kneel, 2 crawl
fx.set_world(&"tessaly")                    # or &"pell": gravity and air
fx.set_weather({"rain": 0.7, "snow": 0.0, "wind": Vector2(4, 1), "temp": 14.0})
fx.register_water(pond_material)            # a shader that includes res://fx/shaders/fx_water.gdshaderinc
```

`fx.wet`, `fx.puddles` and `fx.ice` (0..1) are there for ground shaders (see `fx_lab_ground.gdshader`).
Ground types and their numbers live in one table, `fx_surfaces.gd`; a new biome adds rows there.

- `fx.gd` the node and its rules, `fx_feet.gd` one walker, `fx_marks.gd` + `fx_particles.gd` the two pools (one draw call each,
  nothing simulated per frame: the shaders fly the particles and draw the marks), `shaders/`.
- `lab/` the effects range scene (`fx_lab.tscn`), self-contained walker and panel.
- `tests/fx_test.gd` headless playtest, 35 checks: `godot --headless --fixed-fps 60 --path game -s res://fx/tests/fx_test.gd`
- `tests/fx_shots.gd` stills; `tools/export_range.sh` rebuilds `web/fx.pck` without touching `web/index.pck`.
## Halden Flats: the place, weather and cover (`game/halden.tscn`)

**Play:** `web/halden.html` (same engine files as `web/index.html`, its own `halden.pck`).
Walk as before. **Stance** button bottom right (or C): stand, kneel, crawl. The bar under it fills as the captain gets
harder to see. **TEST** has two new tabs: WEATHER (clear, breeze, gale, rain, thunderstorm, sandstorm, dust devils,
ground fog, live weather, wind direction) and COVER (stance, how seen you are and why, what the two watchers think).

Link options (desktop and tests): `wx=storm`, `wxlive=1`, `windfrom=deg`, `stance=0..2`, `at=x,z`, `zoom=`.

```
game/
  places/halden/halden.gd     HaldenFlats: terrain (height_at), dry wash, cliff band, thickets, plant communities,
                              rock family, pad furniture, greybox outpost. Seeded; pad centre at the origin, flat at 0.
  places/halden/kit/          halden_kit.res (84 kit meshes) + halden_kit.json, built from the Blender biome kit:
                              blender/export_halden_kit.py -> tools/import_kit.gd
  world/foliage.gd            kit instances per 64 m chunk (MultiMesh), bush records, movers, rustle
  world/weather.gd            one weather state -> shader globals, light colours, lightning, dust devils, sandstorm wall
  world/cover.gd              how seen someone is: stance, bush height and density, in or behind, weather, rustle
  world/watcher.gd            a person who can notice the captain (cone sight + hearing), no markers
  scripts/halden_main.gd      the demo scene: main.gd with the ground and props swapped for the place
  shaders/terrain.gdshader    desert ground + the pad, wet look, puddles, rain rings, blowing sand
  shaders/kit_plant.gdshader  plants: wind sway, leaf flutter, parting around movers, see-through window on the captain
  shaders/kit.gdshader        rocks, cliffs, clutter
  shaders/weather_post.gdshader  cloud shadows, fog, dust, sandstorm wall, rain streaks, flash (one pass after the lines)
  tests/halden_test.gd        headless playtest, 26 checks (godot --headless --fixed-fps 60 -s res://tests/halden_test.gd)
  tests/halden_shots.gd       stills
```

To plug the place into another scene: add `HaldenFlats` (set `main`), call `build_ground()` and `build_props()`,
add `Weather` (set `main`, `foliage`, `height_at`, then `attach(camera)`), call `foliage.add_mover(node)` for anyone
who should part the bushes, and read `Cover.evaluate(pos, stance, speed, observer_pos)`.

Known limits: plant shadows do not sway (the height buffer is redrawn only when the view moves 8 m); buildings are
greybox; the captain's kneel and crawl are placeholder poses; no sound for wind, rain or thunder yet.

## The captain (remodel, round 7)

`game/people/captain/captain_sprite.gd` (`CaptainSprite`) is the one node every scene uses to show the captain:

```gdscript
var cs := CaptainSprite.new()
body.add_child(cs)                 # it follows the body's position (feet)
cs.camera = rig.camera
# each frame
cs.facing = Vector2(dir.x, dir.z)  # ground direction he looks
cs.sink = 0.3                      # metres of leg hidden (deep snow, mud, water)
cs.drive(delta, speed, stance)     # stance 0 stand, 1 kneel / crouch-walk
# cs.play_once("jump") / "press"; cs.foot_side is +1 / -1 on the frame a heel lands
```

Moves: idle, walk, run, jump, press, kneelin, kneel, crouch (8 directions, colour + normal/height atlases, 80 px per metre). Walk and run loops advance by distance (1.552 m and 2.364 m per loop), so the feet never slide. No crawl or deep-snow sprites yet: the effects range keeps its greybox figure for the crawl and hides the legs by `sink`. Torch-in-hand atlases exist (Captain playground) but are not in the Godot project yet.

Source: `/mnt/project-files/human-citizen/captain-bodies/r7/` (Blender scripts, `man_r7.blend`, `spr.py`, `sprpack.py`).

## The captain: ground, weather, health and clothes (round 8)

`CaptainSprite` now picks the move itself from what he is in:

```gdscript
cs.ground = &"snow"     # &"snow", &"mud", &"ice", &"sand", &"wade" or &""
cs.weather = &"rain"    # &"cold", &"wind", &"rain", &"dust", &"hail", &"heat" or &""
cs.health = &"leg"      # &"leg", &"arm", &"bleed", &"dizzy", &"headache", &"tired", &"sick" or &""
top = cs.top_speed(top, stance)          # each move's own pace (snow 0.72 m/s, crawl 0.42, limp 0.95 ...)
cs.drive(delta, speed, stance)           # stance 2 = crawl: gets down (crawlin), crawls, lies still, gets up again
cs.flinch(); cs.slip(); cs.faint(); cs.get_up()
cs.wear(delta, {water, ground, sink, speed, stance, rain, snow, wind, temp, indoor, age, ground_wet})
```

Order: down > crawl > snow / mud / wade > ice > hurt walk > run > weather walk > sand > walk. Footprints: `CaptainSprite.FOOT_AT[move]` (ankle ahead, to the side) and `STRIKES` (heel strikes per loop; the limp's right foot lands late, the crawl leaves none).

Clothes: `CaptainCoat` (`people/captain/captain_coat.gd`) keeps wet, mud, dust and snow per spot on his body (five lanes: trunk, each leg, each arm; 64 angles x 96 heights), plus per-part wounds (bandage, splint, torn, blood). Every atlas has a third picture `<move>_8_p.png` (half size): angle round the body (stored +0.5, seam at his back), height on him standing, part and cloth kind. `sprite.gdshader` lays the states on the painting (linear colours). Water soaks to the waterline and washes mud off; kneeling marks the right knee, crawling the whole front and the forearms; rain soaks from the top down; clothes dry by heat and wind; caked snow melts to wet.

Tests: `tests/captain_test.gd`. Source: `/mnt/project-files/human-citizen/captain-bodies/r8/` (`moves4.py` makes the moves, `partpass.py` the body-part pass, `shrink.py` + `install.py` bring the atlases in).

### Slice round 17 (2026-12-13): smoother flight, engine tilt by speed, painted plumes, blast streaks
- Take-off and landing ease: climb rate is smoothed (`ACC_UP`/`ACC_DOWN`), the first metres climb slowly, touchdown eases below 3 m.
- Hover to flight by speed: pushing ahead tips the pods with the speed (flat at 26 m/s, `V_FLAT`); easing off below 14 m/s (`V_HOVER`) brings hover back and the pods tip up again. Speed changes are acceleration-limited (`_ease_to`).
- Line-up on landing: if she is still turning when she gets low, she holds at 10 m (`LINE_UP_HOLD`) until lined up, then descends.
- Blast marks (`fx._sweep`): streaks of random length laid out from each jet's ground spot, quick at first then slower, capped per 3 m cell so it never becomes one patch; a tipped jet lays them downstream. They weather (rain faster). Snow melts into a bowl (`fx._melt`).
- Plumes and ground glow follow `fx_style` (0 old soft, 1 brush, 2 flat tones + thin warm line, default): flame tongues that boil on twos; ground pool is a lumpy three-tone patch with a broken rim (no bright ring).
- Link option `speed=` for stills (moving along the nose with the matching pod tilt).

## Smart performance, round 1 (2026-12-13)

Grigor: zooming should change the detail without the scenery losing its impact. The Game team proposed 16 mechanics
(https://claude.ai/artifact/3Psj9hXbbw94XKq6x6gp5z); round 1 builds the first four in Halden.

- **Pixel rule** (`world/foliage.gd`): every plant group checks how many render pixels tall it is
  (`pixels_per_metre()` = 3D render height / camera size). At 40 px or more it draws as its full mesh; below that it
  draws as a painted card; below 1.5 px it melts into the ground colour. Ground clutter melts when its patch is under
  3 px. Bushes, grass and yucca within 10 m of the captain always stay full (hiding and shaking unchanged), and
  landmarks (`full = true` on `Foliage.add`) never swap. Plant turns snap to 8 baked turns so mesh and card match.
- **Painted plant cards**: `tools/bake_cards.gd` (needs a GPU: `xvfb-run -a godot --rendering-driver opengl3 --path . -s res://tools/bake_cards.gd`)
  renders the 41 lite kit plants at the game camera (35 deg down, 45 deg corner) at 8 turns into
  `places/halden/kit/cards/` (paint.png: paint + coverage, form.png: normal + leafiness + height, cards.json).
  `shaders/kit_card.gdshader` draws them, one MultiMesh per 96 m block, and lights each texel with the same
  `kit_light()` as the meshes (`shaders/kit_shade.gdshaderinc`), so sun, shadows and rain still work.
  Ground melt: `foliage._build_cover()` bakes a 1.25 m colour map from the scatter into the terrain shader.
- **Still shadows** (`scripts/height_field.gd`, `shaders/shadow_mask.gdshader`, `light_common`): once the height buffer
  and the sun hold still, one pass marches every ground cell once; any surface that is the top of its cell reads that
  instead of marching per pixel. While the ship or sun moves it stays live. Movers stay analytic capsules.
- **Shadows follow the zoom** (`halden_main._hf_follow`): the height buffer grows from 144 m to 512 m with the zoom, so
  shadows cover the whole view (before, they stopped 56 m from the pad).
- **Speed tab** in TEST: fps, draw calls, triangles against the budget, what the pixel rule did, shadow state, and
  before/after switches; optional corner readout. Link options `lod=0`, `lodpx=NN`, `still=0`.
- **Budget + speed test**: `places/halden/budget.json`; `tests/perf_probe.gd`
  (`xvfb-run -a godot --rendering-driver opengl3 --resolution 1170x540 --path . -s res://tests/perf_probe.gd -- zooms=9,26,72,120,170`)
  prints ms / draws / triangles per zoom and PASS or FAIL.

Cloud software renderer, 1170x540, frame ms before -> after: 9 m 138 -> 77, 26 m 153 -> 100, 72 m 309 -> 205,
120 m 425 -> 191, 170 m 537 -> 204. Triangles at 170 m 1.73 M -> 0.42 M. The remaining draw calls at wide zoom are
mostly the Brask's ~400 separate parts: merging its still parts is the next draw-call win.

## Round 18: the old game's flight (2026-12-13)

Both ships fly on one model ported from the HTML game: `scripts/flight_core.gd` (`FlightCore`, profiles `brask` heavy and `FlightCore.light("T-20")`).

- **Hover**: the pods tilt to push, with lag and a rate limit, so she leans in and slides; drag, a lift budget, engine spool and ground effect. COUPLED holds position and brakes when you let go; DECOUPLED drifts and carves. DIRECTIONAL = push where you want to go on screen; RELATIVE = push ahead to go nose first.
- **Height**: the right stick is a height slider (hold height, or climb rate while held). Terrain look-ahead lifts her over rises.
- **Flight**: tap HOVER/FLIGHT (sticks lock for ~4 s while the pods swing). Right stick = throttle, left stick = turn + pitch (springs back level, max 20 deg). The path follows the nose, she banks into turns. Brask: push up = nose down (old game), T-20: push up = nose up; both changeable in MENU > STICKS. Below 14 m/s (after going faster than 20) hover takes back over.
- **Crew pilot**: stand up in the air and Ines takes the controls (no flight screen while walking). She holds heading and climb, levels off at 30 m above the ground, or flies to `flight.set_destination(point, land)` (the hook the mobiGlas map will use).
- **Ring** (`scripts/flight_ring.gd`): compass ring round the ship, upright pitch ring through the nose, yellow nose path, height + speed labels, ground pad and drift line in hover. MENU > STICKS turns it off.
- **Stick feel** (`scripts/stick_feel.gd`, `scripts/curve_edit.gd`): four editable curves (dead zone, soft/sharp start, top), presets, size, swapped thumbs, nose direction per ship. Saved in `user://sticks.cfg`.
- Link options: `mode=flight` with `start=air`. Stills: `tests/flight_shots.gd` (see its header).
- **Always the interior heading**: standing up in the air swings the drawn ship to `Flight.LAND_H` (the deck pictures' heading) before the decks show. Coming down below 30 m both ships line up by themselves (Brask on `LAND_H`, holds at 10 m; T-20 on its `park_h`, holds at 6 m) and only touch down lined up. `tests/heading_test.gd` checks the T-20.
- Known gap: Halden is 640 m across, so at 140 m/s she leaves the made ground in a few seconds.

## Tap to move (round 1)

On foot the captain is moved by touch with nothing on screen (Grigor 2026-12-14: "Tap and hold I like"):
tap the ground = walk there, double tap = run, hold + drag anywhere = steer (an invisible stick), tap a far person =
walk up to talk range (TALK shows). With squad faces selected the finger is theirs: tap = send, hold on a spot + drag =
send them there in a line facing the drag; the selection stays until you tap the captain or the lit face.
- `scripts/walk_route.gd` (WalkRoute): A* on a 1 m grid that asks the physics world per cell (a capsule his size,
  slopes over ~40 deg), water costs more. `captain.go_to(m, p, run, who)` plans world + ramp + deck routes.
- `touch_controls.gd`: `scheme` "tap" (default) or "stick" (Menu > PLAY > SETTINGS, link option `move=stick`).
- `hud.world_tap` / `hud.ground_point`; `people.send(m, p, facing)` + `People.formation`.
- Tests: `tests/tap_move_test.gd` (needs a window: `xvfb-run godot --rendering-driver opengl3 --resolution 780x1520
  --fixed-fps 30 --path . -s res://tests/tap_move_test.gd`), stills `tests/tap_move_shots.gd`.
- Round 2: the on-foot switch (bottom left, footprints / stick, saved as `StickFeel.foot`) and the hold action menu
  (`hud.open_ring` / `ring_items` / `ActionRing`): press and hold still 0.4 s in tap mode (right click on a computer).
  It stays open after the finger lifts; tap an option or outside. Ground: walk / run / sneak here, look (+ to the chair,
  leave ship aboard); the parked ship: board, to the chair; a person: walk / run up, or near: talk + their orders;
  squad selected: go / cover / scan here, come back, clear. The ring slides clear of HUD pieces.
- Round 3 (movement): crew and pad people use WalkRoute too (`PadNav.walk`, ramp + props forced solid, no water over
  0.6 m, 1500 cells per search, short searches once 4 ms of a frame is spent), so they go round rocks, trees and the
  T-20 anywhere on Halden. The captain swings round people on his route (`captain._avoid`); someone standing still
  steps 1.1 m aside as he walks at them and goes back afterwards (`people._make_room`). Kneeling or crawling (and
  SNEAK HERE), a route prefers cover: open ground costs up to 3x (`WalkRoute.SNEAK_OPEN`, shelter from
  `Cover.shelter` via `halden_main.shelter_at`). The captain's search runs 2.5 ms a physics frame
  (`WalkRoute.begin` / `Search.step`), and a long one sets him off after 5 frames along the best way so far.
  Probe: `tests/route_perf.gd`.
