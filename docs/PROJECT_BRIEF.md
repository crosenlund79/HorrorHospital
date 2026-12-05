# Project Brief — Single design and task handoff record

This file **records** decisions and approvals; it never grants them. Only the user can approve scope, in their message in the current conversation. **Undecided = ask, don't choose.**

## Game decisions (user-confirmed only)

- **Game title:** Operation 000 — The Room → Operation 001 — The Ward → Operation 002 — Something Stirs → Operation 003 — Beyond the Ward (audiovisual and supernatural-behaviour sandbox, explicitly *not* a game)
- **Godot version (pin minor):** 4.6 (built and tested with 4.6.3-stable). The user delegated the version choice "based on compatibility and technical suitability"; 4.6 was chosen because the Steam Audio integration used (Nexus Resonance 1.2.0) ships prebuilt binaries for it.
- **Premise / core player loop:** One realistic hospital room at night (bed, bedside table, chair, window onto darkness, rain on the glass, occasional lightning). The player walks and listens. Purpose: establish the achievable audiovisual quality. Priority: audio > graphics > everything else.
- **Perspective / art direction:** First person. Found-footage realism (PBR, physically believable lighting, auto exposure, subtle lens distortion, low-light sensor noise, natural camera inertia), toggleable against a clean view. No exaggerated darkness, distortion or shake. Nothing visible outside the window.
- **Confirmed mechanics and constraints:** WASD + mouse look; E interacts (Operation 002; through the player's hand since Operation 003); F1 clean/found-footage; F3/F4/F5 music volume/off (Operation 003); F2 native Godot/Steam Audio spatialisation; Esc quits; launches directly into the room. Steam Audio via a Godot integration (binaural HRTF, direction/distance, occlusion through walls and glass, reflections/reverb, interior/exterior separation). Soundscape: rain, distant thunder, wind, footsteps, irregular fingernail scratching on the outside of the window from varying positions. Dry mono positional emitters. External commercially usable assets allowed. ElevenLabs allowed up to 15,000 credits.
- **Explicitly out of scope:** Additional rooms, monsters, menus, HUD, story, inventory, objectives, interaction systems, gameplay mechanics, progression, horror director, music, jump scares.
- **Existing modules / boundaries:** `src/interaction` (E ray, zones), `src/props` (doors, bulbs, fuse/power, interactables), `src/events` (triggers, encounters, step context), `src/encounters` (the four encounters), `src/creatures` (spiders, cockroaches), `src/app` (entry, toggles), `src/environment` (ward wiring, glass and decay shaders), `src/weather` (lightning/thunder), `src/audio` (emitters, scratching), `src/player` (walker, footsteps), `src/perception` (found-footage pipeline and vision distortion, independent of the environment), `src/core` (asset resolver, texture overrides), `src/entity` (the three mannequins: rig, visibility, behaviour, route graph, scripted control, ragdoll, rolling heads; reads mirrors only through the `mirrors` group and `get_plane()`), `src/mirror` (planar mirrors, independent of the entity), `src/cabin` (Operation 003: the End of Prologue cabin room, the seated body and the cinematic). `src/player` also holds the MPFB body, `HandReach` and breathing; `src/app` the end of the prologue; `src/encounters` the Carnival Window and the Burn Ward glow.
- **Testing framework and commands:** GUT 9.6.1 (`addons/gut`, excluded from exports). `godot --headless --path . --import` then `godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json`. Runtime Steam Audio check: `godot --path . --script tools/verify_steam_audio.gd`.
- **Target platforms:** Windows x86-64 (requested deliverable). Linux extension binaries kept for development only.
- **Asset override notes:** `custom/audio/<name>.ogg`, `custom/graphics/<name>.png` next to the executable; see `assets/README.md` and the root README.

## Current approved development objective

**Status: Delivered for review** (Operation 003 — Beyond the Ward, branch `claude/exciting-allen-y88rck`; remote backup branch `backup/op002-20261205` at `d6c0aed` created and verified before implementation; the user approved this fourth branch).

- **User approval (reference / summary):** User's task message "Operation 003 — Beyond the Ward" in this conversation: "I explicitly approve the entire bundled scope, overriding the three-objective limit." No audio generation and no ElevenLabs credits; basic functional checks only (the user playtests); playable Windows build, limitations report and delivery-time estimate. Player body: adult woman (user's answer).
- **Scope:** complete the audio integration of the delivered files (naming fixes, variations, loudness, sprint steps, encounter audio, layered ambience and drones, random environmental and supernatural sounds, soft randomised music); a realistic MPFB player body (visible arms, hands, fingers, torso, legs; shadow and mirror reflection; no camera clipping; reusable IK reaching with object-specific grips; clothing rustle, hand contact, breathing; Blender sources kept); the Carnival Window encounter; the Burn Ward glow (independent of the encounter); End of Prologue at the corridor's end door and the cabin cinematic.
- **Out of scope:** anything not listed above; audio generation and ElevenLabs use (explicitly excluded).
- **Done when:** basic functional checks pass, a playable Windows build is delivered, limitations and a delivery-time estimate are reported.

### Previously delivered: Operation 002, Phase B

**Status: Delivered for review** (remote backup branch `backup/op001-20261205`).

- **User approval (reference / summary):** "Phase A approved. I explicitly approve the entire Phase B scope as one bundled operation, overriding the three-objective limit." Conditions: retain the existing mannequin surface material and make all three variants entirely beige (a reference image was mentioned but never arrived); create and verify a remote backup branch first (no pushed tag needed); support OGG, WAV and MP3 runtime audio; missing audio must not block anything; no audio generation or ElevenLabs credits; flexible variation counts (one is enough); preserve the visual quality and atmosphere; prioritise delivery over extensive automated testing (the user playtests).
- **Scope (Phase B):** three mannequin variants (male, female, child) with fingers, detachable heads with physics, authored poses and ragdoll collapse, scripted override; E interactions; doll, crib, cane props; working doors; hanging bulbs with pull cords; master fuse (switches keep their state); doors, lights and power under event control; reusable event system (interaction, room-entry, proximity and sequential-gaze triggers; delayed and simultaneous actions; relocation, posing, collapse, part movement; moving invisible sound sources; camera control and vision distortion; door and lighting control; one-time and repeatable encounters); the Doll, Walking Cane, Burn Ward and Sink encounters (once per session); spiders and cockroaches; audio infrastructure; Windows build; limitations report.
- **Out of scope:** combat, deaths, objectives, inventory, progression, story; the crib's encounter (undefined).
- **Done when:** basic functional checks pass, a playable Windows build is delivered and limitations are reported. Playtesting is done by the user.
- **Audio location (decided during delivery):** the user delivered audio into `assets/audio/_inbox/`; the resolver reads it below `custom/` and above the `template_` defaults. Files there are not renamed or moved.

### Previously delivered: Operation 002, Phase A

Audio production manifest `docs/AUDIO_MANIFEST.md`, approved by the user.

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
