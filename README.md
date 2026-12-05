# Operation 003 — Beyond the Ward

A first-person **audiovisual and supernatural-behaviour sandbox**, not a game: a small
1950s–60s hospital ward, abandoned for decades, at night in the rain. Three jointed shop
mannequins (a man, a woman and a child) move only when nobody is looking at them, and five
one-time encounters wait in the ward. You have a body now: you see your arms, hands, legs
and feet, your shadow and your reflection, and your hand reaches for what you use. Opening
the door at the east end of the corridor ends the prologue; a short cinematic in a
woodland cabin follows. Operation 000 (one room, commit `eb12a74`), Operation 001 (one
mannequin, branch `backup/op001-20261205`) and Operation 002 (branch
`backup/op002-20261205`) are preserved.

- **The ward:** main corridor, shared ward (five beds), two patient rooms, nurses' station,
  bathroom. Natural decay: flaking two-tone paint along its crack network, rising damp and
  tide marks, leak streaks, exposed plaster, restrained moss in the wettest corners, rusted
  iron beds, stained mattresses, cracked tiles, plaster debris.
- **The mannequins:** adult male, adult female and child; beige, featureless oval heads,
  ball joints and two-segment fingers. Each is frozen whenever any part of it is in your
  view (peripheral vision included; walls, doors and furniture block sight). Unobserved
  they rock stiffly from leg to leg between resting places, pivot on their heels, sit on a
  bed; they never share a resting place. Sometimes, as one comes into view, you catch the
  last fraction of a movement. They do not chase you. Broken figures (fallen, headless)
  put themselves back together once nobody has seen any piece of them for a while.
- **Things to use (E):** working doors (closed doors also bar the mannequins' routes), a
  hanging bulb with its own pull cord in every room and along the corridor, an
  old-fashioned master fuse in the nurses' station that cuts the whole ward (each cord
  keeps its position), an old doll, a crib and a walking cane. Store, linen and the
  stairwell exit are locked.
