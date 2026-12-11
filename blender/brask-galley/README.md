# Brask galley + mess deck (2026-12-11)
One complete Brask room built from the interior parts kit, in the round 10 hull (upper deck, x -12 .. -2), rendered in the locked "Painted + thin lines" look at the game's 45° corner view.

Run on the PC (Blender 5.3.1, OptiX):

    blender -b --factory-startup -P galley_pc.py -- galley day  <outdir>
    blender -b --factory-startup -P galley_pc.py -- galley night <outdir>

Writes `<outdir>/interior_galley_<day|night>.png` (2400 x 1680). Add `fast` for a 1000 x 700 draft, `blend` to save the scene.

- `galley_pc.py`: room build (hull slice, curved far wall, bulkheads, waist-cut near walls with light-blocking ghosts above the cut), kit placement, lights, render + paint pass.
- Kit parts: `klib.py`, `parts.py`, `parts2.py`, `parts3.py` (library/items/brask-interior-kit/src). Hull: `a2.py` (round 10), `kit.py`. Look: `paint_look.py`.
- People: `man.blend`, `woman.blend` from captain-bodies (indoor layers: coverall + jacket, harness hidden).
