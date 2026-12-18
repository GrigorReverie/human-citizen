# Sound kit

Every sound in the game is made from maths when the game starts (no sound files), a few per frame so nothing stalls.

- `synth.gd` SoundSynth: noise, biquad filters, thump / burst / grains / ring / tone, echo, loops, `to_wav`.
- `sound_kit.gd` SoundKit: the named recipes (`SoundKit.names()`), the old HTML game's footsteps, engine growl and start-up, ramp, weather and voice ported from `classic.html`, plus the new ones built from the same parts.
- `game_sound.gd` GameSound: the one node that plays them. Feet come from `Fx.step_cb`; ships, weather, the captain and fights are read from the game each frame. Mutes with `GameSound.muted`.
- Music: `systems/sound_mix.gd` sets the iOS audio session to "ambient" so the game plays alongside the phone's music; GameSound re-applies it after the first tap.

Rules (Grigor 2026-12-18): calm and low, nothing busy. No animal sounds, nothing for a suit, no interface sounds, no ships passing in the distance.

Add a sound: write `_name(sr)` in sound_kit.gd, add it to `names()`, `recipe()` and (for loops) `LOOPS`, give it a level in `GameSound.VOL` / `BED`, and play it from game_sound.gd. `tests/sound_test.gd` checks it renders clean.
