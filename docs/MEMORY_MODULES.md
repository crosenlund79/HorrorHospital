# Memory modules — interface (R001, extended in R002) and register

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
| `origin` (R002) | `UNKNOWN` (no reveal), `PERSONAL` or `FICTIONAL`: what a pass reveals. Provisional and configurable; the developer tools can override it per memory. |
| `ask_recognition`, `reveal_medium`, `reveal_title`, `reveal_text` (R002) | Whether the recognition question "Does this memory belong to me?" is asked, and the object that settles the origin: `manuscript`, `photograph` (a sepia print of what Claire is looking at), `recording` (a tape transcript, one line per line) or `text`. Each can also be overridden in `settings`. |

## MemoryContext (core → memory; copies, read-only)

`memory_id`, `definition`, `origin` (R002: `""`, `personal`, `fictional`), `elevation`, `is_lowest_elevation`, `is_top_elevation`, `ascent` (the elevation's way up: `staircase` / `ladder` / `elevator` / `rope`), `items`, `recovered`, `stress` (0..1), `previous_outcome` (`""`, `pass`, `fail`, `abandoned`), `cheat_mode`, `settings`, `visit`. Helpers: `has_item()`, `has_recovered()`, `setting()`.

## MemoryModule (the scene's script)

- Override `_on_begin()` to set up the environment and puzzle from `context`.
- End the visit with `pass_memory(fields)`, `fail_memory(fields)`, `abandon()` or `finish(outcome, fields)`. Only the first call counts.
- Optional `fields` (all optional): `items`, `grant_access` (memory IDs), `recovered`, `clues` (the token `"wrong_turn"` reveals this elevation's Wrong Turn room; other strings are stored as given), `stress_delta` (0..1 scale; the default is +0.25 on fail and −0.05 on pass), `elevation_change` (+1 up, −1 down).
- **Origin reveal (R002):** on a pass, if the memory has an origin, `finish()` first presents it (`OriginReveal`: the question, then the object, then PERSONAL "This happened to me." or FICTIONAL "I wrote this.") and puts the answer in the result's `recognition` (`yes`, `no`, `unsure`, `""` if not asked) and `origin`. Completion and recognition are separate outcomes; the state records both (`MemoryGameState.origins`) and the hallway's blank lower sign then shows the origin. Pass `skip_reveal: true` to skip it; override `_present_origin()` to present it through something in the memory first.
- Optional overrides: `entry_transform()`, `force_outcome(outcome)` (developer tools; attach your rewards to a forced pass), `cleanup()` (call `super`), and for the developer tools `dev_phases()` (the memory's major phases, in order) and `dev_trigger(phase)`.
- Helpers: `loop_sound()` (stopped automatically), `play_sound()`, `loop_2d()` / `fade_2d()` (non-positional layers: wind all round, heartbeat, underwater), `hold_player(on)`, `thought(text)` (subtitle), `player()`. `cleanup()` undoes anything a memory did to Claire's view or body (roll, look offset, speed, physics, look lock) and the perception filter. Use `MemoryKit` for code-built rooms (hospital materials, colliders, lamps, labels, usable things, portals, `prop()` for imported models). `MemoryKit.acoustic()` / `acoustic_all()` give boxes Steam Audio geometry (occlusion, reflections) through the central lifecycle: call them only while building in `_on_begin()`, never later in a visit.

**A memory must not** touch the hallway, the inventory, stress, progression or other memories. It must not keep references beyond its own visit, and it must never kill Claire. It reads its context and answers with a result. A way out (`MemoryKit.portal(...)` → `abandon`) is expected.

## Elevations, Goal and Wrong Turn rooms

- Each elevation (`ElevationDefinition`) lists its door memories and its `ascent`.
- The shared Goal room builds the elevation's ascent and passes with `elevation_change = +1`. It currently supports staircase, ladder, rope and cage lift.
- The shared Wrong Turn room fails with `elevation_change = -1`. On the lowest elevation, Claire returns safely to the same hallway.
- Revisiting an elevation applies `MemoryGameState.reshuffle`: unchanged (the default), shuffle unresolved, or shuffle all. It can be set in the developer tools.
- Cheat Mode (Settings → Developer & Cheats) only **discloses** metadata on the map and in door prompts. The F10 developer actions are separate.

## Checks

`godot --headless --path . -s tools/r001_check.gd` drives the real hub through the main flows and prints the result of each check. `godot --headless --path . -s tools/r002_check.gd` completes each of the six R002 memories through its own interactions, checks the result, the origin and recognition, the return to the hallway and Steam Audio, the origin reveal itself and the Cheat Mode gate of the developer tools.

## Developer tools (F10, only with Cheat Mode on)

Enter any memory, restart the current memory, return to the hallway, trigger the current memory's phases (`dev_phases()`), force pass or fail, override a memory's origin, test the personal or fictional reveal in each medium (nothing recorded), set stress, give items, unlock doors, change elevation and the reshuffle policy. F10 does nothing while Cheat Mode is off, and the panel closes if Cheat Mode is turned off.

## Memory register

Origins are provisional (configurable in each definition or overridden from the developer tools). Goal and Wrong Turn rooms have no origin and no reveal.

| ID | Elevation | Name (folder) | Type | Origin / reveal | Requires | Gives |
| --- | --- | --- | --- | --- | --- | --- |
| 4711 | 1 | Ward Rounds (`ward_rounds`) | ordinary | fictional / manuscript | — | access #4715 |
| 4712 | 1 | The Stopped Clock (`stopped_clock`) | ordinary | fictional / manuscript | — | item `brass_key` |
| 4713 | 1 | The Locked Cabinet (`locked_cabinet`) | ordinary | personal / photograph | `brass_key` | clue: the Wrong Turn |
| 4714 | 1 | Loose Boards (`wrong_turn`) | Wrong Turn | — | — | (fall) |
| 4715 | 1 | The Stairwell (`goal_room`) | Goal | — | grant | ascent (staircase) |
| **4716** | 1 | **M001 The Balancing Act** (`balancing_act`) | ordinary | personal / photograph | — | item `fountain_pen`; info `the_drop` |
| **4718** | 1 | **M002 The Spider Room** (`spider_room`) | ordinary | personal / recording | `fountain_pen` | item `red_tin`; info `the_red_tin` |
| 5203 | 2 | Three Lamps (`lamp_sequence`) | ordinary | personal / text | — | access #5211 |
| 5207 | 2 | The Rug Room (`wrong_turn`) | Wrong Turn | — | — | (fall) |
| 5211 | 2 | The Ladder Shaft (`goal_room`) | Goal | — | grant | ascent (ladder) |
| **5213** | 2 | **M003 The Fitting Room** (`mannequin_room`) | ordinary | fictional / manuscript | — | access #5224; info `fitting_room` |
| 5219 | 2 | The Typed Page (`cabin_page`) | ordinary | fictional / manuscript | — | clue |
| **5224** | 2 | **M004 The Burn Room** (`burn_room`) | ordinary | fictional / manuscript | grant (#5213) | info `the_fire_report` |
| 6001 | 3 | The Stopped Clock (Nine) (`stopped_clock`) | ordinary | personal / recording | — | info `clock_nine` (opens #6009) |
| 6004 | 3 | Soft Floor (`wrong_turn`) | Wrong Turn | — | — | (fall) |
| 6009 | 3 | The Rope (`goal_room`) | Goal | — | #6001 passed | ascent (rope; end of prototype) |
| **6012** | 3 | **M005 The Pump Room** (`drowning`) | ordinary | personal / text | — | access #6017; info `the_pump_room` |
| **6017** | 3 | **M006 The Sound Room** (`sound_room`) | ordinary | fictional / recording | grant (#6012) | info `the_sound_room` |

Module settings of the six (in each `memory_<id>.tres`): M001 `reveal_at` (0.33 of the rope), `balance` (forgiveness), `scripted_fall_at` (a progress at which she always falls, then is put back: not a failure; −1 off), `fall_stress`; M002 `density` (spiders); M003 `pace` (how often they move); M005 `rise_seconds` (220), `breath_seconds` (45); M006 `pace` (gaps between sounds), `seed`, `cell`, `size` (the maze); all `items`, `grant`, `recovered`.
