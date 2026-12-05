# Unwritten Memories

*(Operation 004.)* A first-person horror prologue. Claire, a writer, comes to in a small
1950s–60s hospital ward, abandoned for decades, at night in the rain. Three jointed shop
mannequins (a man, a woman and a child) move only when nobody is looking at them, and five
one-time encounters wait in the ward. Opening the door at the east end of the corridor ends
the prologue; a short cinematic in her woodland cabin follows, then the main menu.
Operation 000 (one room, commit `eb12a74`), Operation 001 (branch `backup/op001-20261205`),
Operation 002 (`backup/op002-20261205`) and Operation 003 (`backup/op003-20261205`) are
preserved.

- **Main menu:** a live view across a lake at night to the writer's lit cabin, rain on the
  water, drifting mist, reeds and trees in the wind, and the hospital rising dark above the
  forest behind. New Game, Continue (disabled until saving exists), Settings, Credits, Exit.
- **Opening:** Claire wakes blurred and dulled, breathes, mutters, shakes her head; focus and
  sound return and control comes back as her vision steadies.
- **Inner monologue:** a few understated lines, each said at most once, never during an
  encounter, subtitled (`src/monologue/`, `assets/dialogue/claire_monologue.json`). Recordings
  are proposed in `docs/DIALOGUE_MANIFEST.md` and not yet generated: until then the
  subtitles appear alone and her breathing is silent.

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
- **Things to use (E):** whatever E would use is subtly highlighted when it is in reach and
  in view. Working doors (one press opens or closes them) (closed doors also bar the mannequins' routes), a
  hanging bulb with its own pull cord in every room and along the corridor, an
  old-fashioned master fuse in the nurses' station that cuts the whole ward (each cord
  keeps its position), an old doll, a crib and a walking cane. Store, linen and the
  stairwell exit are locked.
- **Encounters (once per session):** *the doll* (ward), *the cane* (nurses' station),
  *the burn ward* (room B, under the BURN WARD sign), *the sink* (room A: look into the
  mirror, then down into the basin) and *the carnival window* (the shared ward's west
  window: go towards it; a red balloon hangs outside). The crib is a prop only.
- **Claire (MPFB):** a slim woman in her thirties with long dark brown hair, in an oatmeal
  fisherman sweater, wool trousers and ankle boots, generated with MPFB 2 (MakeHuman for
  Blender). Her feet step and stay planted, her torso and head follow your view, her arms
  swing; looking down you see her body, legs and feet. Using something acts at once (no
  reaching animation). Clothing rustles and she breathes softly (more heavily during and
  after an encounter). Head and hair are not drawn by your own camera but appear in
  mirrors and in your shadow.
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
| E | Use what is highlighted: doors, pull cords, fuse, doll, crib, cane, the door at the end of the corridor |
| F1 | Toggle clean / found-footage rendering (remembered) |
| F2 | Toggle Steam Audio / native Godot spatialisation (remembered) |
| F3 / F4 | Music quieter / louder (3 dB steps; remembered) |
| F5 | Music off / on (remembered) |
| Esc | Pause: Resume, Settings, Return to Menu, Exit |

The game starts in the main menu (fullscreen). Settings (also in the pause menu): master,
music and voice volume, music on/off, subtitles, Steam Audio, found footage, fullscreen,
V-Sync, render resolution, shadow quality, mouse sensitivity; kept in `user://settings.cfg`. **Use headphones**: binaural rendering is
designed for headphones, not speakers. There is no HUD; mode changes are printed to the
console (run the `*.console.exe` wrapper to see them).

## Running

- **Windows build:** unzip and run `UnwrittenMemories.exe`. Keep the DLLs (`phonon.dll`,
  `GPUUtilities.dll`, `TrueAudioNext.dll`, `nexus_resonance.dll`) and `UnwrittenMemories.pck` in the
  same folder. A dedicated GPU is recommended: the ward uses SDFGI, volumetric fog and up
  to two extra mirror views.
- **From source:** open the folder in Godot 4.6.3 and press F5. The Nexus Resonance editor
  plugin must stay enabled: its export plugin copies the Steam Audio DLLs next to the exported
  executable.
- **Export (Windows):** `godot --headless --path . --export-release "Windows Desktop" build/windows/UnwrittenMemories.exe`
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
| `src/app/` | Game scene, settings, global toggles (F1-F5), pause, opening sequence, end of the prologue |
| `src/menu/` | Main menu: the live lake scene, menu style, settings panel, pause menu, credits |
| `src/monologue/` | Claire's inner monologue (event cues, queue, recordings) and subtitles |
| `src/environment/` | Ward wiring (acoustic geometry, collision, wet/frosted glass), decay surface shader |
| `src/entity/` | The mannequins: variants, pose rig with fingers, visibility (direct, peripheral, mirror), behaviour, route graph, scripted control, ragdoll, rolling heads |
| `src/interaction/` | E-key interaction ray, interaction zones, the in-reach highlight |
| `src/props/` | Doors, locked doors, hanging bulbs, master fuse and power grid, interactable props |
| `src/events/` | Reusable event system: triggers (interact, room entry, proximity, sequential gaze), `Encounter` base, `EventContext` steps |
| `src/encounters/` | The doll, cane, burn ward, sink and carnival window encounters (with the 3D red balloon); the Burn Ward glow |
| `src/cabin/` | The End of Prologue cabin: room, posed body, cinematic |
| `src/creatures/` | Spiders and cockroaches (shader-animated legs, population director) |
| `src/mirror/` | Real-time planar mirrors (reflected off-axis camera) and the aged-mirror shader |
| `src/weather/` | Lightning and distance-dependent thunder |
| `src/audio/` | `SpatialEmitter` (Steam Audio / native per source), `AudioDirector` (one-shots, loops, travelling sources, layers, loudness targets, perception filter), `AmbienceDirector` (room tone, drones, random occurrences), `MusicDirector`, glass scratching |
| `src/player/` | First-person walker, Claire's MPFB body (procedural feet, torso, arms), `LimbIK` (two-bone IK, finger curl), breathing |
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
