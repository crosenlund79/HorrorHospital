# Dialogue manifest: Claire's inner monologue (Operation 004)

**Status: proposal awaiting the user's approval.** Nothing has been generated and no ElevenLabs
credits have been used. Until recordings exist, every line shows its subtitle on its own,
for an estimated duration, and Claire's breathing and waking stay silent. The old male
breathing and waking recordings are no longer used. They are still in
`assets/audio/_inbox/`, untouched.

- **Voice:** ElevenLabs voice ID `zwXJekcXXhKWo2NhxDc5` ("Unwritten Memories - Claire": generated,
  English, mid-30s, warm, slightly husky). Checked through the API without generating anything.
- **Proposed model:** `eleven_v3`, which understands the bracketed performance tags. The tags
  are sent with the text and are never shown in subtitles.
- **Format:** mono 44.1 kHz WAV (or OGG), dry. No added reverb: the game places the voice.
  Each line is a separate file. Variations are optional (`_1`, `_2`, …); the game picks one at random.
- **Where the files go:** `assets/audio/_inbox/` (or `custom/audio/` next to the game, to
  replace them without rebuilding). Each file is named after the logical sound name,
  plus an optional variation suffix.
- **Data:** the text, cues and timings live in `assets/dialogue/claire_monologue.json`.
  Editing that file changes the subtitles and triggers; no code change is needed.

## How the monologue behaves (all lines)

- Each line plays **at most once per session**. Nothing repeats.
- **Never during an encounter:** a line waits until the encounter has finished.
  A line that has waited about 40 s longer than its delay is dropped (the moment has passed).
- **At least 25 s between lines.** The two opening lines are the only exception.
- The voice uses its own **Voice** bus. It is not muffled by the vision/hearing distortion.
  Music dips about 5 dB while she speaks. Rain, footsteps and encounter sounds are not lowered.
- Subtitles are low, centred, italic and above the found-footage layer. They can be turned off
  in Settings, and the voice has its own volume slider.

## Lines

The timing column gives the delay from the cue, plus any waiting the rules above cause.

| # | File (logical name) | ElevenLabs tags + text | Cue / trigger | Timing | Conditions |
| --- | --- | --- | --- | --- | --- |
| 1 | `vo_claire_wake_01` | [groggy, quietly muttering] Jesus, Claire... what have you gotten yourself into? | Opening sequence (new game) | About 5.5 s after the start, once the eyes are open and blurred | New game only; control returns later |
| 2 | `vo_claire_wake_02` | [brief pause, confused and uneasy] What is this place...? | Opening sequence | After the head shake and lift, about 2.4 s after she raises her head | New game only; control returns as vision clears |
| 3 | `vo_claire_first_mannequin` | [whispering, unsettled, a nervous half-laugh] Okay... that's not creepy at all. | First time a mannequin is clearly seen within 5.5 m (walls and doors block the view) | 1.2 s | Not during the opening (while she cannot move) |
| 4 | `vo_claire_locked_door` | [under her breath, tired] Locked. Of course it is. | First attempt on a locked door (E) | 0.6 s | Once only |
| 5 | `vo_claire_power_off` | [softly, dry, nervous humour] Brilliant. Darker. Just what I needed. | The master fuse is switched off for the first time | 1.0 s | Once only |
| 6 | `vo_claire_crib` | [quiet, uneasy] Somebody's baby slept here... | First E on the crib | 0.8 s | Once only |
| 7 | `vo_claire_doll_after` | [shaky whisper, barely holding it together] Don't look at me. Please don't look at me. | After the Doll encounter (the heads have rolled to her) | 2.5 s after it ends | Once |
| 8 | `vo_claire_cane_after` | [shaken, trying to steady her breathing] Okay... okay. I didn't see that. | After the Walking Cane encounter (the collapse at the exit) | 3.0 s after it ends | Once |
| 9 | `vo_claire_burn_ward_after` | [barely a whisper, frightened] There's nobody here. There's nobody here... | After the Burn Ward encounter | 2.5 s after it ends | Once |
| 10 | `vo_claire_sink_after` | [disgusted, still recovering] Seriously... spiders? Why... why those? | After the Sink encounter (the spiders) | 2.0 s after it ends (vision and control have returned) | Once |
| 11 | `vo_claire_carnival_after` | [breathless, swearing quietly] Fuck. Fuck... okay. Keep moving. | After the Carnival Window encounter (the clown mannequin) | 1.5 s after it ends | Once |

Deliberately silent: the Burn Ward glow, the creatures, the mirrors and the End of Prologue.
The fade to black there is better without words. The monologue does not comment on these.

## Claire's own sounds (non-verbal)

These play close to her and without spatial processing, on the Ambience bus, like the current breathing.

| File (logical name) | Content | Proposed prompt (`eleven_v3`, same voice) | Used by | Length |
| --- | --- | --- | --- | --- |
| `claire_wake_1` (`_2` optional) | Coming to: a sharp but quiet intake of breath, a slow shaky exhale, a soft confused groan | `[waking up suddenly, a sharp quiet gasp] ... [slow, shaky exhale] ... [soft, groggy groan]` | Opening sequence (0.9 s in); cabin cinematic (eyes opening) | 4–7 s |
| `claire_breathing_1..3` | Calm, close, quiet nasal and mouth breathing with natural irregularity; no voice | `[slow, quiet breathing, close to the microphone, calm but alert] [inhales] ... [exhales] ...` (repeated about 8 times) | `PlayerBreathing`: crossfaded continuously, louder when walking and during and after encounters | 20–30 s each |

If `eleven_v3` cannot give clean, voice-free breathing, the fallback is the ElevenLabs Sound Effects API
("close-mic calm female breathing, no voice, dry"). The cost there is per generated second.

## Credit estimate (needs approval)

Lines: 744 characters including tags. Three takes per line to choose from is about 2,250 credits.
Breathing and waking: about 900 characters, two takes each, is about 1,800 credits.
**Proposed cap: 5,000 credits.** The project has used 2,222 of its original 15,000-credit allowance
(Operations 000–001). The account counter currently reads 27,741 of 130,676 for this period.

## Approval checklist

- [ ] Lines and tags approved (or edited)
- [ ] Cues and timing approved
- [ ] Breathing and waking recordings approved, including the voice-free fallback
- [ ] Credit cap approved
