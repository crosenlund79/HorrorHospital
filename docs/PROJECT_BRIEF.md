# Project Brief — Single design and task handoff record

This file **records** decisions and approvals; it never grants them. Only the user can approve scope, in their message in the current conversation. **Undecided = ask, don't choose.**

## Game decisions (user-confirmed only)

- **Game title:** Operation 000 — The Room → Operation 001 — The Ward (audiovisual and supernatural-behaviour sandbox, explicitly *not* a game)
- **Godot version (pin minor):** 4.6 (built and tested with 4.6.3-stable). The user delegated the version choice "based on compatibility and technical suitability"; 4.6 was chosen because the Steam Audio integration used (Nexus Resonance 1.2.0) ships prebuilt binaries for it.
- **Premise / core player loop:** One realistic hospital room at night (bed, bedside table, chair, window onto darkness, rain on the glass, occasional lightning). The player walks and listens. Purpose: establish the achievable audiovisual quality. Priority: audio > graphics > everything else.
- **Perspective / art direction:** First person. Found-footage realism (PBR, physically believable lighting, auto exposure, subtle lens distortion, low-light sensor noise, natural camera inertia), toggleable against a clean view. No exaggerated darkness, distortion or shake. Nothing visible outside the window.
- **Confirmed mechanics and constraints:** WASD + mouse look; F1 clean/found-footage; F2 native Godot/Steam Audio spatialisation; Esc quits; launches directly into the room. Steam Audio via a Godot integration (binaural HRTF, direction/distance, occlusion through walls and glass, reflections/reverb, interior/exterior separation). Soundscape: rain, distant thunder, wind, footsteps, irregular fingernail scratching on the outside of the window from varying positions. Dry mono positional emitters. External commercially usable assets allowed. ElevenLabs allowed up to 15,000 credits.
- **Explicitly out of scope:** Additional rooms, monsters, menus, HUD, story, inventory, objectives, interaction systems, gameplay mechanics, progression, horror director, music, jump scares.
- **Existing modules / boundaries:** `src/app` (entry, toggles), `src/environment` (ward wiring, glass and decay shaders), `src/weather` (lightning/thunder), `src/audio` (emitters, scratching), `src/player` (walker, footsteps), `src/perception` (found-footage pipeline, independent of the environment), `src/core` (asset resolver, texture overrides), `src/entity` (Operation 001 mannequin: rig, visibility, behaviour, route graph; reads mirrors only through the `mirrors` group and `get_plane()`), `src/mirror` (planar mirrors, independent of the entity).
- **Testing framework and commands:** GUT 9.6.1 (`addons/gut`, excluded from exports). `godot --headless --path . --import` then `godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json`. Runtime Steam Audio check: `godot --path . --script tools/verify_steam_audio.gd`.
- **Target platforms:** Windows x86-64 (requested deliverable). Linux extension binaries kept for development only.
- **Asset override notes:** `custom/audio/<name>.ogg`, `custom/graphics/<name>.png` next to the executable; see `assets/README.md` and the root README.

## Current approved development objective

**Status: Phase A delivered for review** (Operation 002 — Something Stirs, branch `claude/exciting-allen-y88rck`).

- **User approval (reference / summary):** User's task message "Operation 002 — Something Stirs" in this conversation approves **Phase A only**: review the project and audio library and produce a consolidated audio production manifest. No audio generation, no ElevenLabs credits; the user produces the audio.
- **Deliverable:** `docs/AUDIO_MANIFEST.md`.
- **Phase B** (mannequin redesign, E interactions, doors, bulbs and master fuse, reusable event system, the Doll / Walking Cane / Burn Ward / Sink encounters, spiders and cockroaches, audio infrastructure, Windows build) is specified in the same message but **not approved to start**; it waits for the user's approval of the manifest.

### Previously delivered: Operation 001 — The Ward

**Status: Delivered for review** (branch `claude/exciting-allen-y88rck`). Operation 000 was delivered; its backup point is commit `eb12a74` (local tag `backup-20261204`; the remote refuses tag pushes, the commit is on the pushed branch).

- **User approval (reference / summary):** User's task message "Operation 001 — The Ward" in this conversation. ElevenLabs re-approved in conversation under the original 15,000-credit cap (shared with Operation 000).
- **Objective:** Expand Operation 000 into a small abandoned 1950s–60s hospital ward with one supernatural entity (the mannequin) and real-time mirrors, preserving the found-footage pipeline, first-person controls, Steam Audio, rain, thunder, window scratching and the F1/F2 comparison controls.
- **In scope:** Main corridor, two patient rooms, shared ward, bathroom, nurses' station; photorealistic natural decay (rusted iron beds, stained mattresses, peeling paint, cracked tiles, damp, exposed plaster, debris, restrained moss); external commercially usable assets. Mannequin: life-sized vintage, articulated, lifeless; motionless when directly observed; relocates only when not directly visible, never visibly teleports; occasional final-fraction settle when entering view; stiff unnatural articulation; initially unpredictable relocation. Perspective-correct real-time mirrors (bathroom + at least one patient room); mirrors do not freeze it and show its real movements; visibility accounts for walls, doorways, occlusion and peripheral vision. Mannequin sounds (joint creaks, hard footsteps, friction) from its actual position via Steam Audio. Windows build; limitations and licences report.
- **Out of scope:** Attacks, deaths, chases, objectives, menus, HUD, inventory, handheld cameras, story, progression; exaggerated horror decoration, excessive vegetation, gore.
- **Acceptance criteria / done when:** Basic functionality verified; ready-to-run Windows build delivered; limitations, compromises and licences reported. Playtesting is done by the user.
- **Relevant checks:** GUT unit/integration tests for visibility, mirror camera maths and entity rules; runtime Steam Audio verification; render captures.

### Previously delivered: Operation 000 — The Room

Delivered for review (see git history up to `eb12a74`).

## Proposals awaiting user approval

None.
