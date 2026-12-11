# Brask round 10 render scripts (Blender 5.3.1)

Procedural greybox model of the Brask (58 m) and the "Painted + thin lines" renderer.

- `a2.py` model (hull, tilting engine pods, gear, C-130 style stern), `kit.py` helpers, `concepts.py` (docking collar)
- `paint_look.py` look (materials, light, pad, lines) + numpy paint pass; needs Pillow + OpenEXR
- `paint_render.py` renders: `blender -b -P paint_render.py -- stills gpu` or `-- anim ship gpu` (frames in `out4/`)
- `cutaway.py`, `cliptest.py`, `sketch2.py` greybox tools
