# Operation 002 — Something Stirs: audio production manifest (Phase A)

**Status:** for review. Nothing here is implemented. No audio has been generated and no ElevenLabs credits were spent.
The user produces the audio. Phase B starts only once the user approves it.

## 1. Delivery rules (all files)

| Rule | Value |
| --- | --- |
| **Destination folder** | `custom/audio/`, flat with no subfolders. Use the project's `custom/audio/`, or the `custom/audio/` folder next to the exported `.exe` (picked up after a restart, no rebuild). The game doesn't store your files; a build zip may carry a *copy* of them. |
| **File name** | `<name>.ogg` for a single sound. Variations are `<name>_1.ogg`, `<name>_2.ogg`, … with no gaps. Phase B will use however many variations exist, so the counts below are recommendations, not limits. |
| **Format** | Ogg Vorbis (quality 6 or better), 44.1 or 48 kHz. Phase B will also accept `.wav` and `.mp3` (Godot 4.6 can load both at runtime); until then use `.ogg`. |
| **Mono (spatial)** | Steam Audio positions these sounds. They must be **dry**: no reverb, echo, stereo widening or music. Steam Audio adds direction, distance, occlusion and room acoustics. ElevenLabs output is stereo, so downmix it to mono. |
| **Stereo (non-spatial)** | Only music, drones and full-screen "inside your head" layers. |
| **Level** | Peak about −1 dBFS. The game sets relative volume, pitch and fades per sound, so don't pre-mix levels. |
| **Edits** | Trim leading silence. Fade-in ≤ 10 ms. Keep natural tails. One event per file, with no pre-sequenced events. |
| **Loops** | Effects loops must be seamless (ElevenLabs *Loop* option, or crossfade the seam). Music beds don't need to be seamless: Phase B will crossfade them at the loop point. |
| **Missing files** | A missing sound is skipped silently with one log line. Every encounter and interaction still runs. |
| **Takes vs. variations** | Short variations can be cut from one longer take, for example one 5 s "several drops" take cut into 5 impacts. This is how the current mannequin sounds were made. |

**Tools:** prompts are written for **ElevenLabs Sound Effects** unless marked **Suno**. Suno is used only for the two long music beds. Short music cues use ElevenLabs, because Suno can't make reliable 10 s cues.

**Columns:** *Ch* is M (mono, spatial) or S (stereo, non-spatial). *Type* is Loop or One-shot. *Var* is the recommended number of variations. *Pri* is **E**ssential or *O*ptional. *Reuse* says whether an existing asset covers the sound or which other events reuse this one.

## 2. Existing library — reused unchanged (no production needed)

| File (already in `assets/audio/`, override as `custom/audio/<name>.ogg`) | Sound | Ch | Type | Var | Reused for |
| --- | --- | --- | --- | --- | --- |
| `rain_outside`, `rain_glass`, `wind` | Rain on the building and the panes, wind | M | Loop | 1 each | Ward ambience (unchanged) |
| `thunder_a/b/c` | Distant thunder | M | One-shot | 3 | Storm (unchanged) |
| `scratch_1..4` | Fingernails on the outside of the glass | M | One-shot | 4 | Window scratching (unchanged) |
| `drip` | Water drips | M | Loop | 1 | Bathroom and ward drips; also the Burn Ward's "return to ordinary ambience" |
| `footstep_01..25` | Player footsteps on tile | M | One-shot | 25 | Player (unchanged) |
| `mannequin_step_1..6` | Hard mannequin footfall | M | One-shot | 6 | All three variants. Played at about +3 semitones and −6 dB for the child. |
| `mannequin_creak_1..6` | Joint creaks | M | One-shot | 6 | Limb, finger and neck articulation; posing by scripted events; neck creak before a head detaches |
| `mannequin_friction_1..4` | Material friction | M | One-shot | 4 | Body contact during posing and collapse |
| `mannequin_settle_1..3` | Final settle | M | One-shot | 3 | "Caught moving" settles, unchanged |

## 3. Environmental ambience

