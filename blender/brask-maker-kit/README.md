# Brask Heavy Works: kit 1, the lining

Modular interior pieces for every Brask-maker ship (spec: STYLE.md). One frame (1.5 m) per wall piece, one fixed 45° camera,
so a generator places sprites by their origin pixel alone.

- `src/parts7.py`: 36 modules (hull walls, bulkheads, 7 service panels per wall kind, cabin door, pressure door shut/open,
  escape hatch, corner, end rib/post, 4 floors).
- `src/kit.py`: Blender runner. `blender -b -P kit.py -- <all|names> <outdir> [res] [samples] [--paint]`; `kit.py list`; `kit.py manifest kit.json`.
- `kit.json`: snap data (views, aliases, sockets, grid).
- `src/gen_room.py`: composes a room from the renders (`proof_room.jpg`). `src/build_kit_page.py`: page with a live seeded room generator.

Views: FR / FL full height far walls, FRc / FLc knee-high cut (0.95 m), NRc / NLc hull seen from behind (cut), TOP floor cells.
