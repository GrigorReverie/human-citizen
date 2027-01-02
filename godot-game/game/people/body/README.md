# The live body

One jointed body, drawn on the spot as pixel art, instead of a set of pictures per move and per outfit. A piece of
clothing is made once and fits every move; what the world does to him is worked out each frame on top of the move.
In use only in the trial (link `trial=1`, `pixel/play/body_trial/`). The game itself still draws everybody from sheets.

- `live_body.gd` **LiveBody**: takes the move the game picked (`step(dt, at, facing, move, phase, speed)`), adds what
  hits him, and draws one small picture with four quarters: colour, slope + height, body part, and his true shadow.
  `CaptainSprite.go_live(true, look)` puts it in place of the sheets: wetness, mud, wounds, ghost and shadows stay as they were.
- `body_data.gd` **BodyData**: skeleton (47 joints), every drawn move as joint angles, the pieces. Read once, shared.
  Each piece comes twice: near by, and plain (`_far`) for a crowd (`plain = true`) or the view zoomed out.
- `wardrobe.gd` **Wardrobe**: slots, whole looks, what covers what, how long putting on takes, what each piece does in wind and cold.
- `body_cloth.gd` loose cloth (coat tails, capes). `body_fall.gd` falling as weight, then up again the way he lies.
- `body_world.gd` **BodyWorld**: `feed(body, sprite, main)` tells a body the Version 3 weather, ground and wounds;
  `meet()` lets two people bump shoulders. The same for the captain, the squad and anyone in the streets.

## What the game tells him
`ground` (x, z) -> height, `near` (point, reach) -> things he can touch, `wind` m/s, `sand`, `rain`, `cold`, `heat`, `soft` (snow, mud),
`slick`, `load_k`, `tired`, `hurt`, `deck_v`, `look_at`. Things that happen: `shove`, `struck`, `blast`, `land`, `fall`.
He answers with `drift` (m/s the push carries him) and `carried` (metres a fall took him): the game moves him by them.

## A new piece of clothing
Shape it in `blender/live_body/wardrobe.py`, run `all.sh` and `pack.py` there, add a line to `Wardrobe`. No pictures to redraw.
Its button picture: `tests/body_thumbs.gd`, then `blender/live_body/thumbs.py`.

## Checks
`tests/body_shots.gd` (moves and forces), `tests/trial_look.gd` (in Halden), `tests/body_cost.gd` (speed), `tests/live_body_test.gd` (pass / fail).
OpenGL in Godot 4.7.1 reads only the first number of a mesh's byte colours (CUSTOM RGBA8), two of half floats: colours are kept as floats.