| File | Description | Prompt | Duration | Ch | Type | Var | Pri | Reuse |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `amb_room_tone` | Almost-silent air of an empty building. Fills the "digital silence" between rain sounds. | Near-silent room tone of a large empty abandoned building at night: faint still air, very distant muffled rain on a roof, no hum, no voices, no music, extremely quiet and steady, seamless loop. | 30 s | S | Loop | 1 | *O* | New (noted in BACKLOG 2026-12-04) |
| `amb_building_creak` | Rare settling sounds from unseen places in the ward, such as timber or a cooling pipe. Played at random hidden positions. | A single settling creak of an old building at night: one dry timber creak or a metal pipe ticking once as it cools, close-mic, dry, no reverb, isolated, no music. | 1–3 s | M | One-shot | 4 | *O* | Also usable as misdirection in scripted events |

## 4. Music and non-spatial drones

| File | Description | Prompt | Duration | Ch | Type | Var | Pri | Reuse |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `mus_drone_ward` | Very quiet bed under ordinary exploration. It must leave room for silence. | **Suno**, instrumental. Style: `dark ambient, drone, instrumental, no drums, no percussion, no melody, no vocals, slow evolving low strings, faint tape hiss, distant bowed metal resonance, sub-bass swells, 1960s tape, sparse, uneasy, very low dynamics`. Title: *Ward Drone*. | 2–3 min | S | Loop (engine crossfade) | 1 | **E** | Ducked or stopped by encounters |
| `mus_encounter_swell` | One shared onset cue for all four encounters, layered under their sounds. | Cinematic dissonant swell: low string cluster and bowed metal slowly rising over eight seconds to a tense peak, then a long dark decaying tail, no melody, no drums, no impact hit, no voices. | 10–15 s | S | One-shot | 1 | **E** | Doll, Cane, Burn Ward, Sink |
| `mus_aftermath` | Low, unresolved layer that fades in after an encounter and out again. | **Suno**, instrumental. Style: `dark ambient, drone, instrumental, no drums, no vocals, sparse, single low unresolved cello drone, faint high glass harmonics, very slow, uneasy, decaying`. Title: *Aftermath*. | 1–2 min | S | One-shot (faded) | 1 | *O* | After any encounter |

## 5. Interactions, doors and electricity

