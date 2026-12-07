# Testing baseline (Godot 4)

Testing starts with the **first implemented module**, not with speculative starter-pack scaffolding.

- Pick **GUT or GdUnit4**, compatible with the pinned Godot 4.x minor version, once in `docs/PROJECT_BRIEF.md`.
- A **module** is an implemented component with one responsibility (usually `src/<module>/`). Give its essential logic headless automated tests where feasible.
- An **important interaction** is a contract between two or more modules that affects gameplay/state. Add automated integration tests for those contracts, updating them when either side changes.
- Visual, animation, audio and control **feel** also require a short, relevant **manual checklist**, since headless tests cannot establish quality of presentation.
- Document exact commands to run logic tests headlessly, and keep tests practical. Do not claim tests passed if Godot, the runner or dependencies are unavailable; state **not run and why**.
- Asset resolver tests must cover override precedence, missing/invalid fallback, supported formats and override-root selection, using an injected temporary folder (see `assets/README.md`). Exported-game verification follows guideline 4; if no export was approved, report it as pending.

## Operation 000 — commands and manual checklist

```
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json
godot --path . --script tools/verify_steam_audio.gd   # needs a display (xvfb-run works)
```

`tools/audio_probe.gd` records the mixed output with Godot's movie writer for objective level,
clipping and inter-aural checks. None of these establish perceived quality.

Manual checklist (headphones, Windows build, normal listening level):

1. Eyes closed, stand still: point at the window, the scratching, and the thunder direction; turn 180° and check that the image rotates with you.
2. Walk to the window and away: rain on the glass grows close and bright; outside rain and wind stay muffled behind the glass and wall.
3. Stand beside the window wall (not in front of the glass): exterior sounds dull further.
4. Scratching starts from different spots on the glass and is clearly *outside*.
5. Footsteps sound like the small, hard room (short reverb), not a dry booth or a hall.
6. F2 back and forth: native mode must still play everything at a comparable level; Steam Audio should be clearly more externalised and room-like.
7. F1 back and forth: found-footage adds exposure adaptation, grain in shadows, slight barrel distortion and gentle handheld inertia; nothing is exaggerated; clean mode is stable.
8. Wait for lightning: the room flashes cold through the window; thunder follows after a distance-dependent delay.
9. Nothing outside the window is ever visible beyond rain on the glass and the flash glow.
10. Esc quits cleanly.

## Operation 001 — additional manual checklist

Automated tests cover the visibility maths, mirror camera maths, entity rules (settle limits,
destination choice) and the ward/entity contracts (walls block sight, doorways do not, frozen
while watched, moves when unwatched, mirror sight is not direct sight). They do not judge
whether anything looks or feels right.

1. Look at the mannequin, then slowly sweep it to the edge of the screen and just past: it
   must not move while any part is near the frame edge.
2. Look away (or step behind a wall) for half a minute and come back: it has gone or changed
   pose, and you never see a jump.
3. Watch a doorway it is likely to pass; turn towards it quickly. Sometimes it is caught
   mid-step and stays frozen, sometimes a foot, arm or head finishes the last bit.
4. Room A and bathroom mirrors: the reflection is perspective-correct while you move; with the
   figure behind you, it may move in the mirror; turning round freezes it.
5. Its steps, creaks and scrapes come from where it is, are muffled behind walls and carry
   through open doors; long stretches stay silent.
6. Over ~15 minutes its resting places drift slightly towards where you spend time, but it
   never follows you directly or approaches closer than about two metres to rest.
7. Lighting: rooms and corridor are dim but readable in found-footage mode; check the clean
   view (F1) on the target GPU.


## Operation 002 — additional manual checklist

`tests/integration/test_op002.gd` covers doors and route blocking (both ward leaves), the
master fuse and switch memory, the three variants (joints, fingers, sizes), scripted
posing, head detachment, ragdoll collapse and reassembly, simultaneous event steps, silent
missing audio and once-per-session encounters. None of it judges look or feel.

1. E on each door, pull cord, the fuse, the doll, crib and cane; locked doors rattle.
2. Fuse off with some bulbs on: the ward goes dark; fuse on: the same bulbs come back.
3. Close room A's door while a mannequin is inside and watch it stay there.
4. Doll (ward): the heads snap off, drop, bounce and roll - visibly turning and wobbling,
   not sliding - to you through doorways, wherever you stand; each rolls out and settles.
5. Cane (nurses' station): screams and running feet race past to the exit (voices and feet
   apart); the three figures are found frozen at the doors; at about 2 m they collapse with
   a blow far too heavy, then lie still.
