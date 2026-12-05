# Deferred observations — not approved tasks

Record only observations found during approved work. An item here is **not** permission to implement or add to the current objective.

| Date | Observation | Context |
| --- | --- | --- |
| 2026-12-04 | No room tone / HVAC hum or distant corridor ambience; the room is silent between rain sounds apart from the soundscape. Could add believability but was not in the requested soundscape. | Operation 000 audio |
| 2026-12-04 | Exterior sound reaches the room only by direct transmission (nearest surface, raycast occlusion). Sound leaking *around* the window (aperture diffraction) would need Steam Audio pathing with baked probes. | Operation 000 Steam Audio |
| 2026-12-04 | A newly started Steam Audio source plays almost unoccluded for ~1.5 s before its occlusion settles (masked here by a start-up fade and by never restarting loops). Worth raising upstream with Nexus Resonance. | Nexus Resonance 1.2.0 |
| 2026-12-04 | GDScript calls through a variable typed `AudioStreamPlayer3D` bypass `ResonancePlayer` overrides (`play`, `stream`); always call it untyped. | Nexus Resonance 1.2.0 |
| 2026-12-04 | SDFGI is realtime; a baked LightmapGI or VoxelGI would be steadier and cheaper on low-end GPUs. | Operation 000 graphics |
| 2026-12-04 | Exported pack still lists GUT/test classes in the global class cache (files themselves are excluded). Harmless, but untidy. | Windows export |
| 2026-12-04 | Windows build not run on real Windows hardware (no Windows/wine available to the build environment); D3D12/Vulkan driver choice and DLL loading untested on target. | Windows export |
| 2026-12-04 | If the Steam Audio extension fails to load (e.g. a DLL is missing), the audio bus layout (which contains the Steam reverb effect) fails to load too, so the fallback native mode also loses its room reverb bus and the master limiter. Seen when running the exported pack without the extension. | Windows export / fallback |
| 2026-12-05 | `tools/gen_ward.py` helper `T()` writes the basis transposed, so props and lights placed with it get the inverse rotation; they were tuned visually that way. New placements use `TR()`. Converting the old ones would need a visual re-check. | Operation 001 ward generator |
| 2026-12-05 | The mannequin's sight test uses ~25 sample points and the static world; a moving door leaf or the player's own body (there is none) are not considered. A partially visible fingertip between two sample points does not count as seen. | Operation 001 entity |
| 2026-12-05 | Mirrors render the whole scene (with SDFGI) a second/third time while in view; on weak GPUs a lower `pixels_per_metre` or disabling SDFGI for mirror cameras may be needed. | Operation 001 mirrors |
| 2026-12-05 | The player has no body, so the player is absent from mirrors. | Operation 001 mirrors |
| 2026-12-05 | The mannequin's footsteps use one tile-floor take for every floor (all floors in the ward are hard tile or terrazzo); a lino take was generated but is too quiet to use. | Operation 001 audio |
| 2026-12-05 | Render checks were made with a software rasteriser (llvmpipe); brightness and SDFGI on a real GPU may differ, so the night lighting levels need a look on the target machine. | Operation 001 graphics |
| 2026-12-05 | The user's audio batch in `assets/audio/_inbox/` includes sounds the manifest does not name (`amb_air_whistle`, `amb_breathing`, `amb_child_laughter`, `amb_distance_bang`, `amb_distance_scrape`, `amb_drone_high/low/mid`, `amb_phantom_steps`, `amb_pipe_knocking`, `amb_sobbing`, `amb_whisper`) and three themes in `_inbox/Theme/` whose names (`mus_ward_<n> - <title>.mp3`) do not match the manifest's `mus_drone_ward`. They are packaged but nothing plays them; where and how often they should play is a design decision. | Operation 002 audio |
| 2026-12-05 | `amb_room_tone` and `mus_drone_ward` (a quiet ambient bed) are in the manifest and the audio API (`AudioDirector.start_bed`) but nothing starts a bed yet: no rule says when it plays. | Operation 002 audio |
| 2026-12-05 | Detached heads follow the mannequin route graph; a closed door on their way stops them, and they settle there instead of reaching the player. | Operation 002 doll encounter |
| 2026-12-05 | Ragdoll parts and detached heads do not block the mannequins' sight test and are not acoustic geometry; with three mannequins the sight test casts about 75 rays per physics tick. | Operation 002 entity |
| 2026-12-05 | Creatures are kept on surfaces by short rays against the collision geometry; where a collision box is coarser than the mesh (furniture) they can float a few millimetres off the visible surface or vanish a little early. | Operation 002 creatures |
| 2026-12-05 | The mannequin reference image mentioned in the Phase B approval never arrived; the three mannequins follow the written description (articulated artist-style mannequin, egg-shaped head, ball joints, fingers). | Operation 002 mannequins |
| 2026-12-05 | The door at the end of the corridor (the former stairwell exit) has its leaf baked into the ward building mesh, so at the end of the prologue it "opens" by sound and the fade, not by a visible swing. A separate leaf would need the ward model rebuilt. | Operation 003 prologue |
| 2026-12-05 | The MPFB clothes packs `shirts02`, `pants02` and `shoes02` failed to download; the body uses the `toigo` sweater, wool trousers and ankle boots from the packs that did. MakeHuman skins are diffuse-only (no roughness or normal maps), the hair is alpha cards, and the game rig uses at most 4 bone weights per vertex. | Operation 003 player body |
| 2026-12-05 | The player's own body does not block the mannequins' sight test or the interaction ray; her hand can pass through thin geometry while reaching (IK only, no collision). | Operation 003 player body |
| 2026-12-05 | Some delivered audio files peak near 0 dBFS and a few loops have audible seams (listed in the Operation 003 report); `mus_encounter_swell` and `mus_aftermath` were not delivered and stay silent. | Operation 003 audio |
| 2026-12-05 | The cabin cinematic ends on black; nothing follows it, Esc quits. | Operation 003 cabin |
