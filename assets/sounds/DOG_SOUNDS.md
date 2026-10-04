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
| `howl.wav` | [Dog singing #1 (2450)](https://bigsoundbank.com/dog-singing-1-s2450.html) | Sadness, longing (the whine cue) |
| `pant.wav` | [Dogs Breathing (1547)](https://bigsoundbank.com/dogs-breathing-s1547.html) | Panting loop after running and play |

## Synthesized foley (original, no third-party rights)

Generated from oscillators and filtered noise by `tool/gen_sounds.js`:
`step_1..3`, `happy_huff`, `sniff`, `crunch`, `lap`, `shake`, `yawn`, `thud`,
`sparkle`, `boop`, `snore`.

## Playback policy

Body loops (panting, snoring), footsteps and one-shots use separate
`audioplayers` instances; one-shots rotate through a pool of three players so
they do not cut each other off. Each one-shot gets a slight random pitch and
is panned to where the dog stands. Footsteps are triggered by the gait itself,
one per paw contact.
