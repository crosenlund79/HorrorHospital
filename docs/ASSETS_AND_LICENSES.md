# External assets, code and licences

Everything shipped with Operation 001 that was not written from scratch for this project.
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

Downloaded from <https://polyhaven.com> (1k texture sets); textures renamed with the
`template_` prefix, geometry unchanged. Poly Haven assets are CC0: no attribution required.

| Asset | Used as |
| --- | --- |
| `old_bed_frame` | Rusted iron ward beds (7) |
| `painted_wooden_nightstand`, `painted_wooden_cabinet` | Bedside lockers, cabinet |
| `wheelchair_01` | Wheelchairs (room A, corridor) |
| `metal_stool_02` | Stools |
| `metal_office_desk`, `worn_metal_rack`, `industrial_storage_cart` | Nurses' station furniture |
| `clipboard`, `vintage_stapler`, `medical_box`, `metal_jug` | Small props |
| `cardboard_box_01`, `metal_trash_can` | Debris props |
| `pull_chain_light_socket` | Dead ceiling light sockets |

Modelled procedurally in Blender (original work):

- `tools/blender/build_ward.py`: the ward shell (corridor, ward, two patient rooms,
  nurses' station, bathroom), steel Crittall windows, doors, radiators, pipes, counter,
  basins, clawfoot bath, WC cubicles, mirror frames, plaster debris, mattresses.
- `tools/blender/build_mannequin.py`: Entity 001, the articulated vintage mannequin
  (rigid segments with joint pivots). Its painted face (`template_mannequin_face.png`)
  is drawn by `tools/make_mannequin_face.py`.

## Textures (CC0 1.0)

Resized, recoloured or channel-packed by `tools/make_ward_textures.py` (ward) and
`tools/make_materials.py`; shipped as `assets/graphics/template_*.jpg`.

| Source | Licence | Shipped as |
| --- | --- | --- |
| Poly Haven `painted_plaster_wall` | CC0 | `template_plaster_*` (wall plaster under the paint) |
| Poly Haven `peeling_painted_wall` | CC0 | `template_peel_*` (paint crack/flake network, mask and normal) |
| Poly Haven `white_plaster_rough_02` | CC0 | `template_moss_*` (moss albedo and mask) |
| Poly Haven `terrazzo_tiles` | CC0 | `template_terrazzo_*` (corridor floor) |
| Poly Haven `grey_tiles` | CC0 | `template_ward_tiles_*` (ward and room floors) |
| Poly Haven `square_tiles_03` | CC0 | `template_mosaic_*` (bathroom floor) |
| Poly Haven `long_white_tiles` | CC0 | `template_wall_tiles_*` (bathroom wall tiles) |
| Poly Haven `concrete_debris` | CC0 | `template_debris_*` (floor dirt) |
| Poly Haven `grey_plaster` | CC0 | `template_ceiling_plaster_*` |
| Poly Haven `rusty_metal_02` | CC0 | `template_rusty_paint_*` (window frames, iron, radiators) |
| Poly Haven `rough_linen` | CC0 | `template_linen_*` (mattress ticking surface) |
| Poly Haven `beige_wall_001` | CC0 | `template_wall_albedo` (asset-resolver fallback example) |
| ambientCG `Metal009` | CC0 | `template_steel_*` (tarnished chrome) |
| Procedural (original) | — | `template_decay_noise`, `template_ticking_albedo`, `template_mannequin_face` |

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

Operation 001 additions (same API and terms):

| Files | Content |
| --- | --- |
| `template_mannequin_step_1..6.ogg` | Hollow fibreglass feet on tile |
| `template_mannequin_creak_1..6.ogg` | Stiff joint creaks (incl. a neck joint grind) |
| `template_mannequin_friction_1..4.ogg` | Rigid limb rubbing against fabric/plaster |
| `template_mannequin_settle_1..3.ogg` | Body settling: hollow knock with a short creak |
| `template_drip.ogg` | Slow water drips into a puddle, 14 s loop |

Cut from the generated takes by `tools/process_mannequin_audio.py`.

**Credits consumed (shared 15,000 cap):** Operation 000: 1,430 (account counter 13,205 → 14,635).
Operation 001: 792 (counter 18,468 → 19,260, read before the batch and afterwards). Project
total 2,222. The counter rose by 3,833 between the two operations without any generation from
this project (other use of the account, or delayed accounting); that amount is not included.

## Shaders and code

All GDScript and shaders under `src/` (wet glass, decay surfaces, mannequin skin, mirrors,
found-footage post-processing, entity behaviour, etc.) were written for this project.
