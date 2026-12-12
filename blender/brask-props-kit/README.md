# Brask props + items kit

79 new reusable props and items (plus the 46 earlier kit parts) for the Brask interior and shared places.
Rendered on the PC in the painted + thin-lines look at the game camera (ortho, 35 deg down, 45 deg turn).

- `parts.py`, `parts2.py`, `parts3.py`: earlier kit parts (hull bay helper, lining, ribs).
- `parts4.py`: structure, emergency + safety, repair panels (power, coolant, fuel, hydraulics, air, data, water).
- `parts5.py`: machinery, workshop + fabricator + stores, grow room.
- `parts6.py`: living + wash, armoury, survey, prep + EVA, cargo hold, hand-held items.
- `props.py`: runner. `blender -b -P props.py -- <names|all|list> <outdir> [res] [samples] [--quick] [--paint] [--saveblend]`
- `paint.py`: painted + thin-lines pass. `klib.py`: scene, camera, passes, GPU select.
- `catalog/`: `cat.py` (category, owner Brask/shared, where used), `collect.py` + `build.py` build the catalog page.
