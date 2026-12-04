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