| File | Description | Prompt | Duration | Ch | Type | Var | Pri | Reuse |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `door_open` | Opening an old wooden ward door | Old heavy wooden hospital door opening: brass handle turned, latch clicks, rusty hinges creak briefly as it swings, close-mic, dry, no reverb, isolated. | 1.5–2.5 s | M | One-shot | 3 | **E** | Player and scripted opens |
| `door_close` | Closing it | Old heavy wooden door swinging shut: soft air whoosh, solid wooden thud, metal latch clicking into place, close-mic, dry, no reverb, isolated. | 1–1.5 s | M | One-shot | 3 | **E** | Player and scripted closes |
| `door_locked` | Trying a locked door, such as the exit or stairwell | Old locked wooden door: brass handle yanked and rattled hard against the lock, the door shudders in its frame but does not open, close-mic, dry, no reverb. | 1–1.5 s | M | One-shot | 2 | **E** | Also the Cane encounter's "pulling at the door" |
| `door_creak_slow` | A door swinging slowly by itself (scripted) | Old wooden door slowly swinging open by itself: one long drawn-out rusty hinge creak with uneven pitch, no footsteps, close-mic, dry, no reverb. | 3–5 s | M | One-shot | 2 | *O* | Scripted door control |
| `door_slam` | A door slammed by a scripted event | Heavy old wooden door slammed shut violently: loud wooden bang, frame rattle, latch, close-mic, dry, no reverb. | 1–1.5 s | M | One-shot | 2 | *O* | Scripted door control |
| `door_pound` | Desperate fists on the exit door | Fists pounding frantically on a heavy wooden door: several desperate uneven blows, no voices, close-mic, dry, no reverb. | 2–3 s | M | One-shot | 3 | *O* | Cane encounter, as the footsteps reach the exit |
| `pullcord_click` | Ceiling-bulb pull-cord switch | Pulling an old ceiling light pull-cord: beaded chain slides, a small bakelite switch snaps with a sharp click, close-mic, dry. | 0.4–0.7 s | M | One-shot | 3 | **E** | Every bulb, both on and off |
| `bulb_hum` | Faint filament buzz while a bulb is lit | Faint buzzing hum of an old incandescent light bulb filament, steady and very quiet, close-mic, dry, seamless loop. | 8–10 s | M | Loop | 1 | *O* | Every lit bulb |
| `light_flicker` | Scripted flicker or brown-out | Old incandescent bulb flickering: irregular crackling electrical buzz and tiny filament ticks, close-mic, dry. | 1–2 s | M | One-shot | 3 | *O* | Scripted lighting control |
| `fuse_off` | Master fuse thrown off | A large 1950s knife-switch fuse lever pulled down: heavy metal clunk, sharp contact snap with a brief electrical crackle, then silence, close-mic, dry. | 1–1.5 s | M | One-shot | 1 | **E** | Player and scripted power cuts |
| `fuse_on` | Master fuse thrown on | A large 1950s knife-switch fuse lever pushed up into its contacts: heavy metal clunk, electrical snap and a short rising hum, close-mic, dry. | 1.5–2 s | M | One-shot | 1 | **E** | Player and scripted power restores |
| `power_hum` | Mains hum at the fuse board while power is on | Low steady 50 Hz electrical mains hum from an old fuse board with a slight buzz, close-mic, dry, seamless loop. | 10 s | M | Loop | 1 | *O* | Fuse board |
| `doll_interact` | Picking up the old doll | Picking up an old doll with a porcelain head and a cloth body: soft fabric rustle, faint clink of porcelain, a loose sleeping-eye mechanism clicks, close-mic, dry. | 1–1.5 s | M | One-shot | 1 | **E** | Doll; also later interactions with it |
| `doll_crier` | The doll's worn "mama" crier, warped | A vintage doll's voice-box crier tilted slowly: a worn bellows groan, low, warped and broken, close-mic, dry. | 1–2 s | M | One-shot | 1 | *O* | Doll encounter onset |
| `cane_interact` | Picking up the walking cane | An old wooden walking cane picked up from a tiled floor: dry wooden knock, the rubber tip taps once on tile, close-mic, dry. | 0.8–1.2 s | M | One-shot | 1 | **E** | Cane; also later interactions with it |
| `crib_interact` | Touching the old crib (its encounter is still undefined) | Touching an old iron hospital crib: the loose metal side rail rattles and squeaks on its hinges, close-mic, dry. | 1–1.5 s | M | One-shot | 2 | **E** | Crib; available to a future encounter |

## 6. Mannequins: new sounds

| File | Description | Prompt | Duration | Ch | Type | Var | Pri | Reuse |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `mq_head_detach` | A head breaking off its neck socket | A mannequin head breaking off its neck: brittle crack of old painted fibreglass, hollow pop of the neck socket, short scrape, close-mic, dry, no voice. | 0.6–1 s | M | One-shot | 3 | **E** | Doll encounter; any scripted detachment |
| `mq_head_impact` | Hollow head hitting the floor, a wall, a door or furniture. Volume follows impact speed. | A hollow fibreglass mannequin head dropped onto a hard tiled floor: a single hollow knock with a short bounce, close-mic, dry, no reverb. (Generate one 5 s take of several drops and cut it.) | 0.3–0.8 s | M | One-shot | 5 | **E** | Falls, bounces and collisions |
| `mq_head_roll` | Rolling loop. Pitch and volume follow rolling speed. The uneven knocks sell the wobble. | A hollow fibreglass mannequin head rolling unevenly across a gritty tiled floor: irregular rumbling rotation, wobbling knocks as the oval shape rolls, grit crunching, close-mic, dry, seamless loop. | 6–8 s | M | Loop | 1 | **E** | Every rolling head, at random offsets |
| `mq_head_settle` | A head rocking to rest | A hollow mannequin head rocking to a stop on a tiled floor: a few slowing wobbles and a last soft knock, close-mic, dry. | 1–1.5 s | M | One-shot | 2 | *O* | End of roll. Without it, `mq_head_roll` fades out. |
| `mq_collapse_clatter` | An ordinary physics collapse: limbs and joints | A life-size hollow mannequin collapsing onto a tiled floor: limbs and torso clattering, loose joints rattling, a hand knocking last, close-mic, dry, no voice. | 1.5–2.5 s | M | One-shot | 3 | **E** | Any collapse; tail of the Cane collapse |
| `mq_collapse_heavy` | Impact far too heavy for the body's weight | An unnaturally massive body impact: something light hits a concrete floor with the weight of a ton, a deep booming thud with sub-bass and a crack like splitting stone, short, close-mic, dry, no reverb tail. | 1.5–2.5 s | M | One-shot | 3 | **E** | Cane collapse, one per figure (3 variations avoid phasing) |
| `enc_cane_impact_sub` | Felt-more-than-heard pressure layered on the heavy impact | A deep sub-bass impact boom felt more than heard, short and enormous, no high frequencies, no reverb tail. | 2–3 s | S | One-shot | 1 | *O* | Cane collapse |

