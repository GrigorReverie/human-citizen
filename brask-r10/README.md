# Brask (58 m player ship): model, art, damage and game export

Procedural Blender 5.3.1 model of the Brask with its art pass, a zone-based damage system and a game-ready export.
Look: "Painted + thin lines" (two render passes + a numpy Kuwahara paint pass). Final renders run on the PC
(RTX 3060 Ti, OptiX); the cloud copy of bpy is only used for quick checks.

Shape locked at round 11b (pointy nose, wraparound windows, wing mount A). Art rounds 12-13, pre-merge pass round 14.

## Files

| file | what it is |
|---|---|
| `a2.py` | hull, wings + tilting engine pods (`pod_matrix`), gear, C-130 style stern ramp + door, `build(...)` |
| `kit.py`, `concepts.py` | mesh helpers, palette, docking collar |
| `art.py` | art pass on top of `a2.build`: panels, windows, engines (pod intake + 2 rectangular nozzles), inside structure (frames, decks, services, side-bay O2 bottles, nose: lift, suit lockers, avionics bay), maintenance panels, venting plumes. Entry point `art.apply(livery, stage, landed, glow, xray, blue, maint, venting, zones)` |
| `art_damage.py` | damage art, one function per zone kind (pod, wing, side bay, roof, cockpit, hold), levels 1-3, exact boolean holes |
| `art_look.py` | paint-zone materials and the two liveries (`factory`, `trader` "Halden Haulage") |
| `damage_model.py` | plain Python. Zones, events, systems, venting, flight numbers, repair parts. Writes `damage_model.json` + `damage_table.html` |
| `paint_look.py` | light, pad, line pass and the paint post-process (needs Pillow + OpenEXR) |
| `art_render.py` | all art stills, videos frames, headings, sprites + height maps (modes below) |
| `paint_render.py` | round 9-11 shape renders (kept for the earlier pages) |
| `cutaway.py` | deck cutaway (`art` = round 13 engines + painted look, out in `out14_cut/`) |
| `cliptest.py` | moving parts clip test (gear, kneel, ramp, pod tilt) |
| `enc_blender.py` | frames to mp4 with Blender's encoder (forward, hold, reverse) |
| `export.py` | game export: `brask.glb` + `brask_export.json` |

## Running (PC)

```
set B="C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"
%B% -b -P art_render.py -- levels gpu         damage levels: every zone at 1/2/3, whole ship + close-ups (L14_*)
%B% -b -P art_render.py -- mixes gpu          named damage mixes + 2 in space with venting (X14_*, S14_*)
%B% -b -P art_render.py -- nose gpu           nose inside structure (N14_*)
%B% -b -P art_render.py -- heads gpu trader   16 flight headings, alpha + height maps (heads14_trader/)
%B% -b -P art_render.py -- parked gpu         parked sprites per livery + height maps + walk map (P14_*)
%B% -b -P art_render.py -- anim ship gpu trader    landing, kneel, take-off frames (a14_ship/)
%B% -b -P art_render.py -- anim stern gpu trader   stern door + ramp frames (a14_stern/)
%B% -b -P enc_blender.py -- out_art/a14_ship out_art/a14_ship.mp4 12
%B% -b -P cutaway.py -- art gpu
%B% -b -P export.py -- out_export
python damage_model.py .        (on the PC: %B% -b --python-expr "..." or Blender's own python)
```
Older modes still work: `test`, `r13`, `maint`, `eng`, `space <stage>`.

## Damage zones

13 zones, each with its own level 0 (clean), 1 (light), 2 (heavy), 3 (wrecked). Events stack inside a zone
(level 3 also shows the level 1 and 2 marks).

| zone | light | heavy | wrecked |
|---|---|---|---|
| `pod_1..4` (1 FL, 2 FR, 3 RL, 4 RR) | soot, grazes | cheek plate gone, fin bent, engine runs rough | engine burst outward, core visible, fin gone, no thrust |
| `wing_FL/FR/RL/RR` (+ its gear) | grazes, scorch | top panel peeled (spars, ribs, lines), gear door torn off | wing breaks at the peeled bay, pod droops 16 deg |
| `side_bay_L/R` | grazes | door hanging, 2 rounds through the blister (O2 bottles) | door gone, blister + hull breach to the crew deck, flank plate hanging |
| `roof` | scorch | engineering fire vented through the roof | larger burn-through, antenna gone |
| `cockpit` | cracked pane | second crack, 2 rounds into the avionics bay | side pane shattered, nose breach |
| `hold` | belly scrape | 2 rounds into the hold | hold breach |

`damage_model.PRESETS[0..3]` rebuild the single round 13 story; `MIXES` are 4 named combinations.
Each event carries effects (thrust, lift, breach, O2 lost, power, drag, yaw stability, sensors, cargo lost,
armour, comms, flightworthy). A breach into a pressurised compartment vents through a choked orifice;
hatches seal 4 s after a fast pressure drop. `damage_model.state(zones)` returns the ship's state for any zone mix.

## Game export (`export.py`)

`brask.glb` is the landed ship (gear down, ramp shut, pods level, real metres, nose +X) cut into switchable groups:

- `base_*`: always shown
- `dmg_<zone>_L<n>` (n 0 intact .. 3 wrecked): show exactly one level per zone. Skins are pre-split on the zone hit boxes, so a zone's faces swap as a whole panel; parts that move or vanish (doors, cheeks, fins, plates) swap whole
- `open_<panel>`: a maintenance panel open (bay doors, wing panels, engine cowls), shown instead of `dmg_<zone>_L0` while that zone is undamaged
- `livery_<name>`: stencils and patches of a paint job (`livery_<name>_pod<N>` = the stencils on engine N, hidden once pod N is at level 2+)
- pivots: `pivot_tilt_pod_N` (0 = flight, -90 deg about local Y = hover), `pivot_break_<wing>` (outer wing + pod droop about local X when that wing is wrecked)

Materials are named by paint zone (`zone_main`, `zone_second`, `zone_under`, `zone_accent`, `zone_decal1/2`,
`zone_patch_a/b`, `glass`, `glow_fire`, `glow_blue`) so the game recolours a livery without new models.
`brask_export.json` lists zones (hit boxes in ship space, groups, events), panels, pivots, liveries and glow materials.

## Height maps (project rule: live shadows over pre-rendered art)

Every sprite (`heads`, `parked`) is written with `_h.png` (front height, 16-bit, black low, white high),
`_hb.png` (back-face height, same scale) and `_h.json` (z0/z1 in metres, ortho size, metres per pixel,
camera direction). `P14_walk_top_h.png` is the simple top-down map for walking and landing-leg contact.