- **Encounters (once per session):** *the doll* (ward), *the cane* (nurses' station),
  *the burn ward* (room B, under the BURN WARD sign), *the sink* (room A: look into the
  mirror, then down into the basin) and *the carnival window* (the shared ward's west
  window: go towards it). The crib is a prop only.
- **The player's body (MPFB):** an adult woman in a fisherman sweater, wool trousers and
  ankle boots, generated with MPFB 2 (MakeHuman for Blender). Her feet step and stay
  planted, her torso and head follow your view, her arms swing; looking down you see
  belly, hands, legs and feet. Using something (E) walks you up to it if needed and her
  hand reaches it - door handles, pull cords (pinched), the fuse lever, the doll, the
  cane, the crib - with an object-specific grip and fingers; the action happens when the
  hand touches. Clothing rustles, the hand's contact sounds, and she breathes softly
  (more heavily during and after an encounter). Head and hair are not drawn by your own
  camera but appear in mirrors and in your shadow.
- **Soundscape:** room tone and three drone layers (low, mid, high) blend independently
  and slowly; distant building sounds and rare, faint supernatural sounds (whispers,
  sobbing, a child's laughter, breathing, footsteps that walk past) come from random
  places, independently of any real danger. Three soft music themes play in random order
  with long crossfades and long silences (F3/F4/F5).
- **Burn Ward glow:** now and then, from the corridor, a silent orange firelight fills the
  Burn Ward for a few seconds and is gone.
- **End of Prologue:** the door at the end of the corridor (east) opens; fade to black,
  "End of Prologue", then the cabin.
- **Ward life:** a few spiders on the walls and cockroaches across the floors, appearing
  now and then and slipping away when you come close.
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
| E | Use: doors, pull cords, fuse, doll, crib, cane, the door at the end of the corridor |
| F1 | Toggle clean / found-footage rendering |
| F2 | Toggle Steam Audio / native Godot spatialisation |
| F3 / F4 | Music quieter / louder (3 dB steps; remembered) |
| F5 | Music off / on (remembered) |
| Esc | Quit |

The game starts straight in room A of the ward (fullscreen). **Use headphones**: binaural rendering is
designed for headphones, not speakers. There is no HUD; mode changes are printed to the
console (run the `*.console.exe` wrapper to see them).

## Running

- **Windows build:** unzip and run `Operation003.exe`. Keep the DLLs (`phonon.dll`,
  `GPUUtilities.dll`, `TrueAudioNext.dll`, `nexus_resonance.dll`) and `Operation003.pck` in the
  same folder. A dedicated GPU is recommended: the ward uses SDFGI, volumetric fog and up
  to two extra mirror views.
- **From source:** open the folder in Godot 4.6.3 and press F5. The Nexus Resonance editor
  plugin must stay enabled: its export plugin copies the Steam Audio DLLs next to the exported
  executable.
- **Export (Windows):** `godot --headless --path . --export-release "Windows Desktop" build/windows/Operation003.exe`
  with the 4.6.3 export templates installed.

## Replacing graphics and audio

Drop files into a `custom/` folder next to the executable (or the project's `custom/` folder
when running from source) and restart the game. No rebuild is needed.

```
custom/audio/<name>.ogg|.wav|.mp3   replaces the packaged sound <name>
custom/graphics/<name>.png          replaces assets/graphics/template_<name>.jpg (PNG)
```

Sounds come in **variation sets**: `<name>.<ext>` and/or `<name>_1`, `<name>_2`, … Any
number works, one included; one is picked at random each time. A numbered file replaces the
packaged variation with that number (or adds one); an un-numbered file replaces the whole
set. Lookup order: `custom/audio/` → `assets/audio/_inbox/` (audio delivered into the
project, packaged with the build) → `assets/audio/template_*`. Every name the game asks for
is listed in `docs/AUDIO_MANIFEST.md`; a sound that does not exist anywhere stays silent and
nothing waits for it. Examples: `custom/audio/door_open_2.wav`, `custom/audio/enc_fire_roar.ogg`,
`custom/graphics/plaster_albedo.png`. A missing or undecodable file falls back to the bundled
asset with a warning. Positional sounds should be **dry mono**; Steam Audio adds
direction, distance, occlusion and room acoustics. The full contract is in `assets/README.md`.

## Layout

| Path | Purpose |
| --- | --- |
| `src/app/` | Entry scene, global toggles (F1-F5/Esc), end of the prologue |
| `src/environment/` | Ward wiring (acoustic geometry, collision, wet/frosted glass), decay surface shader |
| `src/entity/` | The mannequins: variants, pose rig with fingers, visibility (direct, peripheral, mirror), behaviour, route graph, scripted control, ragdoll, rolling heads |
| `src/interaction/` | E-key interaction ray and interaction zones |
| `src/props/` | Doors, locked doors, hanging bulbs, master fuse and power grid, interactable props |
| `src/events/` | Reusable event system: triggers (interact, room entry, proximity, sequential gaze), `Encounter` base, `EventContext` steps |
| `src/encounters/` | The doll, cane, burn ward, sink and carnival window encounters; the Burn Ward glow |
| `src/cabin/` | The End of Prologue cabin: room, posed body, cinematic |
| `src/creatures/` | Spiders and cockroaches (shader-animated legs, population director) |
| `src/mirror/` | Real-time planar mirrors (reflected off-axis camera) and the aged-mirror shader |
| `src/weather/` | Lightning and distance-dependent thunder |
| `src/audio/` | `SpatialEmitter` (Steam Audio / native per source), `AudioDirector` (one-shots, loops, travelling sources, layers, loudness targets, perception filter), `AmbienceDirector` (room tone, drones, random occurrences), `MusicDirector`, glass scratching |
| `src/player/` | First-person walker, the MPFB body (procedural feet, torso, arms), `HandReach` (IK reaching with grips), breathing |
| `src/perception/` | Found-footage camera pipeline; vision distortion layer (independent of found footage) |
| `src/core/` | Runtime asset resolver and texture overrides |
| `assets/` | `template_` audio/graphics, materials, models, Steam Audio configs and acoustic materials |
| `tools/` | Blender builders (ward, mannequin, props, player body, cabin props), ward scene generator, texture/material/audio processing (imports, loudness, sprint step extraction), cabin asset fetch, capture and audio probes |
| `tests/` | GUT unit and integration tests |
| `docs/ASSETS_AND_LICENSES.md` | Every external asset and its licence |

## Tests

```
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json
godot --path . --script tools/verify_steam_audio.gd     # runtime Steam Audio readback (needs a display)
```

The tests check behaviour and contracts only. **They do not, and cannot, validate how the ward
sounds or looks, or whether the mannequins and encounters are frightening**; that needs a listening/viewing session with headphones (see the manual
checklist in `tests/README.md`).

## Project rules

Development follows `CLAUDE.md` and `docs/GODOT_CLAUDE_GUIDELINES.md`; decisions and approvals
are recorded in `docs/PROJECT_BRIEF.md`, deferred observations in `docs/BACKLOG.md`.