## 7. Environmental creatures

| File | Description | Prompt | Duration | Ch | Type | Var | Pri | Reuse |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `spider_skitter` | A single spider on plaster or wood. Very faint. | A single large house spider skittering quickly over dry plaster: very faint rapid ticking of tiny legs, close-mic, dry, quiet. | 0.5–1.5 s | M | One-shot | 4 | **E** | Roaming spiders; individual spiders in the Sink encounter |
| `roach_skitter` | A cockroach scurrying on tile | A cockroach scurrying fast across a tiled floor: rapid light ticking and scratching legs, brief, close-mic, dry. | 0.5–1.5 s | M | One-shot | 4 | **E** | Roaming cockroaches |
| `roach_flutter` | A rare short wing flutter | A cockroach briefly fluttering its wings: a short dry papery buzz, close-mic, dry. | 0.3–0.6 s | M | One-shot | 2 | *O* | Roaming cockroaches |

## 8. Scripted encounters

### The Walking Cane
Each voice and each runner is its own moving emitter: two adults and a child.

| File | Description | Prompt | Duration | Ch | Type | Var | Pri | Reuse |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `enc_scream_man` | Adult man screaming in terror while fleeing | An adult man screaming in sheer terror while running away: raw, breathless, no words, close-mic, dry, no reverb. | 2–4 s | M | One-shot | 2 | **E** | — |
| `enc_scream_woman` | Adult woman screaming in terror while fleeing | An adult woman screaming in sheer terror while running away: raw, breathless, no words, close-mic, dry, no reverb. | 2–4 s | M | One-shot | 2 | **E** | — |
| `enc_scream_child` | Child of about seven screaming in terror | A young child screaming in terror while running: high, desperate, no words, close-mic, dry, no reverb. If Sound Effects can't produce this convincingly, use ElevenLabs v3 text-to-speech with a `[screaming]` audio tag. | 2–3 s | M | One-shot | 2 | **E** | — |
| `enc_run_adult` | One heavy frantic adult footfall on tile | An adult running frantically in hard leather shoes on a tiled hospital corridor: fast, heavy, uneven footfalls, close-mic, dry, no reverb. (Generate one 5–6 s take and cut it into single steps.) | 0.25–0.4 s | M | One-shot | 6 | **E** | Both adults (pitch and gain differ) |
| `enc_run_child` | One light child footfall on tile | A small child running fast in light shoes on a tiled floor: quick light footfalls, close-mic, dry, no reverb. (One take, cut into single steps.) | 0.2–0.3 s | M | One-shot | 6 | **E** | — |
| *(reuse)* `door_pound`, `door_locked` | Pounding and handle-yanking at the exit as the footsteps arrive | see §5 | | | | | *O* / **E** | §5 |
| *(reuse)* `mq_collapse_heavy`, `mq_collapse_clatter`, `enc_cane_impact_sub` | The violent collapse at about 2 m, then silence | see §6 | | | | | **E** | §6 |

### The Burn Ward
The roar plays from 3–4 emitters spread around the room, so the room itself fills.

