# Brask rooms (layout v3), round A: upper deck

![upper deck](proof_upper_deck.jpg)

Every room is built in 3D in ship coordinates from the Brask Heavy Works kits
(kit 1 lining, kit 2 built-ins/machines/deck pieces) and the props catalog, then
rendered from the fixed 45° camera and painted (painted + thin lines).

- `src/parts9.py` kit 3: door frames without leaves + animated leaves
  (p pressure, d cabin slide into the wall pocket; h escape hatch swings; c crawl hatch; b survey bay door drops outward).
- `src/compose.py` room composer: `python compose.py -- <rooms|all> <outdir> [ppm] [samples] [--paint]`.
  Far walls (starboard, aft) full height, near walls and partitions knee-cut at 0.95 m.
  Each door renders 5 overlay frames (t 0..1) cropped to the door.
- `src/rooms.py` 11 upper deck rooms (doors, panels, exits from `v3/data.py`).
- `src/deck.py` whole-deck cutaway; `src/build_rooms_page.py` + `rooms_page.html` tap-to-open page.

Live page: https://claude.ai/artifact/S4gfz1Yhn2LEqDBi14XPGU
