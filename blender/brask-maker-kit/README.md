# Brask Heavy Works: kit 1, the lining

Modular interior pieces for every Brask-maker ship (spec: STYLE.md). One frame (1.5 m) per wall piece, one fixed 45° camera,
so a generator places sprites by their origin pixel alone.

- `src/parts7.py`: 36 modules (hull walls, bulkheads, 7 service panels per wall kind, cabin door, pressure door shut/open,
  escape hatch, corner, end rib/post, 4 floors).
- `src/kit.py`: Blender runner. `blender -b -P kit.py -- <all|names> <outdir> [res] [samples] [--paint]`; `kit.py list`; `kit.py manifest kit.json`.
- `kit.json`: snap data (views, aliases, sockets, grid).
- `src/gen_room.py`: composes a room from the renders (`proof_room.jpg`). `src/build_kit_page.py`: page with a live seeded room generator.

Views: FR / FL full height far walls, FRc / FLc knee-high cut (0.95 m), NRc / NLc hull seen from behind (cut), TOP floor cells.

## Kit 2 (2026-12-12)

54 more modules in `src/parts8.py` (imports parts7):

- `B_` wall built-ins: bunks (folded, up, double), jump seats, table, desk, lockers, suit rack, tool board, shelf, emergency locker, fire point, crew board.
- `B_pipe_*` system pipe drops (7 systems + a leaking water drop), junction box, scrubber wall, tank wall.
- `M_` machines on skids: cell rack, pump, scrubber, reclaimer, power plant (2x2 cells).
- `D_` deck pieces: ladder trunk, stairwell (2x1), lift deck (2x2), tie-down plate, drain, rail. Deck pieces with uprights render twice: `TOP` (floor part, shaft clipped at -0.3 m with a dark cap) and `UP` (everything above the deck).
- States: `H_/F_open_*` open service panels, `H_/F_dmg` damaged, `H_/F_worn` worn.

Machines, built-ins and deck pieces are framed tight (`autoframe`) at the kit's fixed 320 px/m, so `info.ppm` and `origin_px` place them.

`src/gen2.js` is the room generator v2 (cabin, crew bunkroom, workshop, machinery space, suit room, corridor, cargo hold). `src/build_kit_page2.py <renders> <out> [640]` builds the kit page with it. `proof_rooms_kit2.jpg` shows four generated rooms.
