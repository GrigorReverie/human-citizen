# Halden's townsfolk: mix-and-match clothes

One world's clothing, worn only by that world's people (and travellers from there): see `pixel/folk_looks.gd` in the game.

- `pieces.py`: the clothes (trousers, wraps, tunic or coat, sash, cowl, cape, hood, hat, kerchief, veil, goggles, padded
  vest, apron, satchel, flask, water carrier). Each is draped on the person with a real cloth simulation.
- `people.py`: who wears what, the colours, and body sizes. **Add a person here**: one function, a few pieces.
- `bind.py`: hangs the draped clothes on the skeleton once, so every move drives them (no simulation per frame).
- `lab.py`: `python3 lab.py out a1,c2 25,-35` = stills; `MOVED=walk:6` = mid-walk.
- `spr.sh "idle+walk" a1 ...` = the 8-direction passes; `install_folk.py a1` packs them into `people/captain/folk_tessaly/a1/`.

Needs `pip install bpy==5.3.1 OpenEXR`, `ref/man_r8.blend` and `ref/woman.blend` (project files, captain-bodies),
and `sprpack.py`, `shrink.py`, `install.py` (captain-bodies/r8/src) in `/tmp/cap`.
Wardrobes: a = wrapped layers, b = padded vest and wide hat, c = sailcloth. b2 and b3 (full padded coats) are for the cold mountains.

Traps: arms must be left out of the cloth collider or skirts snag on hands; the pose must be held (action unlinked) while
the cloth runs; legs hidden by a skirt are deleted before binding, or knees show through while walking; ochre and tan
clothes vanish on Halden's sand.
