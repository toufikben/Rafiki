# Rafiq - Roadmap and status

**Last updated:** 2026-11-15
**Branch:** `main` at `8a91ffd`
**Code:** 113 Dart files, 25,513 lines in `lib/`; 61 test files, 6,016 lines in `test/`

This document replaces the previous roadmap, which described a 3D scene
pipeline that was retired and marked batches complete that had since
regressed. Statuses here describe the code as it is, verified by CI on the
commit named above.

---

## What the app is

An Android virtual pet built with Flutter. A procedural cartoon puppy, cat or
bunny lives on the phone: it gets hungry, tired, sleepy and happy, remembers
the person, and talks with them by voice in Arabic and English. Everything
runs on the device. There is no server.

The Arabic persona is the product, not a translation layer: the pet speaks in
grammatical gender that matches its own, understands dialect phrasing, and
refuses things a real animal would refuse.

---

## Verified state

Every item below was confirmed by the CI run on `8a91ffd`:

| Gate | Result |
|---|---|
| `flutter analyze` | pass |
| `dart format --set-exit-if-changed` | pass |
| `flutter test` (61 files) | pass |
| Coverage floor (20%) | pass |
| OSV dependency scan | pass |
| Debug APK build | pass |
| Signed release APK + AAB | pass |

---

## Completed

### Core simulation

- **Eight coupled vitals.** Hunger, energy, happiness, cleanliness, affection,
  hydration, stress and sleep debt influence one another. Time integrates in
  15-minute chunks, so one second of a live tick and three days of absence
  follow the same rules.
- **Sleep cycle.** A tired pet sleeps at night, wakes rested, and hunger
  reduces sleep quality rather than preventing it.
- **Bounded catch-up.** Absence is simulated to a 48-hour ceiling: coming back
  after a month does not mean coming back to a starving pet.
- **Refusal.** Feeding a full stomach or playing with an exhausted animal is
  declined, and the refusal feeds the learning profile.

### Rendering and audio

- **Procedural rig.** Skeleton with two-bone IK, fixed feet, walk, trot, run,
  sit, lie, sleep, bow and beg. No 3D assets, no GLB.
- **Species.** Dog, cat and bunny share one engine with different bodies and
  habits.
- **Audio.** CC0 recordings plus synthesized foley, synchronized with walking
  and panned by position.

### Intelligence

- **Local chat.** Streaming token by token, stop without destroying the
  session, session rebuild when the context budget is spent, thinking blocks
  stripped, one generation at a time.
- **Typed actions.** Six things the pet can *do*, chosen by the model through
  native function calling: set a reminder, add a task, log a mood, start a
  breathing session, remember a fact, perform a behaviour. Parsing is strict;
  anything that fails validation falls back to the rule-based parser.
- **Model router.** Picks the model a task deserves without holding two
  sessions at once, which the engine's own documentation warns against.
- **Contextual learning.** Preferences are learned per action, time slot and
  mood, so the pet distinguishes "likes play" from "likes play in the evening
  when excited".
- **Recall.** A scorer that strips Arabic proclitics and the definite article
  before comparing, weights rare words above common ones, and normalizes by
  query length. Finds a line about work whether the person said work or job.
- **Model catalog.** Four models with SHA-256, license and exact size. HTTPS
  only, trusted CDN allowlist, hash verified after download on a background
  isolate.

### Safety

- **Crisis guard.** Fixed rules, never the model, detect self-harm language in
  Modern Standard Arabic and the Maghrebi, Egyptian, Levantine and Gulf
  dialects, with real support lines by country.
- **Reply guard.** Strips reasoning blocks, cuts at sentence boundaries,
  rejects replies in the wrong language, blocks unsafe content on word
  boundaries rather than substrings.
- **Kids mode.** Parent PIN as a salted hash, daily play limit, chat restricted
  to the simple built-in brain, no ads.
- **Release config.** Fails closed: no production identifiers means no ads and
  no purchases.

### Localization

- **539 keys in each of `app_en.arb` and `app_ar.arb`, verified equal.**
- Full RTL, grammatical gender in Arabic, dialect-aware voice commands.

### Engineering

- **Source-encoding guard.** A test that scans every source file for invalid
  UTF-8, BOMs, cp1252 mojibake, soft hyphens inside Arabic words, and a drop
  below a per-file floor of Arabic characters. This exists because an Arabic
  block was silently deleted once and nothing caught it.
- **CI.** Analyze, format, test, coverage floor, dependency scan, APK, signed
  AAB, dog preview renders. Publish steps are idempotent.

---

## Open work

Ordered by value, not by effort.

### High

1. **Crash reporting.** There is none. A crash on a real device is invisible.
   The app depends on a native engine that can kill the process on model load
   failure, and that failure is currently unobservable. Needs an opt-in crash
   provider that sends a stack trace and device model, never conversation
   content.
2. **Integration tests.** `integration_test/` does not exist. Nothing tests the
   app end to end on a device: startup, adoption, feeding, persistence.
3. **Embeddings.** `flutter_gemma_embeddings` is available but unused. Recall
   is lexical; it cannot relate "upset" to "pressure". A small embedding model
   would close that gap. The seam is already in place: `ChatRecall.rank` takes
   a candidate list, so an embedding-backed scorer replaces the ranking without
   touching callers.
4. **Evaluation harness.** No golden set. Every prompt change is a gamble.
   Needs 60 Arabic and 40 English cases with acceptance criteria, scored in CI.

### Medium

5. **Speculative generation.** The machinery exists for jokes only
   (`prepareAiJoke` with an interval). Generalize it: a background queue that
   produces three idle remarks and a greeting ahead of time, guarded by battery
   level and thermal state.
6. **Weekly memory summary.** The model compresses a week of conversation into
   a paragraph, which becomes the pet's long-term character. This is what makes
   "it remembers you" true over months rather than days.
7. **Accessibility.** Eight `Semantics` calls exist and the drawn pet now has a
   label, but the HUD and stat rings need a TalkBack pass on a device.

### Later

8. **Isar to Drift.** Isar 3.1.0+1 is unmaintained upstream; the project
   already carries a `third_party` override. Every Flutter upgrade risks the
   build.
9. **Split `home_screen.dart`.** 2,600 lines, twelve responsibilities. Every
   change risks all of them. The interface pass removed four icons from it;
   the file did not shrink.
10. **Play compliance pack.** `USE_FULL_SCREEN_INTENT`, `PACKAGE_USAGE_STATS`
    and `FOREGROUND_SERVICE_SPECIAL_USE` are restricted permissions that need
    an explicit declaration with a video per permission.
11. **Play Asset Delivery** for models. A 700 MB model inside the APK is an
    install refusal.

---

## Measurement

Nothing here is managed without a number.

| Metric | Now | Target |
|---|---|---|
| Test files | 61 | 75 |
| Line coverage | ~20% | 45% |
| `LocalChatService` tests | 0 | 15 |
| Crashes visible | 0% | 100% |
| Golden eval cases | 0 | 100 |
| First token, 1.2B on CPU | unmeasured | under 1.2 s |
| Model load success rate | unmeasured | over 92% |

---

## Known defects

- **`home_screen.dart` is 2,600 lines.** Functional, but every edit carries
  risk.
- **`shouldRepaint` returns true always** in `dog_painter.dart`. Acceptable
  with the ticker architecture, but undocumented.
- **The floating pet reads a snapshot file**, not the database. A second
  process touching the same Isar store would be a bug; the snapshot avoids it
  by design.
- **`PetState.clone()` copies 37 fields by hand.** A test now pins the field
  list, so an omission fails the build rather than losing state silently.
