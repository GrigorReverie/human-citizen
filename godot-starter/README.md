# Human Citizen: Godot starter

A small test of how the game could be built with free desktop tools instead of one big HTML file.
It's separate from the live game.

**What's in it:** the Brask (58 m, built in Blender) parked on the Halden Flats pad (a 66 m landing ring in a 105 m apron).
There's a 1.8 m captain you can walk around. They can go up the rear ramp, through the hold and the 2.2 m doors, and on to the bridge.
The view is a fixed 3/4 camera turned 45° to a corner, with the ink look: one thin outline plus painted two-tone light.
When you walk inside, the roof, upper deck and canopy cut away.

```
godot-starter/
  blender/build_brask.py   Blender script that builds the Brask and exports brask.glb
  game/                    the Godot 4.7 project (open this folder in Godot)
    ships/brask.glb        the ship, as exported by the script
    shaders/               ink_toon (painted light), ink_outline (the ink lines), ground, glass
    scripts/               main (builds the scene), captain, camera_rig, touch_controls
    tests/walk_test.gd     automatic walk test: pad, ramp, hold, doors, bridge
  web/                     the same game exported for a browser or phone
```

## Play it on a phone

Open the web link (see the pull request or the project thread).
To walk, drag anywhere on the left of the screen; push far to run.
Pinch to zoom. **INK** turns the outline on and off.
Add `?start=hold` to the end of the link to start inside the cargo hold.

## Open it on a computer (about 10 minutes)

1. **Install Godot 4.7** (free): https://godotengine.org/download. Get the standard build, not .NET. It's a single app; unzip it and run it.
2. **Get the files:** download this repository (green **Code** button, then **Download ZIP**) and unzip it.
3. In Godot, click **Import**, pick `godot-starter/game/project.godot`, then **Import & Edit**.
4. Press **F5** (or the ▶ Play button at the top right).
   - Walk: WASD or arrow keys. Run: Shift. Zoom: mouse wheel or + / −. Outline on/off: I.

## Change the ship in Blender

1. **Install Blender 4.2 or newer** (free): https://www.blender.org/download.
2. Open Blender and go to the **Scripting** tab. Click **Open**, choose `godot-starter/blender/build_brask.py`, then press **Run Script** (▶).
3. The Brask appears in a "Brask" collection, at real size (1 Blender unit = 1 m).
4. The script saves `brask.glb` next to your .blend file (or in your home folder if the .blend isn't saved yet).
   Copy it over `godot-starter/game/ships/brask.glb`. Godot reloads it by itself.

You can edit the shapes in the script (every number is in metres, nose at +x) or by hand in Blender.
If you model by hand, keep the name prefixes on the objects. The game uses them:

| prefix | what it is | in the game |
|---|---|---|
| `hull_` | outside of the ship | always shown, solid |
| `roof_` | top plates, canopy frame | hidden when the captain is inside |
| `glass_` | canopy glass | hidden inside, see-through, not solid |
| `int_` | main deck interior (floor at 3.0 m) | shown, solid |
| `up_` | upper deck interior (floor at 6.6 m) | hidden when the captain is inside |
| `deco_` | small painted details (ramp chevrons) | shown, not solid |

## Export for the web again

In Godot: **Project > Export > Web > Export Project**, and save to `godot-starter/web/index.html`.
The first time, Godot asks you to download the export templates. Click **Manage Export Templates > Download and Install**.

From a terminal it's: `godot --headless --path godot-starter/game --export-release "Web" ../web/index.html`

## Free tools for the full move

| Tool | Use |
|---|---|
| Blender | ships, captain, buildings, props, animation |
| Godot 4 | the game: physics, lights, shadows, phone and PC export |
| Krita | painted textures, ground tiles, UI art |
| Mixamo (free Adobe account) | rigging plus walk, run and idle moves for the captain |
| Audacity + freesound.org | sound |
| Git + GitHub | versions and the phone link (GitHub Pages) |
