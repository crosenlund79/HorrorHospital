# Project Brief — Single design and task handoff record

This file **records** decisions and approvals; it never grants them. Only the user can approve scope, in their message in the current conversation. **Undecided = ask, don't choose.**

## Game decisions (user-confirmed only)

- **Game title:** Operation 000 — The Room (an audiovisual prototype, explicitly *not* a game or vertical slice)
- **Godot version (pin minor):** 4.6 (built and tested with 4.6.3-stable). The user delegated the version choice "based on compatibility and technical suitability"; 4.6 was chosen because the Steam Audio integration used (Nexus Resonance 1.2.0) ships prebuilt binaries for it.
- **Premise / core player loop:** One realistic hospital room at night (bed, bedside table, chair, window onto darkness, rain on the glass, occasional lightning). The player walks and listens. Purpose: establish the achievable audiovisual quality. Priority: audio > graphics > everything else.
- **Perspective / art direction:** First person. Found-footage realism (PBR, physically believable lighting, auto exposure, subtle lens distortion, low-light sensor noise, natural camera inertia), toggleable against a clean view. No exaggerated darkness, distortion or shake. Nothing visible outside the window.
- **Confirmed mechanics and constraints:** WASD + mouse look; F1 clean/found-footage; F2 native Godot/Steam Audio spatialisation; Esc quits; launches directly into the room. Steam Audio via a Godot integration (binaural HRTF, direction/distance, occlusion through walls and glass, reflections/reverb, interior/exterior separation). Soundscape: rain, distant thunder, wind, footsteps, irregular fingernail scratching on the outside of the window from varying positions. Dry mono positional emitters. External commercially usable assets allowed. ElevenLabs allowed up to 15,000 credits.
- **Explicitly out of scope:** Additional rooms, monsters, menus, HUD, story, inventory, objectives, interaction systems, gameplay mechanics, progression, horror director, music, jump scares.
- **Existing modules / boundaries:** `src/app` (entry, toggles), `src/environment` (room wiring, glass shader), `src/weather` (lightning/thunder), `src/audio` (emitters, scratching), `src/player` (walker, footsteps), `src/perception` (found-footage pipeline, independent of the environment), `src/core` (asset resolver).
- **Testing framework and commands:** GUT 9.6.1 (`addons/gut`, excluded from exports). `godot --headless --path . --import` then `godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json`. Runtime Steam Audio check: `godot --path . --script tools/verify_steam_audio.gd`.
- **Target platforms:** Windows x86-64 (requested deliverable). Linux extension binaries kept for development only.
- **Asset override notes:** `custom/audio/<name>.ogg`, `custom/graphics/<name>.png` next to the executable; see `assets/README.md` and the root README.

## Current approved development objective

**Status: Delivered for review** (Operation 000 — The Room).

- **User approval (reference / summary):** User's task message "Operation 000 — The Room" in this conversation explicitly approved building the prototype, using external assets and ElevenLabs (≤15,000 credits), and delivering a ready-to-run Windows build (this approves `export_presets.cfg` and a Windows export for this task).
- **Objective (one by default):** Standalone Godot 4.x first-person audiovisual horror prototype for Windows: one room, maximum quality, minimum scope.
- **In scope:** The room, lighting, wet glass and lightning; Steam Audio integration and the listed soundscape; footsteps; found-footage pipeline; F1/F2/Esc; Windows build; asset/licence and credit report.
- **Out of scope:** See "Explicitly out of scope" above.
- **Acceptance criteria / done when:** Humans with headphones can locate sounds with eyes closed, perceive a believable space and feel uncomfortable (requires a human listening session; not verifiable by automated tests). Technical: Steam Audio integration verified at runtime, basic functionality verified, Windows export produced.
- **Relevant module tests:** `tests/unit/` (asset resolver, spatial emitter, scratches/storm).
- **Relevant integration/manual checks:** `tests/integration/test_main_scene.gd`; `tools/verify_steam_audio.gd`; `tools/audio_probe.gd` (level/inter-aural measurements); manual headphone checklist in `tests/README.md`.

## Proposals awaiting user approval

None.
