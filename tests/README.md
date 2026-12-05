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

