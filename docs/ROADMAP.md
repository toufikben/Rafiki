# Rafiq - Roadmap and status

**Last updated:** 2026-12-05
**Branch:** `main` at `5666ffa`
**Code:** 221 Dart files, 80,460 lines in `lib/`; 174 test files, 30,596 lines
in `test/`, plus one device integration test in `integration_test/`

The numbers above are counted from the tree, not remembered. The previous
header said "113 Dart files, 25,513 lines; 61 test files, 6,016 lines" against
`8a91ffd`, which was three months and roughly 55,000 lines of `lib/` out of
date, and it made the measurement table below read as if nothing had been
built.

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

Every item below was confirmed by CI on the commit this file names at the top,
and by the tests named beside it:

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

1. **Crash reporting leaves the device.** Local recording is done and wired:
   `lib/core/utils/crash_guard.dart` installs `PlatformDispatcher.onError` from
   both `main` entry points, writes `last_async_error.txt`, and the diagnostics
   screen shows the whole report before the person copies it. What is still
   missing is the case where the phone is gone: an opt-in remote sink that can
   receive a stack trace and device model, never conversation content, for the
   native engine kill that leaves nothing on disk.
2. **Integration tests are one test deep.** `integration_test/app_boot_test.dart`
   exists and runs the real app through the real plugins, which closes the
   "plugin not registered on a real build" hole. It covers boot only. Adoption,
   feeding, persistence across a cold start, and the kids-mode gate are still
   untested end to end.
3. **Embeddings ship, and are inert until a model is installed.**
   `lib/ai/embedding_runtime.dart` is bound in `main` and
   `SemanticMemory` merges its hits with the word scorer's through
   `HybridRecall`; `test/semantic_memory_test.dart` pins the index, the
   persistence and the quantisation floor against a fake engine. The remaining
   gap is not code: `EmbeddingGemma-300M` is gated on Hugging Face, so no
   shipped build has a vector to compute and recall is still word-based on
   every install.
4. **The evaluation harness is a gate now, not a file.** `test/eval/` carries
   164 cases, `tool/eval.dart` runs them, `tool/eval_baseline.json` records
   the acceptance threshold, and CI fails when the total drops below it
   (step "Golden-set eval gate", added 2026-12-05). Verified locally:
   164/164 across all nine stages. What remains is the set itself: 164 cases
   cannot cover every prompt surface, so a regression outside it is still
   invisible — the fix is more cases, not more wiring.

### Medium

5. **Speculative generation is wired, for one shape only.** `chat_screen.dart`
   builds a `SpeculativeReply` before asking the model and shows it if the model
   stays silent past its patience window, so the case it was designed for — the
   person waits and hears nothing — is covered. What is not: pre-generating
   three idle remarks and a greeting during idle time. That needs a battery and
   thermal gate this app does not read yet.
6. **Weekly memory summary: deliberately not built this way.** `lib/ai/weekly_memory.dart`
   ships a weekly summary, but as arithmetic over `MemoryFact` records rather
   than a model-written paragraph, and the file argues the case: a model
   rewriting a fact can quietly change it ("exam on Tuesday" → "a big test
   soon" → "something scary at school"), and a pet who remembers the wrong thing
   is worse than one who remembers less. The open question is whether a
   *model-written* paragraph is needed at all. Read that file before reopening
   this.
7. **Accessibility.** Eight `Semantics` calls exist and the drawn pet now has a
   label, but the HUD and stat rings need a TalkBack pass on a device. This one
   cannot be closed from code alone — see the device checklist.

### Later

8. **Isar to Drift.** Isar 3.1.0+1 is unmaintained upstream; the project
   already carries a `third_party` override. Every Flutter upgrade risks the
   build.
9. **Split `home_screen.dart`.** 2,537 lines, twelve responsibilities. Every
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
| Test files | 174 | 75 (passed) |
| Test cases | 2,111 | — |
| Line coverage | **47.5%** (CI, run `47458756167` on `e3c98c3`) | 45% (passed) |
| `LocalChatService` tests | 36 | 15 (passed) |
| Golden eval cases | 164 | 100 (passed) |
| Crashes recorded on the device | yes, local file only | 100% (needs a remote sink) |
| First token, 1.2B on CPU | unmeasured | under 1.2 s |
| Model load success rate | unmeasured | over 92% |

Four of these crossed their target and the table was never updated, which is
worse than a low number: it told a reader the project had 20% coverage and no
evaluation cases while CI was printing 47.5% and 164 cases sat in `test/eval/`.
The coverage figure is the one the CI gate itself printed; the floor in
`.github/workflows/flutter-build.yml` is still 20, so it now lags the truth by
27 points and should be raised deliberately — not to 47.5, which would make the
gate a ratchet on someone else's bad week, but to 45, the level the code has
already held.

---

## Known defects

- **`home_screen.dart` is 2,537 lines.** Functional, but every edit carries
  risk.
- **`shouldRepaint` returns true always** in `dog_painter.dart`. Acceptable
  with the ticker architecture, but undocumented.
- **The floating pet reads a snapshot file**, not the database. A second
  process touching the same Isar store would be a bug; the snapshot avoids it
  by design.
- **`PetState.clone()` copies 37 fields by hand.** A test now pins the field
  list, so an omission fails the build rather than losing state silently.
