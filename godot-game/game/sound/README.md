# Sound kit

Every sound in the game is made from maths when the game starts (no sound files), a few per frame so nothing stalls.

- `synth.gd` SoundSynth: noise, biquad filters, thump / burst / grains / ring / tone, echo, loops, `to_wav`.
- `sound_kit.gd` SoundKit: the named recipes (`SoundKit.names()`), the old HTML game's footsteps, engine growl and start-up, ramp, weather and voice ported from `classic.html`, plus the new ones built from the same parts.
- `game_sound.gd` GameSound: the one node that plays them. Feet come from `Fx.step_cb`; ships, weather, the captain and fights are read from the game each frame. Mutes with `GameSound.muted`.
- Music: `systems/sound_mix.gd` sets the iOS audio session to "ambient" so the game plays alongside the phone's music; GameSound re-applies it after the first tap.

Rules (Grigor 2026-12-18): calm and low, nothing busy. No animal sounds, nothing for a suit, no interface sounds, no ships passing in the distance.

Add a sound: write `_name(sr)` in sound_kit.gd, add it to `names()`, `recipe()` and (for loops) `LOOPS`, give it a level in `GameSound.VOL` / `BED`, and play it from game_sound.gd. `tests/sound_test.gd` checks it renders clean.

## Version 3 (12-29)

`pixel/play/v3_sound.gd` (V3Sound, owned by PixelSound) plays everything Version 3 adds; it watches the game, so other
code calls it only for the HUD's touches (`touch`) and the rover's horn (`one`). Volumes are the two tables at its top.

- Small things made from maths: `python3 tools/sound/make_v3_sounds.py DIR`, then bake them with `tools/bake_v3_sounds.gd`.
- Places, steps, rover and weather from real recordings (12-30, `V3Sound.RICH`): `python3 tools/sound/make_v3_rich.py SRC DIR`
  (downloads its sources), then `tools/bake_v3_sounds.gd -- DIR rich`. They land in `pixel/sound/rich/` and reach the phone in
  their own pack, `outfit_sound.pck` (`tools/pack_outfits.gd`); until it is in, Version 2's steps and wind play.
- All those files are equally loud, so `KIT` and `LOOPS` say how loud each thing is. `SPOTS` and `ACTS` are the things in the
  valley that sound from where they stand: when something is moved or added in `valley_scatter.gd`, move it there too.
- Hear or measure a place's real mix without a sound card: `tools/sound/record_scenes.gd` with `--write-movie`.
- Left and right: AudioStreamPlayer2D on Master works in the web build; buses and effects still silence it.
- In the browser Version 3 has its own player, `pixel/play/v3_web_sound.gd` (12-30). Godot's web build cannot loop inside the
  page: every loop end copied the whole sound again as stereo at the browser's rate (139 MB in 45 s with the new loops, 31 MB with
  the old) and restarted it from where it was first begun. Ours holds one mono copy per sound, about 3 to 6 MB open at a time.
  Desktop, tests and recordings still use the engine's mixer. Check in a browser console: `hcSnd.stat()`.
- `PixelSound.SKIP` and the "Web Pixel" exclude filter in export_presets.cfg name the same unused Version 2 sounds.
- For a settings page: `play.sound.level` (all of it) and `play.sound.life.ui_level` (buttons).
- Test: `tests/v3_sound_test.gd`.

### Where the recordings come from (all CC0 1.0: free to use, no credit required)

From npm `com.mavrodiev.asset-library` 1.4.0 (its own notices list author, page and licence per file):

- Bed-Drone-Deep-Loop.ogg: Fission9, https://freesound.org/people/Fission9/sounds/567220/, CC0 1.0
- Bed-Room-Tone.ogg: Sheyvan, https://freesound.org/people/Sheyvan/sounds/570015/, CC0 1.0
- Bed-Room-Tone-Electrical-Buzz.ogg: Resaural, https://freesound.org/people/Resaural/sounds/626096/, CC0 1.0
- Bed-Stream.ogg: Nox_Sound, https://freesound.org/people/Nox_Sound/sounds/548373/, CC0 1.0
- Bed-Wind.ogg: keweldog, https://freesound.org/people/keweldog/sounds/181801/, CC0 1.0
- Detail-Fire-Crackles.ogg: ahriik, https://freesound.org/people/ahriik/sounds/508110/, CC0 1.0
- Detail-Neon-Hum.ogg: ftpalad, https://freesound.org/people/ftpalad/sounds/119910/, CC0 1.0
- Door-Creak-Short.ogg: JarredGibb, https://freesound.org/people/JarredGibb/sounds/219499/, CC0 1.0
- Door-Wood-Open-Close.ogg: amholma, https://freesound.org/people/amholma/sounds/344360/, CC0 1.0
- Footsteps-Floorboards.ogg: conleec, https://freesound.org/people/conleec/sounds/148466/, CC0 1.0
- Footsteps-Grass-Boots.ogg: Fission9, https://freesound.org/people/Fission9/sounds/521587/, CC0 1.0
- Wood-Crack.ogg: utsuru, https://freesound.org/people/utsuru/sounds/183450/, CC0 1.0
- Drip-Single.ogg: beskhu, https://freesound.org/people/beskhu/sounds/273870/, CC0 1.0
- Mid-Rain-Indoor-Cabin-Roof.ogg: PhilllChabbb, https://freesound.org/people/PhilllChabbb/sounds/232731/, CC0 1.0
- Mid-Rain-On-Canopy.ogg: soundrecorder7, https://freesound.org/people/soundrecorder7/sounds/167034/, CC0 1.0
- Mid-Rain-Steady-Close.ogg: loopbasedmusic, https://freesound.org/people/loopbasedmusic/sounds/157487/, CC0 1.0
- Mid-Ventilation-Hum.ogg: moai15, https://freesound.org/people/moai15/sounds/336387/, CC0 1.0
- Thunder-Distant-Rumble.ogg: Kragnour, https://freesound.org/people/Kragnour/sounds/473864/, CC0 1.0
- Thunder-Mid-Crack-Rumble.ogg: Fission9, https://freesound.org/people/Fission9/sounds/534023/, CC0 1.0
- Wind-Gust-Corridor.ogg: joseph.larralde, https://freesound.org/people/joseph.larralde/sounds/352421/, CC0 1.0

From npm `game-sound-effects` 0.2.6: `impact-sounds/` and `rpg-audio/` are by Kenney (kenney.nl); `opengameart/` and
`freesound/` are clips from OpenGameArt and Freesound (FSD50K) that the package lists as CC0. The files used are the names
in `tools/sound/make_v3_rich.py`. Its forest recordings have birds in them and are left out (no animal sounds).
