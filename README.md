# Operation 001 — The Ward

A first-person **audiovisual and supernatural-behaviour sandbox**, not a game: a small
1950s–60s hospital ward, abandoned for decades, at night in the rain. It holds one entity,
a jointed vintage shop mannequin that only moves when nobody is looking at it.
Operation 000 (one room) is preserved in the git history (commit `eb12a74`).

- **The ward:** main corridor, shared ward (five beds), two patient rooms, nurses' station,
  bathroom. Natural decay: flaking two-tone paint along its crack network, rising damp and
  tide marks, leak streaks, exposed plaster, restrained moss in the wettest corners, rusted
  iron beds, stained mattresses, cracked tiles, plaster debris.
- **Entity 001, the mannequin:** frozen whenever any part of it is in your view (peripheral
  vision included; walls, doors and furniture block sight). Unobserved it rocks stiffly
  from leg to leg between resting places, pivots on its heels, sits on a bed. Sometimes,
  as it comes into view, you catch the last fraction of a movement. It does not chase you.
- **Mirrors:** real-time, perspective-correct mirrors in the bathroom and room A. A mirror
  does not freeze the mannequin: what you see in it is the mannequin itself, moving.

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

The game starts straight in room A of the ward (fullscreen). **Use headphones**: binaural rendering is
designed for headphones, not speakers. There is no HUD; mode changes are printed to the
console (run the `*.console.exe` wrapper to see them).

## Running

- **Windows build:** unzip and run `Operation001.exe`. Keep the DLLs (`phonon.dll`,
  `GPUUtilities.dll`, `TrueAudioNext.dll`, `nexus_resonance.dll`) and `Operation001.pck` in the
  same folder. A dedicated GPU is recommended: the ward uses SDFGI, volumetric fog and up
  to two extra mirror views.
- **From source:** open the folder in Godot 4.6.3 and press F5. The Nexus Resonance editor
  plugin must stay enabled: its export plugin copies the Steam Audio DLLs next to the exported
  executable.
- **Export (Windows):** `godot --headless --path . --export-release "Windows Desktop" build/windows/Operation001.exe`
  with the 4.6.3 export templates installed.

## Replacing graphics and audio

Drop files into a `custom/` folder next to the executable (or the project's `custom/` folder
when running from source) and restart the game. No rebuild is needed.

```
custom/audio/<name>.ogg       replaces assets/audio/template_<name>.ogg   (Ogg Vorbis)
custom/graphics/<name>.png    replaces assets/graphics/template_<name>.jpg (PNG)
```

Examples: `custom/audio/rain_glass.ogg`, `custom/audio/mannequin_creak_2.ogg`,
`custom/graphics/plaster_albedo.png`, `custom/graphics/mannequin_face.png`. A missing or undecodable file falls back to the bundled
template with a warning. Positional sounds should be **dry mono**; Steam Audio adds
direction, distance, occlusion and room acoustics. The full contract is in `assets/README.md`.

## Layout

| Path | Purpose |
| --- | --- |
| `src/app/` | Entry scene, global toggles (F1/F2/Esc) |
| `src/environment/` | Ward wiring (acoustic geometry, collision, wet/frosted glass), decay surface shader |
| `src/entity/` | Entity 001: pose rig, visibility (direct, peripheral, mirror), behaviour, route graph |
| `src/mirror/` | Real-time planar mirrors (reflected off-axis camera) and the aged-mirror shader |
| `src/weather/` | Lightning and distance-dependent thunder |
| `src/audio/` | `SpatialEmitter` (Steam Audio / native per source), glass scratching events |
| `src/player/` | First-person walker and footsteps |
| `src/perception/` | Found-footage camera pipeline; independent of the environment |
| `src/core/` | Runtime asset resolver and texture overrides |
| `assets/` | `template_` audio/graphics, materials, models, Steam Audio configs and acoustic materials |
| `tools/` | Blender builders (ward, mannequin), ward scene generator, texture/material/audio processing, capture and audio probes |
| `tests/` | GUT unit and integration tests |
| `docs/ASSETS_AND_LICENSES.md` | Every external asset and its licence |

## Tests

```
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json
godot --path . --script tools/verify_steam_audio.gd     # runtime Steam Audio readback (needs a display)
```

The tests check behaviour and contracts only. **They do not, and cannot, validate how the ward
sounds or looks, or whether the mannequin is frightening**; that needs a listening/viewing session with headphones (see the manual
checklist in `tests/README.md`).

## Project rules

Development follows `CLAUDE.md` and `docs/GODOT_CLAUDE_GUIDELINES.md`; decisions and approvals
are recorded in `docs/PROJECT_BRIEF.md`, deferred observations in `docs/BACKLOG.md`.
