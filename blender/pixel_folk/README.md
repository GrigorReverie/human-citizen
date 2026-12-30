# Halden's townsfolk: mix-and-match clothes

One world's clothing, worn only by that world's people (and travellers from there): see `pixel/folk_looks.gd` in the game.

- `pieces.py`: the clothes (trousers, wraps, tunic or coat, sash, cowl, cape, hood, hat, kerchief, veil, goggles, padded
  vest, apron, satchel, flask, water carrier). Each is draped on the person with a real cloth simulation.
- `people.py`: who wears what, the colours, and body sizes. **Add a person here**: one function, a few pieces.
- `bind.py`: hangs the draped clothes on the skeleton once, so every move drives them (no simulation per frame).
- `lab.py`: `python3 lab.py out a1,c2 25,-35` = stills; `MOVED=walk:6` = mid-walk.
- `all.sh`, then `b3.sh` = every move of everyone in 8 directions (4 at a time, skips what is on disk, about 0.5 s a picture);
  `inst.sh` packs what is finished into `people/captain/folk_tessaly/<k>/` (`sprpack2.py` draws the lines from the passes:
  Freestyle took 3 of every 3.6 s). Then `--import` in the game folder.

Needs `pip install bpy==5.3.1 OpenEXR scipy`, `ref/man_r8w.blend`, `ref/man_r10.blend` and `ref/woman.blend` (project files, captain-bodies),
and `shrink.py`, `install.py` (captain-bodies/r8/src) in `/tmp/cap`.
Wardrobes: a = wrapped layers, b = padded vest and wide hat, c = sailcloth. b2 and b3 (full padded coats) are for the cold mountains.

Traps: arms must be left out of the cloth collider or skirts snag on hands; the pose must be held (action unlinked) while
the cloth runs; legs hidden by a skirt are deleted before binding, or knees show through while walking; ochre and tan
clothes vanish on Halden's sand.

`python3 slim.py <look folder> ...` last: half the space on the phone (48 colours a sheet). Not `tools/slim_moves.py`, which
is for the captain and the squad; use one or the other on a folder.