6. Burn ward (room B): entering brings the fire roar and a muffled scream from under the
   blanket; nothing visible changes; the ambience returns.
7. Sink (room A): mirror, then basin: wooziness, the view held on the drain, spiders pour
   out and vanish over the rim; control comes back slowly; under the sink is nothing.
   Toggle F1 during it: the distortion is the same with and without found footage.
8. Spiders and cockroaches appear now and then and flee when approached.
9. Supply a sound with only one variation (e.g. `custom/audio/door_open.wav`) and with
   none: nothing waits or breaks.

## Operation 003 — additional manual checklist

`tests/integration/test_op003.gd` covers the body standing under the camera with the head
not drawn, the two-bone IK reaching a target, the hand touching a door handle before the
door opens, the Carnival Window running to its blackout, the Burn Ward glow's conditions,
the end of the prologue at the corridor's end door; `tests/integration/test_cabin.gd` the
cabin on its own (props, panes, hands clear of the typewriter). None of it judges look,
sound or timing.

1. Look down standing still and walking: belly, hands, legs and feet; no neck, no hair,
   nothing clipping into the view. Feet stay planted and step.
2. In the bathroom and room A mirrors: the whole woman, her head following your view.
   In bulb light, her shadow on the floor and walls.
3. E on a door handle, a pull cord, the fuse lever, the doll, the cane and the crib: the
   hand reaches the object, the fingers take the right grip, the action happens on contact.
4. Breathing is barely audible at rest, more present when walking, heavier during and for
   a while after an encounter. Clothing rustles when moving; the hand makes a contact sound.
5. Ambience: room tone and drones shift slowly; distant knocks, scrapes and rare faint
   whispers or steps come from different places; music comes and goes softly (F3/F4/F5).
6. Carnival Window (shared ward, west window): coloured lights and distant music grow as
   you approach; at the glass they go out; a faint red balloon and far laughter.
   *(Rising mannequin replaced by the Carnival refinement; see below.)*
7. From the corridor with room B's door open, wait a few minutes: now and then an orange
   glow fills the Burn Ward for seconds, silently.
8. E on the door at the east end of the corridor: fade to black, "End of Prologue", then
   the cabin: wake slumped on the desk, rain on the window over the lake, the glass, the
   green typewriter; she leans in and reads the typed line; one key strikes the page, she
   pulls back, silence, a second key - her hands on the desk, nowhere near the keys; black.
   Esc quits.
9. Nurses' station: the desk now stands about half a metre from the west wall so the
   master fuse can be reached; check it still looks natural.

## Operation 004 — additional manual checklist

`tests/integration/test_op004.gd` covers the opening taking control and giving it back
(both lines said, vision clear), the monologue (a line once only, its subtitle without a
recording, waiting out an encounter, the spider line wired to the sink encounter), the
highlight on the door in reach and not from across the room, settings persistence, the
pause menu and the main menu's options; `test_op003.gd` now checks `LimbIK` and the
one-press door toggle. None of it judges look, sound or timing.

1. Main menu: the lake at night, the cabin's lit windows reflected in the water, rain on
   the surface, mist drifting, reeds and trees moving, the hospital dark above the forest.
   Title and options legible; Continue greyed out; Settings and Credits open and close (Esc
   or Back). Rain, forest and soft music play.
2. New Game: fade, then Claire comes to: blurred, doubled, muffled; eyelids; a groggy line
   (subtitle), a gentle head shake, the head lifts, the second line; focus and sound return
   and you can look, then walk.
3. Claire in the bathroom and room A mirrors and in her shadow: a woman with long dark hair;
   looking down, the sweater, legs and boots; nothing clips into the view at any pitch.
4. Highlight: a faint glow on what E would use, only within reach and in plain view; none
   through walls or from across the room. Doors open or close with one press, without any
   walking or dragging; locked doors still rattle.
5. Monologue: the lines are sparse, never during an encounter, never repeated; after the
   sink the spider line. Subtitles can be turned off; the voice volume slider works once
   recordings exist.
6. Esc pauses (the world stops, sound included); Resume, Settings (changes apply at once),
   Return to Menu (back to the lake), Exit. After the cabin's last shot, the menu returns.
7. Carnival Window: the balloon is a red latex balloon with a tied neck and a dangling
   string, a dim silhouette against the faint glow. The doll sits slumped against the head
   rail of its bed, legs splayed, one hand in its lap.

## Operation 005 — additional manual checklist

