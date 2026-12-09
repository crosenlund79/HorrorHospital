# Unwritten Memories

> **R001 — The Hall of Memories (redesign, branch `claude/youthful-cray-umlxcu`).** New Game now
> leads from the opening into the Hall of Memories: a hub-and-instance game of numbered memory
> doors across three elevations. See [The Hall of Memories (R001)](#the-hall-of-memories-r001),
> `docs/MEMORY_MODULES.md` (the memory interface) and `docs/ROADMAP.md`. The hospital prologue
> below is kept as reusable content (`src/app/main.tscn`) and is no longer reached from the menu.

*(Operation 005 — The Descent, with the Carnival Window refinement, the Operation 006 playtest refinements (the antique camera, the staff quarters' projector, controller support) and Operation 007 — Visual Fidelity.)* A first-person horror prologue. Claire, a writer, comes to in a small
1950s–60s hospital ward, abandoned for decades, at night in the rain. Three jointed shop
mannequins (a man, a woman and a child) move only when nobody is looking at them, and seven
one-time encounters wait in the ward. Opening the door at the east end of the corridor ends
the prologue; a short cinematic in her woodland cabin follows, then the main menu.
Operation 000 (one room, commit `eb12a74`), Operation 001 (branch `backup/op001-20261205`),
Operation 002 (`backup/op002-20261205`), Operation 003 (`backup/op003-20261205`) and
Operation 004 (`backup/op004-20261205`) are preserved.

- **Main menu:** a live view across a lake at night to the writer's lit cabin, rain on the
  water, drifting mist, reeds and trees in the wind, and the hospital rising dark above the
  forest behind. New Game, Continue (disabled until saving exists), Settings, Credits, Exit.
- **Opening (Operation 013 — The Awakening):** New Game fades the menu and flies the camera
  across the lake into the cabin's lit window; its glow gives way to Claire's own bathroom,
  seen through her eyes. She sits, stands, looks at herself in the mirror ("I look like I
  haven't slept in a week"), looks down, shakes her head and closes her eyes; when they open,
  a thread of frost sits in the window panes and the mirror's corners, the lamps are a shade
  colder and the room a little quieter. She opens the door and walks out into the hospital
  corridor; the door swings to behind her. She looks round: "Wait... this isn't my cabin."
  Then control is hers. Her bathroom is built over the hospital bathroom's footprint
  (`src/cabin/cabin_bathroom.gd`) and handed back behind the closed door
  (`src/app/opening_sequence.gd`); the new line is a subtitle until
  `vo_claire_opening_not_cabin` is recorded (ElevenLabs key at its quota).
- **First person (Operation 014):** Claire's body is never drawn for her own eyes; mirrors
  and shadows still show it. Where hands are seen (holding the camera, at the typewriter)
  they are fixed, posed hand models (`assets/models/fixed_hands.glb`). The lift is called
  from its landing doors as well as its button ("Call the lift"), whose amber lamp marks it.
- **Claire's voice:** understated lines in her recorded voice (ElevenLabs), each said at
  most once and subtitled: waking, the spider, reactions after encounters, occasional
  observations while exploring, the elevator and the basement. She never speaks during an
  encounter or over an important sound. Breathing (heavier after a scare), gasps and waking
  are recorded too (`src/monologue/`, `assets/dialogue/claire_monologue.json`).
- **The elevator:** behind the linen-room door at the corridor's east end, a 1950s bed lift
  with worn metal, hand-folded doors, an analogue floor dial and faded buttons. The ward is
  floor 3; only -1 works there (from the basement only 3). It travels slowly, with motor,
  rattle and cable sounds from the car itself. On the way down it may stop dead halfway
  (80% on the first descent, 15% later): the light dies, and something forces the doors.
- **The basement (-1):** much darker: damp concrete, pipes, a boiler room under a
  light-well, storage, laundry and an electrical room, the mortuary locked at the end.
  Atmosphere and exploration only.
- **The lighter (F):** Claire always carries a flip-top lighter. Her hand raises it, the lid
  opens and she strikes it (not always the first time); the flame flickers with her
  movement and drafts and throws warm, limited light with shadows. F again closes it.
  The ward is dark but readable (Operation 007): moonlight through the windows, the sky's
  glow and a few motivated lamps let you see the rooms; the bulbs and the lighter still
  matter, and the basement is close to pitch black. After about 30 seconds of continuous
  darkness Claire remarks on it once; lighting anything first (or standing in the nurses'
  desk lamp's light) cancels the remark.
- **The antique camera (Q, right mouse button):** an early-1900s folding hand camera lies
  on the shared ward's nightstand. Picked up, it stays with Claire: Q takes it out or puts
  it away; holding the right mouse button raises it to the eye, and the view narrows to its
  small direct-vision finder (no digital overlay). Through it, and only through it, a
  mannequin may make a tiny movement. The first time one does, lowering the camera finds
  that mannequin already nose to nose with Claire; it holds, then crumbles to dust, and
  later stands somewhere else in the hospital. Once per session. The camera takes no
  pictures.
- **The staff quarters:** a small room through the nurses' station, with a cot and an 8mm
  projector facing the wall. A mannequin lies crumpled just round the corner inside the
  nurses' station door; it never moves. From the moment Claire enters the nurses' station
  her real movements are recorded (no video). Reaching the projector starts it: the wall
  shows an aged 8mm film of her own walk (from the last moment she looked at that
  mannequin, or from the door if she never did), and on the film another mannequin rises
  and creeps after her, never moving while the filmed Claire is looking at it. The film
  loops with the projector's rattle until she leaves the staff quarters. Once per session.
- **The nurses' station** now also holds a dead valve radio and an old television (props).
- **Visual fidelity (Operation 007):** each room has its own light: cool moonbeams through
  the north windows print the glazing bars on the floor (and hang in the air in the shared
  ward and room A), soft sky light through the others, a warm sodium glow and grey sky down
  the corridor from its end window and moonlight carrying out of the rooms' open doors, and the
  nurses' desk lamp (on whenever the ward has power) spilling warm light through the station's
  hatch. Enamel shades over the corridor, ward and staff bulbs keep the ceilings dark. Decay is
  local (`tools/gen_decay_map.py`):
  room A is almost untouched, the shared ward has lost part of its ceiling over a bed, the
  bathroom is wet and mouldy, the burn ward is blackened by soot that also escaped into the
  corridor; each room has its own paint scheme. Decals add water stains, ceiling leaks,
  mould, rust runs, soot, footprints, drag marks, dust and exposed brickwork. Belongings and
  records tell the rest: a suitcase, shoes, spectacles and a photograph in room A, a fallen
  chair and an extinguisher in the burn ward, scattered case notes, a torn bed curtain, an
  open filing drawer, a clock stopped at 3:17 and a calendar crossed off to 18 October 1961.
  Architecture: corridor beams and pilasters, ceiling coves, a dado rail, moulded door and
  window surrounds, cast-iron grilles, conduit, risers and period enamel signage.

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
- **The Other Presence (Operation 008):** something unseen walks the ward, as lost as
  Claire, trying to find her by sound. It cannot see her: it hears her footsteps, doors,
  switches, the fuse, things she handles, the lighter and the lift (fainter through walls
  and closed doors), goes to where it thinks the sound came from, stops to listen and
  searches the rooms nearby. It is afraid of her: hearing her again and again without
  finding anyone frightens it more, a sound right beside it (or brushing past her) makes it
  run, and long silences can frighten it further. Its fear chooses how it speaks (calm,
  uneasy, frightened, panicked; five lines), rarely and with long silences, through a
  failing analogue-signal voice (band-limited, faint uneven static before and after the
  words, signal sags; profiles Human, Unsettling, Corrupted). Its footsteps are much
  quieter than Claire's and unprocessed; voice and steps come from where it is, through
  Steam Audio. It cannot harm her, stays on the ward's floor and waits while she is below.
  **F10** opens the developer tools to tune it live.
- **Mirrors:** real-time, perspective-correct mirrors in the bathroom and room A. A mirror
  does not freeze the mannequin: what you see in it is the mannequin itself, moving.

- **Engine:** Godot **4.6.3-stable**, Forward+ renderer.
- **Spatial audio:** [Nexus Resonance](https://github.com/MichaelKulzer/nexus-resonance) **1.2.0**
  (GDExtension, MIT), bundling Valve **Steam Audio 4.8.1** (Apache-2.0). Binaural HRTF, raycast
  occlusion, frequency-dependent transmission, realtime 2nd-order ambisonic convolution
  reverb from ray-traced reflections (Embree).
- **Target:** Windows x86-64 (64-bit). A Linux build of the extension is included for development.

## The Hall of Memories (R001)

- **Opening:** the lake flight, Claire's bathroom and the frost are kept; in the mirror she
  says "Claire... you've been stressed for far too long. You look like a zombie." She walks
  out into the Hall of Memories, a hospital corridor that is a manifestation of her memories.
- **The map** beside the bathroom door is headed CLAIRE and shows the corridor, every memory
  door and its number. Examining it the first time: "Claire? Who's Claire?" (both lines are
  subtitles until recorded: the ElevenLabs key is at its quota).
- **Doors:** every door starts locked; above it, an enamel sign with its memory ID (`#4711`)
  and a blank one. **E knocks.** If the memory will let her in, something answers and the lock
  clicks (accessible, never safe); she opens the door onto a shimmering portal and walks
  through. Loading starts on the knock; the memory is built only on entering the portal; the
  hallway is then unloaded, and rebuilt from the saved state on the way back. A brain with a
  travelling impulse and a progress line appears only while loading actually takes time.
- **Elevations:** three. Each has ordinary memories, one Goal room (the way up: a staircase,
  a ladder or a rope) and one Wrong Turn room (a false floor: Claire falls to the elevation
  below, or back into the same hallway on the lowest). Neither is marked on the map or signs;
  some memories return a clue that names the Wrong Turn door. Failed memories raise stress;
  at its maximum the (provisional) losing state ends the run. Memories never kill Claire.
- **Prototype memories:** #4711 Ward Rounds (the old ward as a multi-room memory; three
  fragments unlock the stairwell), #4712 / #6001 the stopped clock (ring the right bell: a
  brass key, or a recovered memory that opens the rope), #4713 the locked cabinet (needs the
  key; its page reveals the Wrong Turn), #5203 three lamps (pull in the right order; opens the
  ladder), #5219 the typed page (a clue), the Wrong Turn rooms #4714, #5207, #6004 and the Goal
  rooms #4715, #5211, #6009. Reaching the top of the rope ends the prototype.
- **Cheat Mode:** Settings → Developer & Cheats → Enable Cheat Mode (off by default; from the
  main menu or the pause menu). It shows each door's name, room type, access and completion on
  the map and in door prompts, Goal and Wrong Turn in their own colours, read from the memory
  definitions only (no scene is loaded); it changes nothing. **F10** in the hall opens the
  developer actions: unlock, enter any memory, force pass or fail, choose or change the
  elevation (ascend, fall), the reshuffle policy, stress, items, and an inspection of the
  state and results.

### R001.1 — Foundation Refinement

- **Steam Audio crash fixed at its cause.** Adding or removing a Steam Audio geometry node
  makes the plugin's worker thread rebuild the acoustic scene (an Embree BVH) at once, even
  with the simulation tick paused. The old ward registers well over a hundred such nodes in a
  single frame (and frees them all in one), so the main thread changed the scene while the
  worker was still building it: Windows' phonon.dll asserted in Embree's `range.h`, and Linux
  crashed on the same threads (reproduced here). `src/audio/steam_audio_lifecycle.gd` now owns
  every swap: the hub pauses the simulation and waits for the worker, removes the outgoing
  environment's geometry one node at a time (each change committed before the next), frees it,
  then registers the incoming environment's geometry the same way, merged into one mesh per
  acoustic material, and only then resumes. Memory modules do nothing for this; leaving for the
  menu releases the geometry the same way.
- **Hold Space to skip** the introduction (menu flight, bathroom, frost and the walk out): a
  small "Hold Space to skip" prompt with a progress line, bottom right. Claire starts at the
  Hall's starting point with the game initialised, every cinematic tween and line cancelled.
- **Doorways:** the dado rail and skirting ran unbroken across every doorway (a bar Claire
  walked through); they now stop at each door casing.
- **Clutter:** the hallways now hold beds, a wheelchair, cabinets, racks, filing cabinets,
  benches, trolleys, chairs, IV stands, mattresses, bins, boxes, suitcases, shoes, folders and
  papers, reused from the ward, in arrangements seeded per elevation (the same each visit),
  against the walls only: a clear passage of at least 0.9 m down the middle, nothing in front of
  a door, the map or the arrival door; static, one box collider per larger piece.
- **Dialogue:** in the Hall only lines marked `"hall": true` in `claire_monologue.json` can be
  said; the hospital's observations are kept for memory modules to reuse. Every swap silences
  the voice, subtitles and queue, so nothing carries over. Five new Hall lines (a knock
  answered, a silent door, the first return, the first fall, the first ascent) take the place
  of the hall notes on those first occasions. The bathroom line (she knows her name) and the
  map line ("Claire? Who's Claire?") are unchanged. All eight Hall lines are subtitles until
  recorded (see `docs/BACKLOG.md`).

### R002 — The First Memories

Claire is a writer who can no longer tell her memories from her fiction. Six designed memories
now stand behind doors across the three elevations, each an independent module (see
`docs/MEMORY_MODULES.md`, with the memory register). Completing one asks, if its definition
says so, **"Does this memory belong to me?"** (Yes / No / I don't know), then shows the object
that settles it - a typed manuscript page, a photograph of what she is looking at, a tape
recording's transcript, or a plain line - and its origin: **PERSONAL** ("This happened to
me.") or **FICTIONAL** ("I wrote this."). The answer and the origin are kept apart from the
pass; the door's blank sign then shows the origin. Origins are provisional and configurable,
and say nothing definite about Claire's life.

- **M001 The Balancing Act (#4716, elevation 1).** A rope between two platforms a few
  centimetres above a floor. A third of the way over, the floor drops away, the walls and
  ceiling go, and she is on a rope hundreds of metres above a forest in open air: wind all
  round, gusts, an instinctive glance down. Balance is forgiving (A / D or the stick sideways
  against the lean). A fall cuts to black before the ground: a failure with stress, never a
  death; a configurable scripted fall puts her back and is not a failure. The pen on the far
  platform passes it.
- **M002 The Spider Room (#4718, elevation 1, needs the pen).** A small flat, the spiders and
  the sink encounter's assets reused: a few at first, then up the drains and across the walls,
  then out from under the furniture as she searches for the key to the padlocked cupboard.
  Inside, the nest; she reaches in for a red tin while they pour over the sill. Nothing harms
  her; they stay clearly visible.
- **M003 The Fitting Room (#5213, elevation 2).** A tailor's back room of beige adult and child
  mannequins. The order book says how three of them should stand; turn each one to match. They
  move only when she is not looking (the mirror shows it): small shifts, a head turning, steps,
  relocations, one facing her, one closer, a head that comes off. A correct turn always holds.
  Solved, every figure turns its back and the exit lights.
- **M004 The Burn Room (#5224, elevation 2, opened by M003).** A corridor, a day room with a
  typewriter, an office with a fire report, and a closed room where a covered figure lies
  under a fire blanket. Muffled screams, the crackle of flame. Put things back as the report
  has them (light the heater, lay the typed pages on it, close the door) and the room burns as
  it did - flames, smoke, the roar - then goes out to ash. A wrong order is refused and set
  back. The figure stays covered; whether Claire had a part in it is left open.
- **M005 The Pump Room (#6012, elevation 3).** The steel door slams behind her and water
  starts to rise (220 s by default). The wrench is in the tool locker; four bolts hold the
  floor grate; under it, a flooded culvert, a passage barely wider than her shoulders, and a
  ramp up into air. Above and below water sound different (muffled, the drone, bubbles, her
  heartbeat), and visibility closes in under it. Out of breath (45 s by default), the screen
  goes dark: a failure with stress, never a death.
- **M006 The Sound Room (#6017, elevation 3, opened by M005).** A near pitch-black maze; the
  lighter will not stay lit. Everything is heard and nothing seen: whispers at either ear,
  children crying, laughing and running behind the walls, bare footsteps that follow her and
  stop when she stops, breathing round the next corner, voices through a wall, a laugh cut
  off - positional Steam Audio sources occluded by the maze's walls, moving through it, with
  long near-silences. "Beep beep, Claire!": far off, nearer, round a corner, at last right
  behind her (used four times at most; never seen). A high bell, a music box and a low chime
  repeat from three dead ends; silencing all three opens the far door onto warm light.
- **Developer tools** (F10) are available **only with Cheat Mode on** (Settings → Developer &
  Cheats): enter any memory, restart it, return to the hallway, trigger its major phases,
  force pass or fail, override an origin, test a personal or fictional reveal in each medium,
  set stress.
- **Fixes:** the freeze after "A trolley's wheel squeaking. Someone counting under their
  breath." in #4711 (a looping tween that outlived its light in release builds), and #4711 no
  longer brings in the old hospital's antique camera.
- **Audio:** the ElevenLabs key is still at its own quota, so every new line of Claire's (and
  the clown's) is a subtitle; new sounds are reused recordings or procedural stand-ins
  (`tools/audio/synth_r002.py`). See `docs/BACKLOG.md` for the list of missing recordings.

## Controls

| Key | Action |
| --- | --- |
| W A S D | Walk |
| Mouse | Look |
| E | Use what is highlighted: doors, pull cords, fuse, doll, crib, cane, the camera, the elevator's buttons, the door at the end of the corridor; knock on the basement's locked mortuary doors; take pills, a pen or a manuscript page |
| Q | Antique camera out / away (once picked up) |
| Right mouse button (hold) | Look through the camera's viewfinder |
| F1 | Toggle clean / found-footage rendering (remembered) |
| F2 | Toggle Steam Audio / native Godot spatialisation (remembered) |
| F3 / F4 | Music quieter / louder (3 dB steps; remembered) |
| F5 | Music off / on (remembered) |
| F | Lighter on / off |
| Space (hold) | Skip the introduction |
| Esc | Pause: Resume, Settings, Return to Menu, Exit |
| F9 | Performance overlay on / off (FPS, average, 1% low, frame, CPU and GPU time, renderer, preset) |
| F10 | Developer tools (the game keeps running): Other Presence (state, position, target, fear, voice lines, profile, levels, signal processing); Locked Room (answers, knocking, reset); Candles (stages 1-3); Temptation (spawn lying or rolling objects, force a scare, settings); Sanity (value, freeze, settings) |

**Controller (DualSense, also any SDL-mapped pad):**

| Button | Action |
| --- | --- |
| Left stick / right stick | Walk / look (smoothed, with deadzone) |
| Cross | Use what is highlighted; confirm in menus |
| Circle | Back in menus |
| Square | Lighter on / off |
| Triangle | Antique camera out / away |
| L2 (hold) | Look through the viewfinder |
| Options | Pause |
| D-pad / left stick | Menu and settings navigation |

L3 (sprint) and Circle (crouch) do nothing in play: the game has no sprint or crouch, and none
was added for the controller. R2 is reserved (`item_use`) and unused. Prompts switch to
PlayStation symbols as soon as the pad is used, and back to keys on keyboard or mouse input.
Settings add look sensitivity, stick deadzone, invert Y and vibration (subtle, on by default).
Unplugging the pad mid-game pauses; reconnecting works without a restart.

**Keyboard-only test mode** (development and playtesting only, for a cloud PC streamed
through a browser where the mouse cannot be captured). Turn it on in Settings > Keyboard-only
test mode (reach it with Tab and Enter; it is remembered). While it is on the mouse is never
captured (only hidden in play) and no mouse movement or click does anything in play:

| Key | Action |
| --- | --- |
| W A S D | Walk (unchanged) |
| Arrow keys (hold) | Look: smooth, continuous turning; "Keyboard look sensitivity" in Settings |
| E | Use what is highlighted (unchanged) |
| F | Lighter on / off (unchanged: the game has no left-mouse action in play, so F keeps it) |
| Q (hold) | Look through the camera's viewfinder (replaces the right mouse button; takes the camera out if it is away) |
| C | Antique camera out / away (moved from Q) |
| Esc | Pause; in a menu, back; closes the F10 panel first when it is open |
| Tab / Shift+Tab | Next / previous control in menus, settings and the F10 panel |
| Arrow keys (in menus) | Move between controls; left / right change sliders and option lists |
| Enter (or Space) | Activate the focused button, toggle, or open / choose in a list |
| F1-F5, F9, F10 | Unchanged |

In the F10 panel, Tab reaches every tab, button, list and slider (left / right on the tab
bar switches tabs); WASD still walks and looking is held still while it is open. A display
change asks for confirmation with "Keep" already focused. Turning the mode off restores
the standard bindings (Q camera, right mouse button viewfinder, mouse look) at once.
Source: `src/app/keyboard_mode.gd`.

The game starts in the main menu (fullscreen). Settings (also in the pause menu): master,
music and voice volume, music on/off, subtitles, Steam Audio, found footage, fullscreen,
V-Sync, render resolution, shadow quality, mouse sensitivity; kept in `user://settings.cfg`. **Use headphones**: binaural rendering is
designed for headphones, not speakers. There is no HUD; mode changes are printed to the
console (run the `*.console.exe` wrapper to see them).

## The Children's Ward (Operation 012)

- **Where.** The ward corridor no longer ends in a window: its west end is a pair of glazed
  doors under a CHILDREN'S WARD sign. Beyond lies a second corridor with the children's
  dormitory (eight cots, one pushed out into the aisle, bunting, a nursery frieze, a mobile),
  the nurses' observation station (windows into the dormitory, the playroom and the corridor,
  a desk lamp still burning), the playroom (low table and chairs, a rocking horse, toy shelf,
  blackboard, a box of toys, drawings pinned along the wall), the children's bathroom (low
  basins and WCs, potties), three small side rooms (a crib watched by a chair; a bed with a
  drawing half under it; an oxygen tent behind a boarded window, no light at all) and a store
  room of abandoned belongings (suitcases, shoes, a pram, folded cots, teddies, dolls). Moon
  through the north windows, a sodium glow through the west window, pull-cord bulbs in every
  room but one (all off at first), Steam Audio geometry on every wall, door and large prop.
- **What happens there.** Most of the time, nothing: long quiet stretches with the rain.
  Now and then one small thing: a child laughing somewhere far off with no place to it,
  small feet running between rooms (or above the ceiling), a giggle behind a closed door, a
  few notes of a music box running down, a door easing itself almost shut. Toys Claire is not
  looking at are not quite where they were (chairs and dolls turned to face her), the rocking
  horse is still swinging when she comes to look, and one teddy bear keeps turning up in a
  new place ahead of her. Once each per session: a ball rolls slowly out of the dark side room
  across the corridor while she is looking down it; a small hand grips the playroom's door
  frame at child height, and is snatched back into the dark when she sees it; and in side room
  2, picking up the drawing under the bed ("DONT LOOK") lowers her, slowly, to the floor to
  look - and something is there. The mannequins (and a second child mannequin, standing
  between the cots) and the Other Presence walk the wing; candles, collectibles and their
  pursuits can appear in its rooms; Claire has twelve new lines there (subtitles only).
- **Developer tools.** F10 → "Children's Ward": go to the wing, switch the haunting off, play
  any ambient event, move a toy or the teddy, rock the horse, roll the ball, show the hand,
  start the under-bed sequence.
- **Audio.** The ElevenLabs API key is still at its own credit quota (no credits spent):
  laughter, running feet, whispers and breathing reuse the existing recordings; the ball, music
  box, rocking-horse creak and toy scrape are procedural stand-ins
  (`tools/audio/synth_op012.py`); Claire's new lines are subtitles with
  `recording_pending` (files named `vo_claire_cw_*` in `custom/audio/` play automatically).
- Sources: geometry and props `tools/blender/build_op012.py`, scene `tools/gen_op012.py`,
  textures `tools/gen_op012_textures.py`, materials `tools/make_op012_materials.py`, scripts
  `src/childrens_ward/`.

## Content expansion (Operation 011)

- **The locked room.** The chained mortuary doors at the west end of the basement corridor
  never open. E knocks (one knock per press). When Claire stops, something inside may answer
  from behind the doors (Steam Audio, occluded): her rhythm knocked back, a late, hesitant
  knock from low down, fingernails drawn down the inside, furniture dragged deeper in, a
  whisper telling her to go away, a sudden violent hammering, or nothing. Answers never repeat
  back to back, the quiet ones come first, persistent knocking agitates it, hammering is
  followed by a long silence, and enough knocking can silence it for good.
- **The red candles.** After a while exploring, a lit red candle stands in a room Claire is
  not in; minutes after she finds it, another in a different room. On the next elevator ride
  after that (never one the black hands stop), the lamp sags, a candle is suddenly standing on
  the car floor, four more drop one by one with the weight of concrete, then they light in the
  order a star is drawn, the lamp dies and a sooty pentagram shows between them. The doors
  stay shut until the last has caught.
- **The Temptation and sanity.** Amber pill bottles, Claire's fountain pen and pages of her
  typed manuscript lie about the hospital; taking one restores a little sanity. Some roll away
  as she comes near, into a room or down the corridor, and wait if she falls behind. The first
  pursuits are always harmless; after that about one in ten ends with something waiting (a
  door slamming behind her, a breath at her ear, the object snatched away with a giggle, a
  mannequin in the doorway behind her, the room's light dying). Sanity drains slowly, faster
  in the dark, and drops with encounters; low sanity slowly narrows and drains the edges of the
  picture and, when very low, brings faint whispers. Nothing is blocked or lost by it.
- Every sanity and Temptation number is adjustable in F10 and saved to
  `user://temptation.cfg` (sections `sanity`, `temptation`).
- **Audio.** The ElevenLabs API key reached its own credit quota after one take (12 credits):
  Claire's eleven new lines show as subtitles only (one recording, "Another one...", exists),
  the occupant's "go away" is an unintelligible whisper with a subtitle, and the remaining
  effects reuse existing sounds (`AudioDirector.ALIASES`) or are procedural stand-ins
  (`tools/audio/synth_op011.py`: knocks, rolling, pickups). Files supplied later under the
  logical names (`tools/audio/op011_audio_spec.json`, or `custom/audio/`) replace them with no
  code change.

## Graphics settings and performance (Operation 009)

Settings (main menu or pause menu) has a **Display** and a **Graphics** section. Every change
applies at once, in the menu and during play; only the rendering method needs a restart.

**Display:** window mode (Fullscreen, Borderless, Windowed), resolution (common sizes that
fit the screen, and the screen's own), V-Sync, frame-rate limit (30, 60, 120, 144, unlimited),
the performance overlay (also F9) and the rendering method. A new window mode or resolution
must be confirmed within 15 seconds or it is undone. Godot never changes the monitor's
display mode: in Fullscreen and Borderless a lower resolution renders the 3D picture at that
size and scales it up (the menus stay sharp); in Windowed it sets the window's size.

**Graphics:** a preset and the settings it sets. Changing any one setting makes the preset
Custom (or the preset it then matches).

| Setting | Performance | Low | Medium | High (intended) | Ultra |
| --- | --- | --- | --- | --- | --- |
| Render resolution / upscaling | 50%, FSR 1 | 75%, FSR 1 | 90%, FSR 1 | 100% | 100% |
| Texture quality (mip bias, anisotropy, mesh detail) | Low: +1 mip, 2x, coarse LOD | Medium: +0.5, 4x | High: 0, 4x | High | Ultra: 16x, finer LOD |
| Shadows (filter, sun atlas, lamp atlas) | Minimal: hard, 1024/1024, lamps cast shadows only within 7 m (the moon and Claire's lighter always) | soft very low, 2048/2048 | soft low, 2048/4096 | soft medium, 4096/8192 | soft high, 8192/8192 (32-bit) |
| Global illumination (SDFGI, SSIL) | Off (a little more flat ambient light instead) | SDFGI half-res, 8 rays; no SSIL | SDFGI half-res, 16 rays; SSIL low | SDFGI 32 rays; SSIL high | SDFGI 64 rays, light every frame, +1 cascade; SSIL ultra full-res |
| Ambient occlusion (SSAO) | Off | low | medium | high | ultra, full resolution |
| Volumetric fog and lighting | Off | 64x64x48 | 80x80x64, filtered | 96x96x64, filtered | 128x128x128, filtered |
| Mirrors | Minimal: 1/4 density (256 px), 1 frame in 3, no reflected lamp shadows or effects | 512 px, 1 in 2 | 900 px, every frame, effects | 1280 px, MSAA 2x | 2048 px, 1.4x density, MSAA 4x |
| Surface reflections (SSR) | Off (probes only) | 35% steps, no rough | 65%, low rough | as authored, medium rough | 2x steps, high rough |
| Anti-aliasing | FXAA | FXAA | TAA | MSAA 2x + TAA | MSAA 4x + TAA |
| Environmental particles | 30% | 60% | full | full | full |
| Post-processing | Minimal: no glow, no debanding | glow | glow | glow | glow, bicubic upscale |
| Found-footage effects | Reduced | Reduced | Full | Full | Full |

**Performance Mode** is for judging play on modest hardware, not for looking at: it shows
the note "Performance Mode significantly reduces visual fidelity and atmospheric effects.
This is not the intended visual experience of Unwritten Memories." Gameplay, the mannequins,
the Other Presence, every encounter, Steam Audio and the lights (switches, cords, fuse,
lighter) are unchanged. Where an encounter leans on something it turns off: the mirrors still
reflect (coarsely, a few times a second), so the mirror events and the mannequin in the
glass still work; the projector's beam, normally light in the fog, is drawn as a faint cone;
the carnival dust and the lift's mist keep a third of their particles. Without real-time GI the
ambient light is raised a little so rooms lit by bounced moonlight stay readable, and lamps
far from Claire stop casting shadows (near ones still do, so walls keep their light out).

**Rendering method** (restart required): Forward+ (intended; everything above), Mobile
(Vulkan; no SDFGI, SSIL, SSR, volumetric fog or FSR 2; Claire's skin loses its subsurface
scattering) and Compatibility (OpenGL 3; also no SSAO, TAA, FSR or automatic exposure, so the
found-footage exposure is fixed). The choice is stored in the user folder
(`renderer_override.cfg`); starting the game with `--rendering-method forward_plus`
overrides it if a method does not work on a machine.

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
asset with a warning. The Other Presence's lines are replaced the same way, by the file
names in `assets/audio/_inbox/OtherPresence/Horror_Voice_Processed/` (for example
`custom/audio/03_I_can_hear_you_Frightened.wav`, or `Jeff_G_-_Anyone_there.mp3` for the
calm delivery); the game applies its voice processing to whatever recording it finds. Positional sounds should be **dry mono**; Steam Audio adds
direction, distance, occlusion and room acoustics. The full contract is in `assets/README.md`.

### Tuning the Carnival Window

`custom/tuning/carnival_window.cfg` (next to the executable, or in the project's `custom/`)
overrides the Carnival Window's timing, gains and geometry without rebuilding: the residual
fair's layers, the tap interval, the trigger depths at the doorway, the swing (closest gap,
swing and creep time), the laugh envelope (repeats, floor, escalation, cut, ceiling, gain),
the experimental horn instead of the laugh (`use_horn = true`), the dust. Every key with its
default and meaning is in `docs/carnival_window.example.cfg`; values are read when the
encounter starts (restart the game after a change).

## Layout

| Path | Purpose |
| --- | --- |
| `src/memory_core/` | R001: memory definitions, results, context, `MemoryModule` base, registry, game state, Cheat Mode, `MemoryKit` building helpers, portal |
| `src/hall/` | R001: the hub (`hall_game.tscn`, `MemoryGame`), the hallway, memory doors, map, brain loader, F10 memory panel, elevation definitions |
| `src/memories/` | R001: the memory modules (one folder each; `_template/` is the starting point) |
| `src/app/` | Game scene, settings, global toggles (F1-F5), pause, opening sequence, end of the prologue |
| `src/menu/` | Main menu: the live lake scene, menu style, settings panel, pause menu, credits |
| `src/presence/` | The Other Presence (Operation 008): hearing, route-graph navigation, fear, voice lines, quiet footsteps; `PresenceVoiceFX`, the decaying-signal voice processing (three profiles) |
| `src/graphics/` | Display and graphics settings, presets, their live application (engine, environments, mirrors, lights, found-footage pass) and the performance overlay (Operation 009) |
| `src/devtools/` | F10 developer tools panel (Other Presence, Locked Room, Candles, Temptation, Sanity) |
| `src/locked_room/` | The locked mortuary (Operation 011): knocking and the answers from inside |
| `src/candles/` | The red candles (Operation 011): the candle (wax, flame, light), placement, the elevator sequence, the pentagram |
| `src/temptation/` | The Temptation (Operation 011): collectibles (pills, pen, page; rolling), placement and pursuits, the occasional scare |
| `src/sanity/` | Sanity (Operation 011): drain, losses, rewards, the perception veil and whispers |
| `src/childrens_ward/` | The children's ward (Operation 012): its ambience, moving toys, rocking horse, ball, hand, teddy and the bed |
| `src/monologue/` | Claire's inner monologue (event cues, queue, recordings) and subtitles |
| `src/environment/` | Ward wiring (acoustic geometry, collision, wet/frosted glass), decay surface shader (localised by a world-space decay map since Operation 007) |
| `src/entity/` | The mannequins: variants, pose rig with fingers, visibility (direct, peripheral, mirror), behaviour, route graph, scripted control, ragdoll, rolling heads |
| `src/interaction/` | E-key interaction ray, interaction zones, the in-reach highlight |
| `src/props/` | Doors, locked doors, hanging bulbs (optional enamel shade), the powered fixture lamp, master fuse and power grid, interactable props |
| `src/events/` | Reusable event system: triggers (interact, room entry, proximity, sequential gaze), `Encounter` base, `EventContext` steps |
| `src/encounters/` | The doll, cane, burn ward, sink and carnival window encounters (with the 3D red balloon); the Burn Ward glow; the viewfinder scare |
| `src/camera/` | The antique camera: held item, viewfinder shader, pickup |
| `src/projector/` | The staff quarters' 8mm projector: movement recorder, replay Claire (Mixamo clips retargeted to her skeleton), replay mannequin, film shader |
| `src/elevator/` | The elevator: car, doors, dials and buttons, travel between floors 3 and -1, the black hands encounter |
| `src/basement/` | The basement level: lights, exposure limit, drips, pipe knocks, drafts |
| `src/cabin/` | The End of Prologue cabin: room, posed body, cinematic |
| `src/creatures/` | Spiders and cockroaches (shader-animated legs, population director) |
| `src/mirror/` | Real-time planar mirrors (reflected off-axis camera) and the aged-mirror shader |
| `src/weather/` | Lightning and distance-dependent thunder |
| `src/audio/` | `SpatialEmitter` (Steam Audio / native per source), `AudioDirector` (one-shots, loops, travelling sources, layers, loudness targets, perception filter), `AmbienceDirector` (room tone, drones, random occurrences), `MusicDirector`, glass scratching |
| `src/player/` | First-person walker, Claire's MPFB body (procedural feet, torso, arms), `LimbIK` (two-bone IK, finger curl), breathing, the lighter |
| `src/perception/` | Found-footage camera pipeline; vision distortion layer (independent of found footage) |
| `src/core/` | Runtime asset resolver and texture overrides |
| `assets/` | `template_` audio/graphics, materials, models, Steam Audio configs and acoustic materials |
| `tools/` | Blender builders (ward, mannequin, props, player body, cabin props), ward scene generator, texture/material/audio processing (imports, loudness, sprint step extraction), cabin asset fetch, capture and audio probes; Operation 007: decay map, decal and signage generators (`gen_decay_map.py`, `gen_decals.py`, `gen_signs.py`), detail builder (`blender/build_op007.py`) and matched view captures (`capture_views.gd`) |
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
