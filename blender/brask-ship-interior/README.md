# Brask ship interior: whole-ship cutaway (round 1)

One scene with every room inside the locked round-14 hull, rendered from the
parked camera (heading 0, same framing as `P14_trader`), so the cutaway lines
up 1:1 with the landed ship picture.

    blender -b --factory-startup -P ship_interior.py -- up <outdir> [fast] [cpu] [w=4000] [blend]

Writes `ship_cut_up.png` (RGBA, painted + thin lines) and `ship_cut_up.json`
(camera, metres per pixel, room names with pixel positions and done/todo status).

- Approved rooms reused as they are: galley + mess and med bay (`rooms.py`,
  from blender/brask-galley), hold and flight deck from the look test refit
  into the round-14 hull and nose. The hold starts empty (cargo is separate props).
- Rooms with no design yet use interior-kit parts painted red (`placeholder_red`).
- Closed-room light: an uncut ghost hull blocks the sun, hidden ceiling and
  near-wall lamps, daylight only through the ramp, windows and portholes.
- Upper deck only in round 1.

Hull/art files (a2, art, art_look, kit, concepts, paint_look, cutaway) are
copies from blender/brask-r10 round 14; klib/parts* and man/woman.blend from
blender/brask-galley.
