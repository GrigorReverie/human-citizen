# Human Citizen: the Godot game

The future game, in Godot 4.7 (Compatibility renderer, so it runs in a phone browser).
First slice: the round 14 Brask (from `brask-r10/export.py`) parked on the Halden Flats pad.
The live HTML game is untouched; the older `godot-starter/` (placeholder Brask you can walk into) stays as it was.

**Play:** open `web/index.html` from a web server, or the GitHub Pages link once merged:
https://grigorreverie.github.io/human-citizen/godot-game/web/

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
  tests/pip_test.gd         headless playtest (run: godot --headless -s res://tests/pip_test.gd)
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