`tests/integration/test_op005.gd` covers the doll being the E target beside its bed, a
mirror behind walls not counting as in sight, the mannequins' much longer rests, a
recording behind every line of Claire's, the dead elevator buttons on floor 3, a full ride
down through a forced black-hands encounter (car and player arrive together, basement shown
and ward hidden, -1 dead in the basement) and back up, and the lighter lighting and going
out. None of it judges look, sound, timing or frame rate.

1. Hallway performance: walk the corridor past the bathroom and room A with the mirrors in
   and out of view; no long stalls (a short hitch the first time a new area comes into
   view is a shader compiling).
2. Mannequins: long stretches of stillness; moves are rarer and not on a rhythm.
3. Doll: E on the doll; its head comes off, rolls across the floor with rolling sounds and
   settles.
4. Claire: her voice on waking, the spider, after encounters, now and then while exploring,
   at the elevator and in the basement; never during an encounter; subtitles match.
5. Elevator: linen-room door at the corridor's east end, call button, doors open; inside
   only -1 works (others click dead, with a line the first time). Slow descent; the dial
   needles follow; motor and rattle come from the car. In the basement only 3 works.
6. Black hands (forced 80% on the first descent): screech and jolt, lights out, then a
   dim lamp; black fingers pry the doors a few centimetres; beyond only darkness; a sound
   from beyond; the fingers strain; the doors slam; the fingers dissolve into black mist;
   the lamp and motor return and the car goes on down.
7. Basement: much darker than the ward; the failing bulb in the lobby, a cold glow under
   the light-well; drips and the odd pipe knock; standing in the dark, Claire mentions the
   lighter.
8. Lighter (F): hand rises, lid flips, strike (sometimes twice); the flame sways as you turn
   and leans near the light-well; warm light with moving shadows; F closes it and the hand
   drops away.

## Carnival Window refinement — additional manual checklist

`tests/unit/test_laugh_envelope.gd` checks the close-up laugh stream (uncompressed source,
peak before the cut, a full-intensity hold, no tail, never above the ceiling, last sample
silent). Both doorway paths, the swing's distance to the eyes and the clean-up were checked
with headless probes (not in the suite: each takes about 20 s of real time). Effectiveness,
timing and atmosphere are for the playtest; tune them in `custom/tuning/carnival_window.cfg`
(`docs/carnival_window.example.cfg`).

1. Lights: from across the ward a ferris wheel of coloured bulbs, a big top with two king
   poles and a garland of warm bulbs between their tops, strings of coloured bulbs that
   fade in and out one by one; still far off and dark around them.
2. After the balloon: a distant crowd, faint circus music in stretches, children laughing
   now and then, rarely a far clown; all from out beyond the window, drifting in level.
3. Head for the doorway: a sharp tap on the glass behind you, then a louder, harder one.
   Turn round and back, or ignore it: crossing the doorway, the bloodied mannequin with the
   red nose swings up from the floor at your left, face to face, laughing louder until it
   crumbles to dust on the draught. The fair stops dead the moment it moves.
4. Afterwards only the hospital: no repeat, the ward's own mannequin of that kind is gone for
   at least 45 s and returns where it stood, unseen.

## Operation 006 (playtest refinements) — additional manual checklist

`tests/unit/test_op006.gd` checks the projector's movement record (rate, bound, start at
the last observation or at entry, interaction timestamps), the replay mannequin's stride,
the crumpled pose and the monologue's withdrawal of a queued line. The camera pickup,
finder, twitch and scare, the projector film (timeline, camera shots, layers, stop on
leaving) were checked with headless render probes (not in the suite: each takes minutes
of real time with a software rasteriser). Effectiveness is for the playtest.

1. Highlight: only a door's handle (and a faint outline) glows; other things glow softly.
2. Footsteps: they stop when you stop, never overlap, no clicks.
3. Body: looking down while walking, turning, holding the lighter or the camera, and in
   the elevator, nothing of Claire clips into the view.
4. Darkness: without light the ward is hard to read; after about 30 s of continuous
   darkness one line; light a bulb or the lighter first and it never comes.
5. Elevator buttons: each button is easy to hit, with the mouse and with the stick.
6. Prompts: small, contextual, with key or PlayStation glyphs following the last device.
7. Burn ward: a collapsed body under the blanket with a reaching charred hand.
8. Camera: on the shared ward's nightstand; Q / Triangle out and away; hold the right
   mouse button / L2 for the finder. A mannequin in the finder twitches now and then; after
   the first twitch, lower the camera: it is nose to nose, holds, crumbles; later it stands
   in another room.
9. Projector: enter the nurses' station (glance at the crumpled mannequin or not), walk
   into the staff quarters to the projector. The film shows your own walk and a mannequin
   that rises and follows, frozen whenever the filmed Claire looks at it; it ends with it
   behind her at the projector. Claire's line comes once. Leave the room: lamp and rattle
   stop.
