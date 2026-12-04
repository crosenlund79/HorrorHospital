# External assets, code and licences

Everything shipped with Operation 000 that was not written from scratch for this project.
All listed licences permit commercial use.

## Engine and libraries

| Component | Version | Licence | Use |
| --- | --- | --- | --- |
| Godot Engine (export templates) | 4.6.3-stable | MIT | Engine/runtime |
| Nexus Resonance (`addons/nexus_resonance/`), Michael Kulzer, <https://github.com/MichaelKulzer/nexus-resonance> | 1.2.0 (prebuilt release) | MIT | Godot GDExtension wrapping Steam Audio |
| Valve Steam Audio / Phonon (`phonon.dll`, `libphonon.so`, `GPUUtilities.dll`, `TrueAudioNext.dll`), bundled by Nexus Resonance | 4.8.1 | Apache-2.0 | HRTF, occlusion, transmission, ray-traced reflections, convolution reverb |
| Intel Embree (inside Phonon) | bundled | Apache-2.0 | Ray tracing for Steam Audio |
| GUT (`addons/gut/`, development only, excluded from exports) | 9.6.1 | MIT | Unit/integration tests |

## 3D models (Poly Haven, CC0 1.0)

Downloaded from <https://polyhaven.com>; textures renamed with the `template_` prefix, geometry unchanged.

| Asset | Used as |
| --- | --- |
| `modern_arm_chair_01` | Visitor chair |
| `wall_clock` | Wall clock (hands driven by the system clock) |
| `wheelchair_01` | Wheelchair by the door |

The room shell, hospital bed (with bedding), bedside cabinet, window, radiator, door, bedhead unit,
ceiling luminaire and privacy curtain are modelled procedurally in Blender by
`tools/blender/build_models.py` (original work).

## Textures (CC0 1.0)

Recoloured, resized and channel-packed (ORM) by `tools/make_materials.py`; shipped as
`assets/graphics/template_*.jpg`.

| Source | Licence | Shipped as |
| --- | --- | --- |
| Poly Haven `beige_wall_001` | CC0 | `template_wall_*` (painted walls) |
| Poly Haven `linoleum_brown` (recoloured) | CC0 | `template_floor_*` (vinyl floor) |
| Poly Haven `rough_linen` | CC0 | `template_linen_*`, `template_blanket_albedo`, `template_curtain_albedo` |
| Poly Haven `leather_white` | CC0 | `template_vinyl_*` (mattress cover) |
| ambientCG `OfficeCeiling001` | CC0 | `template_ceiling_*` |
| ambientCG `Metal009` | CC0 | `template_steel_*` |
| ambientCG `Metal032` | CC0 | `template_aluminium_*` |
| ambientCG `Plastic010` | CC0 | `template_plastic_*` |

## Audio (ElevenLabs Sound Effects, generated for this project)

Generated with the ElevenLabs text-to-sound API (`eleven_text_to_sound_v2`) on the user's
account (Creator tier; ElevenLabs grants commercial use of output generated on paid plans:
confirm against their current terms before release). Shipped as dry
**mono** 44.1 kHz Ogg Vorbis files in `assets/audio/`; trimmed, loop-crossfaded, split into
single events and normalised locally.

| Files | Content |
| --- | --- |
| `template_rain_glass.ogg` | Rain hitting window glass (close), 22 s loop |
| `template_rain_outside.ogg` | Outdoor rain on hard surfaces, 22 s loop |
| `template_wind.ogg` | Gusty wind around a building, 22 s loop |
| `template_thunder_a/b/c.ogg` | Medium, near and distant thunder |
| `template_scratch_1..4.ogg` | Fingernails scratching on glass |
| `template_footstep_01..25.ogg` | Single footsteps on vinyl (split from two takes) |

**Credits consumed:** 1,430 of the authorised 15,000 (account usage 13,205 → 14,635, read from
the subscription endpoint before and after generation).

## Shaders and code

All GDScript and shaders under `src/` (wet glass, found-footage post-processing, etc.) were
written for this project.
