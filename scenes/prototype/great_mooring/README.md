# The Great Mooring (#1180)

The first dungeon: one connected place under the home island. Nothing loads between rooms. The plan,
the player's path and what a save keeps are in [MAP.md](MAP.md). How to play it is in
[PLAYTEST.md](PLAYTEST.md).

## Where things are

| Part | File |
|---|---|
| The scene to run | `expedition.tscn`, `scripts/great_mooring/expedition.gd` |
| Every room's place, floor and joins | `tools/mooring/map.json` (check with `py tools/mooring/map.py`) |
| The same numbers for the game | `scripts/great_mooring/map_data.gd` |
| Falls cave, Mill Hall and well, sluices, crossing | `scripts/great_mooring/spaces/` |
| Black stair and nest | `scripts/great_mooring/roots/guardians_nest.gd` |
| The well down from the nest | `scripts/great_mooring/roots/swallow.gd` |
| The Gullet (the boss) | `scripts/gullet/`, `shaders/gullet/`, models by `tools/gullet/`. By itself: `gullet_trial.tscn` |
| Chain chamber | `rooms/13_chain_chamber.tscn`, `scripts/great_mooring/roots/chain_chamber.gd` |
| Cave rock | `scripts/great_mooring/cave.gd`, `shaders/great_mooring/cave_rock.gdshader` |
| Sounds | `scripts/great_mooring/sounds.gd` |
| Hands on levers, wheels and capstans | `scripts/great_mooring/hands_on.gd`, clips by `tools/anim/lever_clips.py` |

The rooms are built by their scripts when the scene runs, so the editor's 3D view is mostly empty.
Change a number in the script and run the scene again.

## Rules to keep

- Positions are island metres: x east, z south, y above the sea. The Mill Hall is turned half round and
  the nest a quarter, so their scripts use their own directions; `space.gd` has the helpers.
- What the player stands on or bumps into is a plain box. The rock is only a skin over it.
- Bright gold is only for rings the clawshot can hook. Other brass is dull.
- No text explains a puzzle. Only short button prompts are allowed.
- The private models and sounds are under `assets/third_party/`. Each has a plain stand-in, so the
  dungeon can be finished without them.