10. DualSense (USB and Bluetooth): sticks, Cross, Circle (menus), Square, Triangle, L2,
    Options; settings for sensitivity, deadzone, invert Y, vibration; unplug and replug.

## Operation 008 (the Other Presence) — additional manual checklist

`tests/integration/test_op008.gd` checks that every line resolves in every delivery, that
the voice render adds static around the speech without clipping, that the profiles grow
stronger in order, that the presence hears by distance, investigates and bolts from a
sound beside it, that anxiety picks the delivery, and that a forced line plays from its
head. Everything else is judged by ear (headphones, Steam Audio on):

1. Start a new game: nothing is heard from it for the first half minute or so after the
   opening. F10 → Show marker shows where it is.
2. Walk, open doors, pull cords: it comes to look, stops, listens, searches nearby rooms and
   gives up. Through closed doors and walls it hears less.
3. Its footsteps are clearly quieter than Claire's and sound like ordinary steps; its voice
   comes from where the marker is, muffled through walls.
4. Stand still near where it searches: it does not find her. Make a noise right beside it:
   it runs (heavier, faster steps) and hides for a while.
5. Long silences between its lines; its delivery grows more frightened as it keeps hearing
   her without finding her.
6. Profiles (F10): Human, Unsettling, Corrupted get progressively narrower, noisier and less
   stable; the static starts just before the words and lingers after them; no clicks.
7. Take the lift to the basement: it goes quiet; the lift is heard when it leaves and
   arrives on the ward floor.

## Operation 007 (visual fidelity) — additional manual checklist

`tests/integration/test_op007.gd` checks that the ward's surfaces use the localised decay
map (and the basement's do not), that the map separates intact and decayed rooms, the
enamel shades, the nurses' desk lamp following the fuse box (and counting as light for the
darkness reminder), and that the new detail adds no collision or Steam Audio geometry.
`tools/capture_views.gd` renders the matched before/after views (clean and found footage)
and prints draw calls, primitives, video/texture memory, frame time and luminance per view
(frame times from a software rasteriser compare only with each other).

1. Every room is readable without a lamp, each with its own light: moonbeams with
   glazing-bar shadows in the shared ward, room A and the burn ward; soft sky in the
   nurses' station and bathroom; grey sky and a warm glow down the corridor; the desk lamp's
   warm pool at the nurses' hatch. The basement stays close to black without the lighter.
2. F1 toggles clean/found footage: both views have similar brightness.
3. The fuse box cuts the desk lamp with the bulbs; the bulbs, pull cords and encounter
   lighting (Burn Ward glow, carnival lights, elevator) behave as before.
4. Room A looks cared for; the shared ward's collapse, the burn ward's soot and the
   bathroom's mould are clearly local. Floors are matt except for puddles.
5. Navigation: no new prop blocks a doorway, the mannequins' routes or an encounter.
6. Performance on a GPU: the corridor with all bulbs lit, the shared ward's moonbeams and
   the bathroom mirror; look for spikes.

## Operation 009 (graphics settings) — additional manual checklist

`tests/integration/test_op009.gd` checks that each preset sets every setting and is
recognised again, that changing one setting makes the preset Custom (and back), that
Performance is below Low in every setting, and that Performance switches off real-time GI,
SSAO, SSR and volumetric fog, halves the render scale and shrinks the mirrors in the
shipped scene while High restores what each environment was authored with.
`tools/capture_presets.gd` renders fixed views under each preset and prints draw calls,
primitives, memory, frame time and luminance (frame times from a software rasteriser
compare only with each other).

1. Settings opens from the main menu and the pause menu; every graphics change shows at
   once, in the menu and in play. Only the rendering method says "Restart required".
2. Window mode and resolution: a change asks to be kept; with no answer it reverts after
   15 seconds. Settings survive a restart.
3. V-Sync and each frame-rate limit (the overlay shows the cap).
4. F9 (or the setting) shows the overlay: FPS, average, 1% low, frame time, CPU and GPU
   time, rendering method, preset and internal resolution.
5. Each preset on a GPU, in the corridor, the shared ward, the bathroom mirror and the
   staff quarters' projector. Performance shows its note; the mirrors still reflect, the
   projector beam is a faint cone, the lighter still throws a shadow.
6. Changing one setting turns the preset into Custom.
7. Mobile and Compatibility after a restart: the game runs; Compatibility's exposure is
   fixed. Start with `--rendering-method forward_plus` to recover from a method that fails.
