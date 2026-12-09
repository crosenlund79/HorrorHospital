# Memory modules — interface (R001)

The Hall of Memories is a **hub-and-instance** game. The hub (`src/hall/hall_game.tscn`, `MemoryGame`) stays loaded the whole time. It holds the player, audio, monologue, pause menu, the central state (`MemoryGameState`) and the registry (`MemoryRegistry`). Under its `World` node exactly **one** environment is active: the hallway of the current elevation (`Hallway`) or one memory (`MemoryModule`).

- **Knock:** if the memory is accessible, the lock clicks and the memory's scene starts loading in a background thread.
- **Enter the portal:** the hallway is freed, the memory scene is instantiated, `begin(context)` is called and Claire is placed at the `Entry` marker.
- **Leave:** the memory emits a `MemoryResult`. The hub applies it to the state **once** (each visit has a token), frees the memory and rebuilds the hallway from the state.

## Files of a memory

```
src/memories/<folder>/
  memory_<id>.tres   MemoryDefinition: metadata only (one memory per file; several may share a scene)
  <name>.tscn        root node with a script extending MemoryModule, and an "Entry" Marker3D (-Z = facing)
  <name>.gd          the memory's logic; local assets live in the folder too
```

**Registering:** put the folder under `src/memories/` (folders starting with `_` are ignored). Every `MemoryDefinition` found there at start-up is registered, so no other file changes. To put the memory behind a door, add its ID to an elevation's `door_memories` (`src/hall/elevations/elevation_N.tres`). The developer tools (F10) can enter any registered memory directly.

**Start from** `src/memories/_template/` (scene, script and definition with id 9999).

## MemoryDefinition (metadata, never loads the scene)

| Field | Meaning |
| --- | --- |
| `id` | Numerical memory ID shown on the door sign (`#4711`). It belongs to the memory, not to a door. |
| `internal_name`, `description`, `potential_rewards` | Shown only by Cheat Mode and the developer tools. |
| `room_type` | `ORDINARY`, `GOAL` (the way up) or `WRONG_TURN` (false floor, the way down). |
| `elevation` | The elevation the memory belongs to. |
| `scene_path` | The playable scene. |
| `requires_grant`, `requires_items`, `requires_passed`, `requires_recovered` | Access requirements. With none, the memory is open. |
| `settings` | Free-form dictionary for the module, read through `context.setting(key, default)`. |

## MemoryContext (core → memory; copies, read-only)

`memory_id`, `definition`, `elevation`, `is_lowest_elevation`, `is_top_elevation`, `ascent` (the elevation's way up: `staircase` / `ladder` / `elevator` / `rope`), `items`, `recovered`, `stress` (0..1), `previous_outcome` (`""`, `pass`, `fail`, `abandoned`), `cheat_mode`, `settings`, `visit`. Helpers: `has_item()`, `has_recovered()`, `setting()`.

## MemoryModule (the scene's script)

- Override `_on_begin()` to set up the environment and puzzle from `context`.
- End the visit with `pass_memory(fields)`, `fail_memory(fields)`, `abandon()` or `finish(outcome, fields)`. Only the first call counts.
- Optional `fields` (all optional): `items`, `grant_access` (memory IDs), `recovered`, `clues` (the token `"wrong_turn"` reveals this elevation's Wrong Turn room; other strings are stored as given), `stress_delta` (0..1 scale; the default is +0.25 on fail and −0.05 on pass), `elevation_change` (+1 up, −1 down).
- Optional overrides: `entry_transform()`, `force_outcome(outcome)` (developer tools; attach your rewards to a forced pass), `cleanup()` (call `super`).
- Helpers: `loop_sound()` (stopped automatically), `play_sound()`, `thought(text)` (subtitle), `player()`. Use `MemoryKit` for code-built rooms (hospital materials, colliders, lamps, labels, usable things, portals).

**A memory must not** touch the hallway, the inventory, stress, progression or other memories. It must not keep references beyond its own visit, and it must never kill Claire. It reads its context and answers with a result. A way out (`MemoryKit.portal(...)` → `abandon`) is expected.

## Elevations, Goal and Wrong Turn rooms

- Each elevation (`ElevationDefinition`) lists its door memories and its `ascent`.
- The shared Goal room builds the elevation's ascent and passes with `elevation_change = +1`. It currently supports staircase, ladder, rope and cage lift.
- The shared Wrong Turn room fails with `elevation_change = -1`. On the lowest elevation, Claire returns safely to the same hallway.
- Revisiting an elevation applies `MemoryGameState.reshuffle`: unchanged (the default), shuffle unresolved, or shuffle all. It can be set in the developer tools.
- Cheat Mode (Settings → Developer & Cheats) only **discloses** metadata on the map and in door prompts. The F10 developer actions are separate.

## Checks

`godot --headless --path . -s tools/r001_check.gd` drives the real hub through the main flows and prints the result of each check.
