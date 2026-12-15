# systems/ : the old HTML game's code-only systems, ported into the Godot game

One node, `GameSystems` (`main.systems`, added in `halden_main.gd`), holds every system. The rest of the game
touches it in four places only: `hud.gd` (context buttons, hold-rings, unknown button ids go to `press()`),
`captain.gd` (pack and gear weight slows the walk), `vitals.gd` (health is capped by `Lifeline.hp`) and
`halden_main.gd` (creates it). UI pieces (menus, cards, drawing) belong to the interface thread: these files
only supply data, actions and ring entries. No art. Each file has a header saying what it ports.

| File | What | Test |
|---|---|---|
| `items.gd` `ship_state.gd` | item table, stores with sizes and kg, strapped cargo; ship numbers (power, fuel, air, parts, credits) | life_test |
| `ship_life.gd` | T-20 spots: eat, drink, sleep, lights, panel status, boxes, straps, locker, supplies, repair bay, use icons | life_test |
| `day_cycle.gd` `lifeline.gd` `sound_mix.gd` | 32 min day (08:30 start, link `hour=`, `daycycle=0`); health, death, wake in the bunk; ambient audio session on iOS | basics_test |
| `pack.gd` `gear.gd` `tool_jobs.gd` `marks.gd` `docking_collar.gd` `aim_fire.gd` | packs and weight, gear lockers and sealed suits with suit air, tool jobs, chalk and beacon marks, collar, aim-then-fire | gear_test |
| `ship_wear.gd` | parts wear, repair from the parts stock at the bay, air leaks, engine effects on speed, shop | wear_test |
| `jobs.gd` `clues.gd` `talk_learn.gd` | job board and haul missions, pitches, clues as words, talk that learns | work_test |
| `crew_life.gd` | watches, idle life, meals and mood, command wheel orders (watch, rest, fix) | crew_test |
| `world_info.gd` `ghost.gd` | places and discovery, stacks, scan modes, radar, weather chart, town map, Guide me, factions, mobile camps; ghost outline, crawl-only shafts | world_test |
| `voyage.gd` | climb through the clouds, orbit, cruise to Pell and the station, docking, landing from orbit | voyage_test |

Run any suite from `godot-game/game`: `godot --headless --fixed-fps 30 -s res://tests/<name>.gd`.

## Hooks the interface thread can use
- Context buttons: `main.systems.actions()` (on foot) and `flight_actions(t20)` (in the T-20 seat), ids go to `press(id)`.
- Hold-rings: `self_items()` (on the captain), `person_items(who)` (on a person), `ground_items(gp)` (on the ground).
- Data for screens: `life.status_text()`, `wear.report()`, `jobboard.status_line()` and `.offers`, `crew.roster()`,
  `world.poi_list()` and `fold()`, `world.chart(pos)`, `world.radar(centre, range)`, `voyage.status_line()`, `clock.clock_text()`.

## Not ported on purpose
Economy and the ship designer (parked). The Brask versions of the ship spots wait until the Brask is back in play
(the spot tables are in Blender coordinates of the T-20 cabin).
