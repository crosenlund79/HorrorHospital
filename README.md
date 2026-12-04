# Operation 000 — The Room

A standalone first-person **audiovisual prototype**, not a game: one hospital room at night,
built to find out what audiovisual quality is achievable before further development.
Priority order: **audio > graphics > everything else.**

- **Engine:** Godot **4.6.3-stable**, Forward+ renderer.
- **Spatial audio:** [Nexus Resonance](https://github.com/MichaelKulzer/nexus-resonance) **1.2.0**
  (GDExtension, MIT), bundling Valve **Steam Audio 4.8.1** (Apache-2.0). Binaural HRTF, raycast
  occlusion, frequency-dependent transmission, realtime 2nd-order ambisonic convolution
  reverb from ray-traced reflections (Embree).
- **Target:** Windows x86-64 (64-bit). A Linux build of the extension is included for development.

## Controls

| Key | Action |
| --- | --- |
| W A S D | Walk |
| Mouse | Look |
| F1 | Toggle clean / found-footage rendering |
| F2 | Toggle Steam Audio / native Godot spatialisation |
| Esc | Quit |

The game starts straight in the room (fullscreen). **Use headphones**: binaural rendering is
designed for headphones, not speakers. There is no HUD; mode changes are printed to the
console (run the `*.console.exe` wrapper to see them).

## Running

- **Windows build:** unzip and run `Operation000.exe`. Keep the DLLs (`phonon.dll`,
  `GPUUtilities.dll`, `TrueAudioNext.dll`, `nexus_resonance.dll`) and `Operation000.pck` in the
  same folder.
- **From source:** open the folder in Godot 4.6.3 and press F5. The Nexus Resonance editor
  plugin must stay enabled: its export plugin copies the Steam Audio DLLs next to the exported
  executable.
- **Export (Windows):** `godot --headless --path . --export-release "Windows Desktop" build/windows/Operation000.exe`
  with the 4.6.3 export templates installed.

## Replacing graphics and audio

Drop files into a `custom/` folder next to the executable (or the project's `custom/` folder
when running from source) and restart the game. No rebuild is needed.

```
custom/audio/<name>.ogg       replaces assets/audio/template_<name>.ogg   (Ogg Vorbis)
custom/graphics/<name>.png    replaces assets/graphics/template_<name>.jpg (PNG)
```

Examples: `custom/audio/rain_glass.ogg`, `custom/audio/scratch_3.ogg`,
`custom/graphics/wall_albedo.png`. A missing or undecodable file falls back to the bundled
template with a warning. Positional sounds should be **dry mono**; Steam Audio adds
direction, distance, occlusion and room acoustics. The full contract is in `assets/README.md`.

## Layout

| Path | Purpose |
| --- | --- |
| `src/app/` | Entry scene, global toggles (F1/F2/Esc) |
| `src/environment/` | Room wiring (acoustic geometry, wet glass), glass shader, wall clock |
| `src/weather/` | Lightning and distance-dependent thunder |
| `src/audio/` | `SpatialEmitter` (Steam Audio / native per source), glass scratching events |
| `src/player/` | First-person walker and footsteps |
| `src/perception/` | Found-footage camera pipeline; independent of the environment |
| `src/core/` | Runtime asset resolver and texture overrides |
| `assets/` | `template_` audio/graphics, materials, models, Steam Audio configs and acoustic materials |
| `tools/` | Blender model builder, material/import helpers, capture and audio probes |
| `tests/` | GUT unit and integration tests |
| `docs/ASSETS_AND_LICENSES.md` | Every external asset and its licence |

## Tests

```
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json
godot --path . --script tools/verify_steam_audio.gd     # runtime Steam Audio readback (needs a display)
```

The tests check behaviour and contracts only. **They do not, and cannot, validate how the room
sounds or looks**; that needs a listening/viewing session with headphones (see the manual
checklist in `tests/README.md`).

## Project rules

Development follows `CLAUDE.md` and `docs/GODOT_CLAUDE_GUIDELINES.md`; decisions and approvals
are recorded in `docs/PROJECT_BRIEF.md`, deferred observations in `docs/BACKLOG.md`.
