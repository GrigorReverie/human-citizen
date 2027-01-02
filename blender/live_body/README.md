# Live body: making its data

Needs `bpy` 5.3.1 and `FOLK` = the folder with the captain's Blender body and moves (on the project drive under `pixel-pivot/live-body/folk`).

1. `export_anim.py` skeleton + every drawn move -> `body.json`, `poses.bin`
2. `all.sh outdir [pieces]` drapes each piece of `wardrobe.py` on him, ties it to the joints, paints folds and hollows
3. `pack.py outdir ../../godot-game/game/people/body/data` thins and packs them
4. `lab.py`, `preview.py`, `still.py`, `thumbs.py` are for looking
