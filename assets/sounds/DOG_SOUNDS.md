# Dog sound assets

All dog sounds live in `assets/sounds/dog/`. They come from two places.

## Real recordings (CC0 1.0 — public domain)

Recorded by **Joseph Sardin** and published on **BigSoundBank** under CC0.
No attribution is required; it is given here as a courtesy. The files were cut
into single sounds, resampled to 22.05 kHz mono and normalised with
`tool/wavlib.js`.

| App file | Source recording | Use |
|---|---|---|
| `bark_1.wav` … `bark_4.wav` | [Small dog barking (0612)](https://bigsoundbank.com/small-dog-barking-s0612.html) | Barks; a random one each time, never twice in a row |
| `yip_1.wav` … `yip_3.wav` | [Small dog barking (0612)](https://bigsoundbank.com/small-dog-barking-s0612.html) | Short yaps (jumps, picking up the ball) |
| `growl.wav` | [Barking of a Spitz (0682)](https://bigsoundbank.com/barking-of-a-spitz-s0682.html) | Playful irritation |
| `howl.wav` | [Dog singing #1 (2450)](https://bigsoundbank.com/dog-singing-1-s2450.html) | **Not currently referenced.** It used to stand in for the whine cue, which is why a small complaint sounded like a full howl; `whine.wav` replaced it. Kept as a candidate long, mournful vocalisation. |
| `pant.wav` | [Dogs Breathing (1547)](https://bigsoundbank.com/dogs-breathing-s1547.html) | Panting loop after running and play |

## Synthesized foley (original, no third-party rights)

Generated from oscillators and filtered noise by `tool/gen_sounds.js`:
`step_1..3`, `happy_huff`, `sniff`, `crunch`, `lap`, `shake`, `yawn`, `thud`,
`sparkle`, `boop`, `snore`, `whine`, `bunny_squeak`, `bunny_step`.

The last three exist because the app was naming sounds nobody had. A sad dog's
`whine` cue played `howl.wav` — a full howl for a small complaint; a rabbit's
squeak was `boop.wav`, the round pop of a UI button; and a rabbit's footstep
was a landing `thud`. Three distinct species were making three wrong sounds in
plain sight, and no build step noticed.

- `whine` — narrow, high and deliberately unsteady: two slow LFOs wander the
  pitch, because the waver is the whole character of the sound.
- `bunny_squeak` — 0.13 s of thin high formants, nothing like a button.
- `bunny_step` — 0.09 s of dry top-end patter carrying no low thump at all,
  because a thump is what landing sounds like, not walking.

`test/sound_assets_test.dart` now pins all three: it reads the mixer's source,
checks every path it can name, verifies each file is real 16-bit PCM rather
than an empty placeholder, and asserts that none of the three is
byte-identical to the file it used to borrow.

## Playback policy

Body loops (panting, snoring), footsteps and one-shots use separate
`audioplayers` instances; one-shots rotate through a pool of three players so
they do not cut each other off. Each one-shot gets a slight random pitch and
is panned to where the dog stands. Footsteps are triggered by the gait itself,
one per paw contact.
