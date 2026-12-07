# Horror Voice: Processed Line Set

15 processed assets (5 lines × 3 intensities), plus the 5 untouched originals.
Format: mono, 48 kHz, 24-bit PCM WAV. Every file is normalised to −18 LUFS integrated with true peak ≤ −1 dBTP.
No reverb, echo, music or ambience was added. Every breath, gasp and pause uses the speaker's own recorded material.

```
00_Originals/      the five source MP3s, byte-identical
01_Uneasy/         subtle nervousness
02_Frightened/     real fear, rhythm breaking down
03_Panicked/       near-hysteria, voice failing
_processing_scripts/  engine.py (DSP), scores.py (per-line decisions), render.py
```
Files are numbered in a suggested escalation order: Anyone there → Where are you → I can hear you → You're scaring me → Please, please, just answer me.

## Processing chain (all local and free: Praat/Parselmouth, WORLD vocoder, NumPy/SciPy, librosa, pyloudnorm)

1. **Edit stage.** Each line is rebuilt from source fragments: stutters (repeated word onsets), aborted words, hitching inhales cut from real breaths, reversed exhales used as sharp gasps, lengthened pauses and chokes, and breaths stretched with a phase vocoder that handles noise without artefacts.
2. **PSOLA stage (Praat).** A new pitch target is written every 5 ms on top of the original contour. It includes a per-word semitone offset, wider pitch range (exaggerated or flattened intonation), an irregular tremor at 5–13 Hz whose rate drifts and whose depth flutters, random jitter, and abrupt 50–110 ms **voice cracks**. Durations are changed per word or syllable, not uniformly. The formants rise by 1–5% to mimic a tightening throat.
3. **Voice-quality stage.**
   * **Whisper layer (WORLD).** The same words are resynthesised with noise excitation, high-passed like a real whisper and blended in where the voice should fail.
   * **Period-doubling modulation.** This adds a quiet subharmonic undertone that stays inside his own voice. It is not a pitched-down "demon" layer.
   * **Light saturation.** 4× oversampled and odd-order only, used on strained peaks.
   * **Amplitude modulation.** Irregular modulation on the voice, plus modulation locked to the tremor so pitch and level shake together. Breaths shake on their own.
4. **Master.** 60 Hz high-pass, LUFS normalisation and a true-peak-safe gain limiter that only touches the peaks.

## Line-by-line decisions

| Line | Uneasy | Frightened | Panicked |
|---|---|---|---|
| **Anyone there?** | Longer intake breath, a small hesitation before "there", the question rises a little more | "A–anyone": a caught breath cuts in before "there", which cracks on the rise. Shaking exhale | Starts as a **near-whisper** (afraid to be heard) after two hitching gasps and "A– A–". Then the voice breaks out on "there", rising and cracking twice, and dissolves into a long shivering exhale |
| **Where are you?** | Slower "Where", a tiny gap, slight tremor on "you" | Shaky, louder breath. Brief crack on "Where", a frozen pause, then "are you" rushed and pitched up and breathy at the end | Hitching inhale, "Wh–where" drawn out with a rough undertone, a gasp, then "you" cracks twice and goes airy. After a long silence he **whispers "where…" to himself**, flat and slow, as if he no longer expects an answer |
| **I can hear you!** | Slight drag on "I", a short hesitation, faint tremor | "I…" (breathy, abandoned), catch-breath, then "I can" rushed, "hear" held and shaking, "you" cracks | "I–I–I" stutter rising in pitch, gasp, "hear" dragged out with heavy shaking, roughness and strain. "you" cracks upward and is **cut off dead**, as if a hand went over his mouth, followed by a trembling breath through the nose |
| **You're scaring me.** | Hesitant hiss on "sc–", small lift on "scaring" | Long hesitant "ssss", crack on "scaring", "me" turns up into a question and goes breathy | An aborted "You're—" and a gasp, then a chattering, stretched hiss, "scaring" with maximum shake and roughness, a choke, and "me" **sinks into vocal fry**, barely voiced, as the voice gives out |
| **Please, please, just answer me!** | Slightly longer second "please", a breath held a beat longer, a breathy lift on "me" | Shaking inhale, the second "please" stretched with a crack, "j–just", "me" fading into breath | Crying and begging: sob-like slow wobble, a **triple hitching inhale**, a long cracking "pleeease" with a rough undertone, a reversed shuddering breath, "j– j– just", "answer" strained, a choke, then "me" rises into a **breathy whimper** that breaks |

**What was deliberately avoided:** pitched-down demon layers, ring modulation, bitcrushing, reverb or echo, and uniform processing. Each tier used its own random seed, tremor rate and formant amount for every line.

**Checks run on every file.** Whisper speech recognition still transcribes all 15 lines correctly, so they stay intelligible and human. Harmonics-to-noise ratio, jitter and shimmer were measured so the panicked versions read as rough and breathy without collapsing into noise. Each file was also scanned for clicks, clipping, format, loudness and true peak.

To regenerate, put 48 kHz WAV decodes of the originals in `src/` and run `python3 _processing_scripts/render.py out`.
