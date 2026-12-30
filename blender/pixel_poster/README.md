# Movie poster and loading pictures

Makes `pixel/ui/start/poster*.webp` (the main screen: Halden Flats at sunset, no people) and `load_halden*.webp`. Works in `/tmp/po` with `pip install bpy`.

The main screen: `land.py -- /tmp/po/sunset sunset 786 1704` and `/tmp/po/sunsetw sunset 1704 786`, then `comp.py vista` and `comp.py vista_wide`. Save `vista_px.png` and `vista_wide_px.png` as `poster.webp` and `poster_wide.webp`, then do step 4. Steps 1 to 3 with people are the older poster, which Grigor turned down on 2026-12-30.

1. `go.sh <names>` renders the posed captain and crew (`poster_render.py`, poses and lights in `poses.py`, `LIGHT=dusk|night|storm`). It reads `man_r8.blend` (copy it to `/tmp/out/`) and `crew_look2.py` from the project files. About 4 s a figure.
2. `land.py -- <out> poster|halden <w> <h>` renders a landscape and its distances: `poster` and `halden` at 786 1704, `posterw` and `haldenw` at 1704 786.
3. `comp.py sundown`, `sundown_wide`, `halden`, `halden_wide` put them together at 393x852 or 852x393 in 72 colours. Run each size on its own. Save as lossless webp.
4. `python3 tools/poster_page.py` puts the poster on the web pages.

A new place needs its own `kind` in `land.py`, a function in `comp.py` and a line in `SCENES` in `v3_welcome.gd`.