| File | Description | Prompt | Duration | Ch | Type | Var | Pri | Reuse |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `enc_fire_ignite` | Flames engulfing the room on entry | A massive fire bursting into life: a violent roaring whoosh of flames engulfing a room, no explosion debris, no voices, close-mic, dry. | 2–3 s | M | One-shot | 1 | **E** | — |
| `enc_fire_roar` | Thunderous room-filling roar | A thunderous roaring fire filling a room: deep turbulent flame roar, intense and constant, not a crackling campfire, no voices, close-mic, dry, seamless loop. | 15–20 s | M | Loop | 1 | **E** | Played from several emitters at different offsets |
| `enc_fire_crackle` | Crackle and pop detail layer | Intense crackling and popping of burning wood and fabric, sharp snaps, close-mic, dry, seamless loop. | 10–15 s | M | Loop | 1 | *O* | Burn Ward |
| `enc_scream_muffled` | A desperate scream from under the blanket | A muffled, desperate human scream from beneath a heavy wool blanket: smothered and strained, breaking into choked cries, no words, close-mic, dry, no reverb. | 4–6 s | M | One-shot | 2 | **E** | — |

### The Sink

| File | Description | Prompt | Duration | Ch | Type | Var | Pri | Reuse |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `enc_woozy` | Ear pressure and ringing during the wooziness. The muffling itself is a low-pass effect, not a recording. | Disorienting pressure in the ears: a thin high tinnitus ring fading in over a low, muffled, throbbing pulse, then slowly receding, no music. | 10–15 s | S | One-shot | 1 | *O* | Reusable for any vision-distortion event |
| `enc_drain_scratch` | Something scratching inside the drainpipe | Something scratching inside a metal sink drainpipe: dry clicking and scraping of many tiny legs on metal, hollow and confined, close-mic, dry. | 4–6 s | M | One-shot | 2 | **E** | — |
| `enc_spiders_porcelain` | Dense swarm over porcelain | Dozens of spiders swarming and skittering across a glazed porcelain sink basin: dense rapid ticking of many tiny legs on smooth ceramic, close-mic, dry, seamless loop. | 6–8 s | M | Loop | 1 | **E** | Faded with the swarm's size |
| `enc_drain_gurgle` | One hollow gurgle before they emerge | An old sink drain gurgling once: a hollow wet glug from deep in the pipe, close-mic, dry. | 1–2 s | M | One-shot | 1 | *O* | — |
| *(reuse)* `spider_skitter` | Individual spiders over the basin edge and underneath | see §7 | | | | | **E** | §7 |

## 9. Encounter layering (reuse and separate layers instead of prerecorded sequences)

| Encounter | Layers, in order (all separately timed and positioned by the event system) |
| --- | --- |
| **The Doll** | `doll_interact` (+ `doll_crier`) → `mus_encounter_swell` → for each mannequin, `mannequin_creak` at the neck → `mq_head_detach` → `mq_head_impact` (fall and every bounce or collision) → `mq_head_roll` loop that follows each head → `mq_head_settle` near the player → `mus_aftermath` |
| **The Walking Cane** | `cane_interact` → `mus_encounter_swell` → three moving voice emitters (`enc_scream_*`) and three moving runner emitters (`enc_run_adult` ×2, `enc_run_child`) travelling to the exit → (`door_pound` + `door_locked` at the exit) → silence → at ≈2 m, `mq_collapse_heavy` ×3 + `enc_cane_impact_sub` + `mq_collapse_clatter` ×3 → silence |
| **The Burn Ward** | room entry → `mus_encounter_swell` + `enc_fire_ignite` → `enc_fire_roar` on 3–4 emitters (+ `enc_fire_crackle`) and `enc_scream_muffled` from under the blanket → fade back to the ordinary ambience (`drip`, rain) |
| **The Sink** | mirror gaze, then sink gaze → `enc_woozy` + low-pass → `enc_drain_gurgle` → `enc_drain_scratch` from the drain → `enc_spiders_porcelain` + individual `spider_skitter` over the edges → fade out → normal mix |
| **Ward life** | `spider_skitter`, `roach_skitter` (+ `roach_flutter`) from the creatures themselves; `amb_building_creak`; `pullcord_click`, `bulb_hum`, `fuse_*`, `power_hum`, `door_*` from the actual objects |

## 10. Totals

| Priority | Sound names | Files (with variations) |
| --- | --- | --- |
| **Essential** | 28 | 67 |
| *Optional* | 16 | 27 |
| Reused from the existing library | 9 groups | 55 existing files, no production |

Variations cut from one take reduce the number of generations a lot. For example, 12 running footsteps come from 2 takes, and 5 head impacts come from 1 take.
