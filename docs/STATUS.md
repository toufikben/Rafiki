# Status — the one-number ledger

**Baseline:** `main` at `5666ffa` (2026-12-05); CI green on `e3c98c3`, the last
commit that reached CI.
**Rule:** this is the only document allowed to state a percentage, and every
number in it names the items that make it up.

Every count below was re-taken from the tree on 2026-12-05, because the
previous baseline (`8a91ffd`) was three months old and three of its numbers were
wrong in the direction that understated the work: test cases said 842 against
2,111, ARB keys said 539 against 1,042, and coverage said ~20% against the
47.5% the CI gate itself printed.

The previous figure — "29 items, ~55%" — appears in no file, in no commit, and
in no branch. Its own stages sum to 36 and its "done" list to 17. It is replaced
here rather than corrected, because a number with no ledger behind it cannot be
audited.

---

## How to read this

| Mark | Meaning |
|---|---|
| **DONE** | Merged, with a test or artefact that would fail if it regressed |
| **PARTIAL** | Works on the main path, has a named gap |
| **OPEN** | Not started |
| **BLOCKED** | Cannot start until a named thing exists |

An item with no evidence line is not DONE, whatever the code looks like.

---

## 1. Foundation — 12 items, 12 DONE

| # | Item | Evidence |
|---|---|---|
| F-01 | Flutter/Android project, Riverpod, Isar persistence | `lib/main.dart`, `lib/providers/` |
| F-02 | Onboarding, home, settings, evolution | `lib/features/` |
| F-03 | Eight coupled vitals with bounded catch-up | `test/vitals*`, 48-hour ceiling in `pet_state.dart` |
| F-04 | Sleep cycle and refusal behaviour | `BehaviorEngine`, refusal feeds learning |
| F-05 | Procedural 2D rig: dog, cat, bunny | `lib/render/`, `test/pet_2d_*` |
| F-06 | Audio: CC0 recordings + synthesized foley | `assets/sounds/`, `SOURCES.md` |
| F-07 | Local chat, streaming, stop, session rebuild | `lib/ai/local_chat_service.dart` |
| F-08 | Typed actions through native function calling | `lib/ai/pet_action.dart`, 25 tests |
| F-09 | Crisis guard, fixed rules, dialect coverage | `lib/wellbeing/crisis_guard.dart`, 751 Arabic chars |
| F-10 | Kids mode: PIN hash, daily limit, no ads | `settings_screen.dart`, guard in `chat_screen.dart:191` |
| F-11 | Model catalog with SHA-256 + HTTPS-only install | `recommended_models.dart`, `model_install_preflight.dart:163` |
| F-12 | Release signing, fail-closed config | `android/app/build.gradle:15-21,59-68` |

## 2. Arabic and localisation — 6 items, 6 DONE

| # | Item | Evidence |
|---|---|---|
| L-01 | 1,042 keys in each catalogue, equal | `test/source_encoding_test.dart` asserts the set equality; counted from the ARB JSON on 2026-12-05 |
| L-02 | Full RTL, grammatical gender in Arabic | `app_locale.dart`, ARB `select` arms |
| L-03 | Dialect-aware voice commands | `lib/engine/voice_commands.dart` |
| L-04 | Every placeholder survives translation | `source_encoding_test.dart`, new |
| L-05 | No empty Arabic string | `source_encoding_test.dart` |
| L-06 | Encoding guard covers lib, test, tool, docs, `.github`, assets, res, integration_test | `test/source_encoding_test.dart`, 280 files scanned |

## 3. Engineering discipline — 8 items, 7 DONE, 1 PARTIAL

| # | Item | Status | Evidence |
|---|---|---|---|
| E-01 | `flutter analyze` clean | DONE | CI |
| E-02 | 2,111 test cases across 174 files | DONE | `test/`, counted 2026-12-05; CI green on `e3c98c3` |
| E-03 | Coverage floor gate | DONE | CI `Coverage gate` step; measured **47.5%** against a floor of 20 (run `47458756167`) — the floor is stale and should be raised to 45 |
| E-04 | OSV dependency scan | DONE | CI |
| E-05 | Pre-commit encoding hook | **DONE (new)** | `.githooks/pre-commit`, proven to refuse a damaged commit |
| E-06 | CI encoding gate ahead of generation | **DONE (new)** | `.github/workflows/flutter-build.yml:40` |
| E-07 | LF normalisation across checkouts | **DONE (new)** | `.gitattributes` |
| E-08 | `dart format` is a hard gate | **DONE** | CI, `continue-on-error` removed after a one-off format of 156 files |

## 4. Truth of the documents — 7 items, 7 DONE

| # | Item | Evidence |
|---|---|---|
| D-01 | Dead branch archived as a patch, branch deleted | `docs/archive/branch-fix-batch1-safety-and-hygiene.patch` (465 KB, 21 commits) |
| D-02 | `.ai-team/` archived with a header | `docs/archive/ai-team/ARCHIVED.md` |
| D-03 | Root `ROADMAP.md` archived with a header | `docs/archive/ROADMAP-2025.ARCHIVED.md` |
| D-04 | Batch reports archived with a header | `docs/archive/batches/ARCHIVED.md` |
| D-05 | `docs/archive/` exists, links resolve | `docs/README.md` |
| D-06 | The four good docs are committed | this commit |
| D-07 | All repo links point at live paths | `README.md`, `CHANGELOG.md` |

## 5. Defects - 10 items, 8 DONE, 2 OPEN

Every one is confirmed by reading code. No item here is speculative.

| # | Defect | Severity | Anchor |
|---|---|---|---|
| B-01 | ~~Two inferences per chat message~~ | **DONE** | tool menu now rides on the conversation session; `detectAction` deleted; `inferenceCount == 20` test |
| B-02 | ~~Premium has two sources of truth~~ | **DONE** | `PurchaseService.isPremium` is the only authority; `EntitlementStore` caches for 31 days offline |
| B-03 | ~~Encoding guard blind spot~~ | **DONE** | guard widened; the four `.yml` sites are clean |
| B-04 | ~~Router policy is dead code~~ | **DONE** | `classifyMessage`/`languageFor` now route the chat path; `worthSwapping` is a band rule |
| B-05 | ~~`LocalChatService` has zero direct tests~~ | **DONE** | `ChatEngine` seam + `test/local_chat_service_test.dart`, 31 cases |
| B-06 | ~~No golden eval set; every prompt change is unmeasured~~ | **DONE** | `test/eval/golden_set.dart` (164 cases, 9 stages), `tool/eval.dart` gate, proven to refuse |
| B-07 | ~~No `integration_test/`; nothing tests startup->adopt->feed->persist on a device~~ | **DONE** | The real blocker was never the device: `build_runner` failed on every run because `isar_generator` (pinned to `analyzer <6.0.0`) cannot parse `extension type`, so the generate step died before any compile and **CI had never built this app**. Fixed by `build.yaml` scoping the builder to the two files that carry Isar collections. CI went green (3/3 jobs) for the first time; its debug APK was installed on the RMX3910 and driven by hand: cold launch, feed (95%→100%, +5 XP), correct `SleepCycle` sleep at 06:04. No `FATAL`, no `SIGSEGV`, no `LateInitializationError` |
| B-08 | ~~No crash reporting; a native engine fault is invisible~~ | **DONE** | `lib/core/utils/crash_guard.dart` (`PlatformDispatcher.onError`, returns `true` so the isolate survives), 6 tests, shown in diagnostics |
| B-09 | Catalog has 4 entries; no specialist tier (intent, embeddings, speech, small VL) | P3 | `recommended_models.dart` |
| B-10 | Backend is a CPU/GPU boolean; NPU exists in the runtime and is unused | P3 | `flutter_gemma_chat_engine.dart` |

## 6. Intelligence - 8 items, 6 DONE, 2 OPEN

| # | Item | Status |
|---|---|---|
| I-01 | Streaming chat with reply guard | DONE |
| I-02 | Lexical recall handling Arabic proclitics | DONE — `test/recall_scorer_test.dart` (35 cases) now pins the tokenizer, the bounded fuzzy matcher and the ranking; it caught a real defect: the tokenizer stripped a single-letter clitic at two survivors, so `كتاب` became `تاب` |
| I-03 | Contextual learning per action, time slot, mood | DONE |
| I-04 | Single-inference chat path | DONE |
| I-05 | Semantic recall | **PARTIAL** | `root_scorer.dart`: Arabic root morphology, offline, 19 tests. `embedding_runtime.dart` + `SemanticMemory` + `HybridRecall` are wired and tested against a fake engine, but no shipped build has an embedding model installed, so on every real install recall is still word-based; synonyms with different roots still miss |
| I-06 | Intent gate on a specialist model | **DONE** | `intent_gate.dart` + `ai_service.dart`: refusal and stored facts answered before any model load; 21 tests, 7 driving `chatStream` with no model installed |
| I-07 | **Weekly memory compaction** | **DONE** | `memory_compactor.dart` + `ChatMemory.compactIfDue`, 19 tests |
| I-08 | **Fast path: greetings answered at zero inference** | **DONE** |

## 7. Open work inherited from ROADMAP - 11 items, 4 DONE, 1 PARTIAL, 6 OPEN

| # | Item | Status | Priority |
|---|---|---|---|
| O-01 | Crash reporting (opt-in, no conversation content) | **DONE** (= B-08) | High |
| O-02 | Integration tests on a device | **DONE** (= B-07) | High |
| O-03 | Embeddings for recall | PARTIAL (= I-05) - root morphology shipped; neural embeddings not | High |
| O-04 | Evaluation harness, 60 ar + 40 en | **DONE** (= B-06) | High |
| O-05 | Speculative generation | **DONE** - `speculative_reply.dart`: prepare the local hedge once per turn, 7 tests; wired into `chat_screen.dart:437` (`_hedge.begin`, 900 ms, `_hedgeTimer`), 4 more tests in `hedge_wiring_test.dart`. Never fires in kids mode | Medium |
| O-06 | Weekly memory summary | **DONE** - `weekly_memory.dart`: deterministic 7-day paragraph from stored facts, in the prompt and the chat memory sheet, 11 tests. No model writes the child's history | Medium |
| O-07 | Accessibility pass on HUD and stat rings | **PARTIAL** - Semantics labels in `pet_status_hud.dart:34,42` and `home_screen.dart:2352`; no screen-reader pass on the device | Medium |
| O-08 | Isar → Drift (Isar 3.1.0+1 is unmaintained) | OPEN | Later |
| O-09 | Split `home_screen.dart` | PARTIAL - 2,646 → 2,537 lines; care bar, vitals header and toast extracted; 16 source-reading tests kept green | Later |
| O-10 | Play compliance pack for restricted permissions | **DONE** - `docs/PLAY_COMPLIANCE.md`; evidence pack only, no store submission yet | Later |
| O-11 | Play Asset Delivery for models | OPEN | Later |

## 8. New work this plan adds - 15 items, 12 DONE, 1 PARTIAL, 2 OPEN

The innovation catalogue. Each gets a row here when it starts.

| # | Feature | Status | Evidence |
|---|---|---|---|
| N-01 | **The Noticing** - the pet speaks first | **DONE** | `remark_ticker.dart` |
| N-02 | **The Dream** — morning dream from yesterday | **DONE** | `dream_service.dart` |
| N-03 | The Tell — micro-expression leakage | **DONE** | `pet_emotion.dart:459-513`, 400 ms, rate-limited |
| N-04 | Shared diary — the pet's version of your day | **DONE** | `lib/diary/`, `features/diary/` |
| N-05 | Roommate — YAMNet hears the world | OPEN | 4 MB model not added |
| N-06 | Confidant - tone of voice, no transcript | **DONE** | `voice_tone.dart` + `voice_service.dart`: loudness/pace only, no transcript stored or inspected; 13 tests. Only effect is pet reply pace |
| N-07 | Growing Up - months-long visible change | **DONE** | fifth Elder stage at 180 days + `GrowingUpScreen` timeline in More > Play; 10 logic + 3 widget tests |
| N-08 | The Walk — steps as a shared journey | **DONE** | `steps_service.dart`, `habits_store.stepsPerWalk` |
| N-09 | The Letter - 30-day letters, sealed replies | **DONE** | `letter_writer.dart` + `letter_store.dart` + `LettersScreen` in More > Play; 14 logic + 3 widget tests, written from quoted facts only |
| N-10 | Life Archive — one 768-d space for text, image, audio | OPEN | no code |
| N-11 | Playtime - three small games | **DONE** | fetch, chat riddles and `memory_pairs.dart` + screen, reachable from More > Play; 17 tests. No timer, no score, no losing state |
| N-12 | Neighbourhood — QR pet cards, no server | **DONE** | `social/friend_card.dart`, `social/qr_view.dart`, `PlayDateHub` |
| N-13 | Show and Tell — camera, in character | **DONE** | `026d837`: on-device photo, six-word pick, no vision model, no upload; screen in More > Play |
| N-14 | Real Voice — VAD + ASR + speech TTS | **PARTIAL** | `55243ed` VAD from level stream + 31-language Supertonic-3 (`speakIn`, settings picker, 42 tests); Piper deliberately replaced by Supertonic-3. Natural voice audio not yet heard on device |
| N-15 | **The first-run cards** — four static cards naming what the app can do, shown once, skippable, re-openable from settings | **DONE** | `lib/features/onboarding/intro_screen.dart`, `test/intro_screen_test.dart` (4 tests). Was recorded OPEN here while the session table below already listed it DONE; this row was the stale one |

### N-15 — recorded here, built last

Requested explicitly, and placed last on purpose. The reason is in
`AUTISM.md` `AT-18`: a card that describes a feature which does not exist is a
promise the app breaks on the second screen. Every card must name something the
user can reach in two taps, so the cards are written against the finished
feature set rather than against the plan.

Constraints, so this does not become the screen it is meant to replace:

- Static cards, one tap forward, one tap to leave. No carousel animation, no
  parallax, no bouncing arrow.
- Literal wording, per `AT-14`. No "welcome to your new best friend", no
  exclamation, no promise of a relationship.
- Not a sign-up flow, not a permissions wall, not a "personalise your
  experience" quiz, and never a place to sell premium.

---

## The arithmetic

Counted once, section by section. Four items in the inherited list are the same
work as a defect and are **not** counted twice: O-01 = B-08, O-02 = B-07,
O-03 = I-05, O-04 = B-06.

| Section | Items | DONE | Note |
|---|---|---|---|
| Foundation | 12 | 12 | |
| Localisation | 6 | 6 | |
| Engineering | 8 | 8 | |
| Documents | 7 | 7 | |
| Defects | 10 | 8 | B-01…B-08; B-09 and B-10 are P3 and open |
| Intelligence | 8 | 7 | I-01…I-04, I-06…I-08 |
| New work | 15 | 12 | N-01…N-04, N-06…N-09, N-11…N-13, N-15; N-14 partial |
| Inherited, unique | 7 | 2 | O-05 **DONE** (wired into `chat_screen.dart`), O-06 DONE, O-10 DONE; O-07 partial, O-08 open, O-09 partial, O-11 open. O-01…O-04 alias B-08/B-07/I-05/B-06 and are not counted twice |
| **Total** | **73** | **62** | |

**62 of 73 = 84.9%.** Four items are PARTIAL and are not counted as DONE:
I-05 (root morphology, no neural embeddings), O-07 (no on-device screen-reader
pass), O-09 (2,306-line screen), N-14 (voice audio not yet heard on device).
`E-08` is now a real CI gate.

### Two row errors that cancelled out

Both of these were wrong in the table above, and **the total was still right**,
because they erred in opposite directions by the same amount. Worth writing down
rather than quietly fixing: a compensating pair is exactly the kind of mistake
that survives every future check of the bottom line.

- **New work said 13 DONE and named 12.** `N-01…N-04` (4), `N-06…N-09` (4),
  `N-11…N-13` (3), `N-15` (1) is 12. There is no thirteenth; `N-05`, `N-10` are
  open and `N-14` is partial. Corrected to **12**.
- **Inherited said 7 items and named 6, with 1 DONE.** The seventh is `O-06`
  (weekly memory summary), which was missing from the row entirely — it is DONE
  and its evidence is `weekly_memory.dart` plus 11 tests. And `O-05` moved to
  **DONE** when the hedge was wired (`chat_screen.dart:437` calls
  `_hedge.begin`, `test/hedge_wiring_test.dart`). So the row is **7 items, 2
  DONE**.

13 + 1 = 14 and 12 + 2 = 14, which is why the 62 never moved. The section counts
in the left column sum to 73 independently and are unchanged.

Two corrections to the *previous* figure of 61:

- **`N-15` was counted OPEN while the session table below recorded it DONE.**
  The row was stale; `intro_screen.dart` and its four tests have been in the
  tree since `89014fd`.
- **`O-10` was counted in the total but the inherited row claimed one DONE
  without saying which.** Now named, alongside `O-05` and `O-06`.

Committed and pushed to `origin/main` is the same **62 of 73 (84.9%)**: every
item counted above is in a pushed commit, so there is no gap between what is
written here and what a fresh clone would contain.

That is the honest number. It counts work against code that was actually read,
not against what the plans claim.

## The interface pass - separate from the 73

The 73 counts features. It said nothing about whether a person can find them,
and on the device they could not: five unlabelled icons in the home app bar,
every calm tool behind "My day" and a modal sheet taller than the phone, and
settings reachable only from an icon. This pass changes the shape, not the
feature count.

- Five destinations with words: Home, Talk, Calm, My day, More. Each tab is
  built on first visit and kept alive afterwards, with tickers stopped while
  offstage, so a half-written message survives a trip to another tab.
- Calm is a place, not a sheet: the same tools, one tap, a fixed order, 68 dp
  rows, no animation and no question to answer.
- The home app bar lost four icons; the pet's name has its width back.
- One theme (`lib/core/theme/app_theme.dart`): spacing, radius, button height,
  card shape and navigation bar height are decided once.
- Back on a tab returns to the pet before it leaves the app.
- "More" gates settings behind the parent PIN when kids mode is on.

Evidence: `test/design_system_test.dart`, `test/screen_reachability_test.dart`,
`test/shell_tab_test.dart`. CI green on run `46172698819`. Device pass:
the release APK was installed on the Realme RMX3910 and launched, but another
inspector held the phone before the shell could be driven, so the five tabs
are verified by widget tests and **not** yet by on-device screenshots.

## The animal, render and behaviour plan - separate from the 73

`docs/ANIMALS.md` is a 136-item catalogue, approved and started. It is **not**
part of the 73 above and does not move that percentage: the 73 measures the
original feature ledger, the animal plan measures craft. Mixing them would make
both numbers meaningless.

Wave 1 was eight items chosen because they were existing defects. Four of them
turned out to be false when read properly, which is the most useful result of
the wave:

| Item | Outcome |
|---|---|
| `AU-01` `whine.wav` missing | **DONE** — file generated; cue no longer borrows the howl |
| `AU-03` rabbit squeak was `boop.wav` | **DONE** — `bunny_squeak.wav`, thin high formants |
| `AU-04` rabbit step was `thud.wav` | **DONE** — `bunny_step.wav`, dry top-end, no low content |
| `GR-13` shadow opacity fell with height | **DONE (partial)** — 8 prebuilt gradients, height picks one |
| `WD-01` "no floor" | **FALSE** — `_FloorPainter` already draws wall, window, floor |
| `GR-07` "no whiskers" | **FALSE** — drawn on cat and rabbit |
| `GR-04` "ears not in the skeleton" | **FALSE** — springs and impulses present |
| `MO-01` "`catTrot` anatomically wrong" | **FALSE, and my error** — cats do trot; the phases are the diagonal pairs |

Wave 1 is therefore **4 of 8 real**, 4 recorded as false rather than quietly
deleted. 842 tests pass, including a new assertion that no cue is
byte-identical to the recording it used to borrow.

**Wave 2 — 35 of 35 done.** `BH-03` (`SpeciesProfile`), `BH-01`/`BH-02`
(personality reaches cat and rabbit; 15 real combinations from one repertoire
times one temperament table, not 15 hand-written tables), `BH-04`/`BH-05`
(petting and boredom clocks), `BH-06` (`SleepCycle`), all twelve cat behaviours,
all nine dog behaviours, all eight rabbit behaviours.

**Wave 3 — 10 of 10 done.** The face went from five channels to nine (ear angle,
ear spread, pupil, whisker); seven emotions became twelve; two feelings can now
resolve into one face; a mood moves through inertia instead of snapping; a true
feeling leaks for 400 ms before the composed one lands; hunger lifts the head and
sends the eyes searching; a bad day is still faintly on the face the next
morning.

Three things the waves changed that were not in the plan:

- **`BH-06` corrected the plan's own numbers.** It claimed a dog sleeps four to
  six hours and a rabbit eight. A real dog rests far more, and a real rabbit
  never reaches deep sleep because it is prey — hence a rabbit `depth` of 0.8.
  The numbers came from biology, not from the document.
- **`PetState.species` was `late`,** so any pet constructed before onboarding
  finished threw on its first simulation tick. Every reader already fell back to
  a dog, so the field now says so instead of exploding.
- **`EX-05` caught a bug in its own design.** `energy ?? 1` and `fullness ?? 1`
  read "unknown" as "perfectly full", which made every pet in the app
  permanently `content` and the `calm` face unreachable. Three older tests
  failed and were right. Unknown is not a value.

**Wave 6 — 9 of 9 done** (the sensor half; the world and audio halves are
below). The phone's senses reached the body instead of the
mouth. `BH-36` a late-hour yawn that also lies the animal down, `BH-37` the low
edge of a tilt is inspected rather than merely run to, `BH-38` music reaches the
species' own display (cat kneads, dog wags from the hips, rabbit digs) half the
time, `BH-39` three turns before lying near the charger's warmth, `BH-40`
settling where the light is, `BH-41` looking at the light source on wake, `BH-42`
a double tap answered by state instead of by rotation, `BH-43` the animal asks
to play unprompted, `BH-44` verified rather than assumed (`behavior_engine.dart`
really does read `behaviorBonus`).

Two of these were re-framed rather than built as written, and both re-framings
are recorded in `ANIMALS.md` next to the item:

- **`BH-36` could not be built.** Contagious yawning needs a camera. What ships
  is a yawn at the hours when a person opening their phone is tired — the honest
  half of the idea, labelled as such in the code.
- **`BH-43` was the whole design inverted.** Every route into play in this app
  started with the player: a button, a ball, a tap. An animal that only plays
  when invited is a toy. It now asks — and a rabbit does not, because a prey
  animal does not solicit attention from something it cannot read.

18 tests in `test/world_wave6_test.dart`; 198 across the full behaviour set.

**Wave 4 — the silhouette and the proportions.** Read item by item before writing
any code, and **ten of the twenty-four were already built** — the plan was wrong,
not the code. `GR-03` (`SpeciesProportions` per species), `MO-02` (`stalk` with
crouch and front-paws-first pounce), `MO-05` (`flop`), `MO-06` (`SlowBlink`),
`MO-11` (`greetsWithTailUp`), `MO-13` (`stretchArch` −0.62 for a cat), `MO-14`
(the near hind leg reaching the ear at 26 Hz), `MO-16` (`BlinkSchedule`), `MO-21`
(hop phases `[0.0, 0.42, 0.04, 0.46]`), `MO-22` (`_turn` at stiffness 90). Those
ten are recorded in `ANIMALS.md` as false, not deleted.

The ten that were genuinely missing, and what makes each of them more than an
effect:

- **`GR-02` age proportions.** A puppy is not a small dog. Legs, head and torso
  grow on three different curves, and a single scale factor produces a miniature
  adult — the most recognisable thing about bad animal art. `PostureTargets` is
  re-measured too, because short legs with adult hips leave the animal floating
  above the floor.
- **`MO-17` gaze.** `headTurn` was a 0..1 blend between profile and front view,
  so it could say "looking at the viewer" but **never "looking left"**. A pet
  asked to watch a finger at its side kept facing forward. A signed `headYaw`
  channel with its own spring fixes it.
- **`MO-09` tail puff** is cats only — the arrector pili muscles in a cat's tail
  are the only ones strong enough. A dog's hackles are on its shoulders.
- **`MO-12` dream twitch** is a separate channel from `twitch`, which is the
  rabbit's nose in waking hours. Reusing it would have made every sleeping rabbit
  twitch its nose and every sleeping dog lie perfectly still.
- **`MO-03` zoomies** is never in the idle repertoire: it is an overflow of
  energy, not a habit, and a zoomie on a timer is a tic.
- **`MO-20` skid** reads the *change* in speed, because the same reading means
  running or stopping depending only on what came before it.
- **`MO-19`** was re-framed: there is no raised furniture in the scene, so the
  only meaning left is that getting onto the cushion is a hop, not a slide.
- `MO-07` (tail-tip flick, alternating, two segments only), `MO-15` (breath rate
  from energy, absent ≠ exhausted), `MO-18` (tilt amplitude by cause, not by a
  constant) closed the four partial items.

**53 new tests** — 16 in `test/proportions_test.dart`, 37 in
`test/motion_wave4_test.dart`. Fourteen of the 32 items across Waves 1 and 4 were
false. The plan is read as a direction; the code is read as the truth.

**Wave 5 — fur, light and detail.** Different from Waves 1 and 4: only **three of
the twelve** were already built (`GR-05` tail segments, `GR-06` paw pads,
`GR-18` catchlights). The other nine were real.

- **`GR-12` age is a second clock, not a second use of growth.** Growth stops at
  adulthood — a four-year-old dog is the same size as a two-year-old one — but
  life does not. Wiring age to growth would have made every adult pet young
  forever and no pet would ever grey. The muzzle greys and the coat desaturates
  on a squared curve that starts at a third of a life, so middle age is only
  lightly touched.
- **`GR-16` line weight by depth.** A line the same weight on the far leg as the
  near one flattens the animal into a diagram. Thinning it where the form
  recedes does more for depth than any amount of shading.
- **`GR-17` the fringe is per coat, not per species.** A long coat *breaks* the
  silhouette rather than softening it, and a fringe on a short coat reads as
  dirt — so the flag lives on the coat.
- **`GR-18` tapetum.** Green in a cat, red in a rabbit, blue-white in a dog, and
  only when the pupil is wide: it is light returning the way it came, which is
  why it cannot show through a slit.
- **`GR-10`/`GR-11`** four "where the white is" marks, offered to all three
  species because they name shared anatomy. A sock *replaces* the paw colour
  rather than tinting it — a translucent sock picks up the coat and reads as
  dirty feet.
- `GR-08` eye rings, `GR-14` specular, `GR-15` occlusion, `GR-09` tortoiseshell
  and tuxedo for cats, agouti and chinchilla for rabbits.

**27 new tests** in `test/fur_wave5_test.dart`. Four of them are reachability
tests added *with* the work rather than after it: they read `home_screen.dart`
and `dog_stage.dart` as text and fail if `age` or `night` never reaches the
painter. That is the Wave 4 lesson applied before the fact.

**Then the tests went green and the work was still not done.** Four of the new
methods — `zoomies`, `flickTail`, `wonderAboutSomething`, `glanceAtSomething` —
were reachable from a test and from **nowhere in the app**. Forty-one passing
tests over four behaviours no user could trigger. A method is not a feature until
something calls it:

- `flickTail` fires on the over-touch moment for species that do not nip. A cat
  puts a soft mouth on your hand; a dog has no nip to give, so the tail tip goes
  once — the smallest complaint available to an animal with no other vocabulary.
- `wonderAboutSomething` fires on a shake, the loudest and least explicable thing
  a phone does. Full head cant, because the question is large.
- `glanceAtSomething` fires on a low battery: a sound the animal has heard before
  gets the small tilt.
- `zoomies` fires on the *transition* into play, detected as a change so it fires
  once rather than every frame the engine keeps choosing play.

Four reachability tests were added, one of which reads `home_screen.dart` as text
and fails if any of these is defined but never called. That is the general form of
the bug, so the next wave cannot repeat it.

**And then CI found the bug the 27 tests could not.** The tests were green, the
analyzer was clean, and the app crashed on its first real frame. `_agedCoat` — the
getter `GR-12` added — read `coat`, and `coat` returns `_agedCoat`. Infinite
recursion, `StackOverflowError`, in the two CI steps that actually paint
(`Render dog previews` and `Test`). Nothing in the value-level suite touches a
`Canvas`, so nothing failed. Two fixes, both permanent:

- `_agedCoat` reads `look.coat` — the coat as stored, not as aged. Age is a
  transformation *of* a coat, so it must not be able to ask for its own output.
- Three paint tests that run a `PictureRecorder` and a real `Canvas` over the new
  drawing: an old pet, a young pet, and a fluffy marked bunny. A painter nobody
  paints is a painter nobody has tested.

`test/fur_wave5_test.dart` is **30 tests**, not 27. The Wave 4 lesson ("a static
value assertion passes over dead code") had a second half nobody had written down:
**a static value assertion also passes over code that throws when it is used.**


## Wave 6 — the world, and the voices

The plan lists 24 items for this wave: senses, the visible world, and sound. All
24 are now built.

**The senses** (`BH-36`–`BH-44`) came first, because the visible world needs a
body that moves through it.

**The world:**

- **`WD-02` footprints.** The floor keeps the last fourteen paw prints and fades
  them on an eased curve — crisp for most of their eleven seconds, then gone. A
  linear fade looks like a dissolve; dust settling over a track does not. The
  spacing is one print per *stride*, not per frame: a print every frame is a
  smear, and a floor that fills while the animal stands still is not a track.
- **`WD-03` dust.** Running throws dust, but only above a real ground speed
  (150) and only once per completed stride, with the two hind feet alternating.
  Emitting per frame produced a permanent cloud behind the animal; the gait
  phase already knows when a foot lands, so the dust rides that. Landing dust is
  a separate sideways ring, and only above an impact speed of 260 — a gentle
  set-down is placed, not dropped.
- **`WD-04` the warm patch.** Where the body last lay, drawn as an oval (a round
  patch reads as a puddle), outliving the prints by minutes rather than seconds,
  drifting slightly while it cools. It survives the animal getting up, because
  the entire point is that you can tell the pet was here after it left.
- **`WD-05` room light.** Pure arithmetic on hour and minute — no sensor. The
  sun climbs, the patch of light it throws through the window crosses the floor
  and goes out. The patch is drawn as a **parallelogram**, not an ellipse: a
  window projection has corners, and an ellipse reads as a spotlight.
- **`WD-06` rain on the window.** Manual only. No network, no barometer — a pet
  app that lies about the weather is worse than a quiet one. The drops are
  derived from an index and the seconds, so they are reproducible and can be
  painted in a `PictureRecorder` with no widget tree.
- **`WD-07` the toy.** One per species, chosen by *why* it plays: a dog gets a
  ball that comes back, a cat gets a string that flicks and settles, a rabbit
  gets a box it can hide in and that does not move. Interest **rises** when the
  toy was just touched — the opposite of a decay, and getting that backwards is
  why pet games feel dead.
- **`WD-08` the toy grows.** On a gentle curve: a rabbit outgrows its box, a dog
  never outgrows a ball.

**The voices** (`AU-02`, `AU-05`, `AU-07`, `AU-09`, `AU-10`, `AU-11`):

- **`AU-02`** the cat has five calls rather than one. There is one recording;
  the five are shaped from it by playback rate, and `assetFor` is the seam for
  real files. Inventing audio is not something a build step can do honestly.
- **`AU-05`** the purr has a **strength**. It rises over the first seconds of
  being settled and again with stroking, and never reaches full volume — a purr
  at full scale is a motor.
- **`AU-07`** each species chews with its own mouth: a cat's jaw is smaller and
  faster than a dog's, a rabbit's barely there. Eating and drinking are
  different sounds for the cat — teeth, then a tongue.
- **`AU-09`** sleep is a layer, not a snore. The dog breathes from the snore
  sample at 0.72 rate; eight hours of continuous snoring is a joke, not an
  animal.
- **`AU-10`** being stroked sounds different per species, and is **always a
  one-shot**. The first implementation started the purr *loop* on a touch,
  which left a cat purring forever after one pat with nothing able to stop it.
  The purr belongs to the safety clock in the brain; a touch owns only a
  one-shot.
- **`AU-11`** the animal is placed in the room. `place(pan)` from `posX` drives
  the one-shots *and* the body loop, and the position is remembered before
  anything is playing — otherwise a cat that walked to the left wall would purr
  from the centre.

**Testing.** 28 tests for the ground, 16 for dust and light, 14 for rain, 37 for
the toys, 25 for the audio. Four ground tests and five toy tests paint into a
`PictureRecorder` (the Wave 5 lesson), and the audio tests read `home_screen.dart`
and `audio_service.dart` as text (the Wave 4 lesson).

Two of those text tests were wrong the first time and are worth recording: a
regex for `case DogCue.crunch:` over the whole file matches the **dog's** branch
first, so the "a cat does not eat with a dog's crunch" test passed while the cat
was broken. Both tests now extract the function body before searching, and both
were proven to fail when the bug was put back.

**Wave 6: 24 of 24.**

**Wave 4's missing item — `GR-01`, found late.** `GR-01` appeared in the Wave 4
header and in the dependency notes, and in **no verdict table**: neither built nor
recorded as false. It fell through the gap between "already existed" and
"genuinely missing", and the Wave 4 count of 24 closed without it. Reading the
code found that all three species still shared the generic `DogPosture.lie`, so a
resting cat, dog and rabbit were the same picture.

Now built: `loaf` (cat), `sphinx` (dog), `flopped` (rabbit), with
`SpeciesProfile.restPosture` and `settle(DogPosture.lie)` translating to the
species shape so no call site changed. `isResting`/`isRestingIntent`/`isAsleep`
replace `== DogPosture.lie`, which would have gone silently dead the moment a
species used its own shape.

Two design details worth the space: each species table carries **only its own**
rest shape, so `_table[posture]` now falls back to the generic lie instead of
throwing — asking a cat to sphinx is a meaningless request, not a fault. And the
three shapes differ anatomically, not cosmetically: the loaf makes hip and
shoulder height equal with the paws pulled inward so no legs show; the sphinx
keeps the front legs planted forward (38 units) and the head up at 30, because a
dog with its chin on the floor is asleep or ill; the flop drops the shoulder to 9
and the head to 4 with the ears back, the most defenceless shape a rabbit makes.

28 tests, four of them real `PictureRecorder` paints.

**`docs/AUTISM.md` — kids mode for autistic children.** A separate proposal, not
part of either number. It opens by recording what the app already does right
(no death, no loss, no streak, rate-limited notices, deterministic replies, a
crisis guard that is five regexes and not the model), because those are the
things the child needs and they exist by luck rather than design. The proposal
is 17 items in four phases: sensory safety first (stillness mode, split audio
switches, motion scale, pinned room light), then predictable transitions (a
visible countdown, two warnings, calm tools at the wall, a now/next/then strip),
then emotion vocabulary — the highest-value item, because the app already
renders 12 emotions on a 9-channel face and never says the word — and finally
the parent's side. It also lists what will **not** be built: no screening, no
masking drills, no behaviour-change claims, no immersive VR. The evidence is
cited with its real effect sizes, including the one that does not help (no
significant effect on behavioural problems, −0.14) and the one that is barely
evidence at all (XR for anxiety: little evidence, certainty very low).

**`AUTISM.md` status, corrected `2026-12-03`.** The document said 17 items and
"Still open: `AT-18` alone". Both were stale. It is **18 items** (`AT-01`…`AT-18`)
and **17 of them are reachable in the shipped build**:

- `AT-01`…`AT-08`, `AT-10`…`AT-16` are code with tests, listed item by item at
  the end of that document.
- **`AT-09`** (now/next/then strip) is `routine_screen.dart` +
  `visual_routine.dart`, reachable from Calm. It was recorded as "already
  existed" and that is correct — but the item's own row also says "editable by
  the parent", and that part is **not** built. `DefaultRoutine.day` is a const
  list with no editor. So `AT-09` is **PARTIAL**, not done.
- **`AT-17`** (what this app does not claim) is `legal_information_screen.dart`,
  which states more than the row asked for.
- **`AT-18`** (the four first-run cards) is `intro_screen.dart`, gated as
  first-run at `app.dart:166` and re-openable from Settings.

That makes the honest autism figure **17 of 18 reachable, 16 complete, `AT-09`
partial on editability.** It is not in the 73 count either way, because that
ledger is the older product plan and mixing the two would inflate both.


## What moves the number next
Closed this session: **B-06** (golden eval set + gate), **B-07** (the build that
had never once succeeded), **B-08** (uncaught async errors), **I-07** (the fact
list folds instead of filling), **I-08** (greetings stop costing an inference),
**N-02** (The Dream), **O-01**, **O-02** (test written).

`B-07` was the one nobody suspected. The integration suite had never passed
because **no build of this app had ever completed**, here or on CI: `build_runner`
died in its generate step before any compile, so every red run on this repository
was the same failure wearing different badges. A local machine out of RAM and a
GitHub account with a failed payment both hid it. The `build.yaml` fix above is
the first time `isolate` → `sleep` → `feed` has run against real fresh code on a
phone.

Still open, in order of what they cost the user: **I-05** (the pet now recalls
by shared Arabic root, but true meaning still needs an embedding model), then
**I-06** (intent still costs a full model). `E-08` (`dart format` as a hard
gate) is done.

## Session additions — onboarding, store link, trial

Three items shipped this session, each with a test that fails if it regresses:

| Item | What | Evidence |
|---|---|---|
| AT-18 | Four static first-run pages before the pet picker, re-openable from Settings | `lib/features/onboarding/intro_screen.dart`, `test/intro_screen_test.dart` (4 tests) |
| Store link | Copyable Play Store link and a QR of the same URL in Settings | `lib/features/settings/store_link_card.dart`, `test/store_link_card_test.dart` |
| M-01 | 21-day local trial that opens AnimAi+ surfaces without touching the store answer | `lib/services/trial_store.dart`, `test/trial_store_test.dart` (6 tests) |

> **This row used to carry the id `N-15`, and so does the new-work table above.**
> They were never the same feature: `N-15` in the 73 is the first-run cards
> (`AT-18`, `AUTISM.md`'s name for the same work), and the store-link card is
> an addition from the interface pass that the 73 does not count. The store
> link is now named "Store link" here and the number is unaffected. Recorded
> rather than silently renumbered, because both ids are in pushed commits and a
> reader following either should land somewhere true.

`M-01` keeps `PurchaseService.isPremium` as the store's answer; trial access is
a separate `hasAccess` used by ads, wardrobe and the golden treat. A wipe
deletes both the trial clock and the entitlement cache.

### Later in the same session

| Item | What | Evidence |
|---|---|---|
| O-05 (wired) | The prepared deterministic hedge now shows after a 900 ms silence, stops the model turn, and never fires in kids mode | `lib/features/chat/chat_screen.dart`, `test/hedge_wiring_test.dart` (4 tests) |
| M-01 access guard | Every gated surface uses `hasAccess`, not the store-only `isPremium` | `test/premium_access_sources_test.dart` (4 tests) |
| M-01 paywall | Trial days are visible on the paywall; expired trial shows no countdown | `test/premium_screen_trial_test.dart` (3 tests) |

Green CI for the shipped code: `46337524665` (analyze, 42+ tests, debug APK, signed release APK/AAB).

## Session additions — ad gate reads the trial (2026-12-05)

| Item | What | Evidence |
|---|---|---|
| Ad/trial gate | `AdService` took `isPremium` on two paths while `main.dart` skipped its init on `hasAccess`, so ad suppression was two different definitions. `AdService` now takes `hasAccess` (premium or trial) everywhere; `_applyEntitlement` passes `premium \|\| hasAccess` so a revoked subscription during a running trial does not re-enable ads early. Pet-creation path also calls `setPremium(PurchaseService.hasAccess)`. | `lib/services/ad_service.dart`, `lib/providers/pet_provider.dart` |
| Regression tests | Trial suppresses ads; trial and kids mode are independent switches; ads resume exactly when the trial ends. | `test/ad_kids_gate_test.dart` (5 tests) |

This closes the gap where the listing promises the 21-day trial is ad-free
but the code only honoured that on the cold-start path.

## Session additions — translation pack on mobile data (2026-12-06)

Found on the phone, photographed: on cellular (ooredoo, data on), pressing
Translate → Download left the system Download Manager saying "This file is too
Large. Waiting for Wi-Fi". The request never failed and never started.

Cause: `MlKitTranslateBackend.downloadPack` passed `isWifiRequired: true` on
every call. Android's DownloadManager does not fail that request on cellular; it
parks it in `WAITING_FOR_WIFI`. The service then hit its own two-minute timeout
and reported `packDownloadFailed`, whose sentence is "check your connection" —
false advice to a phone whose connection was working, and a dead end with no
option to spend data. Google's own guidance says Wi-Fi *unless the user has
specified otherwise*, and the app never offered that "otherwise".

What changed:

- **`TranslationStatus.packNeedsWifi`** — the wait is now its own outcome,
  distinct from a failure. `TranslationResult.needsWifi` names it.
- **`TranslateBackend.linkKind()`** + `LinkKind` — the backend reports whether
  the phone is on Wi-Fi/ethernet, cellular, offline or unknown, so the app can
  tell "waiting for Wi-Fi" apart from "no network at all".
- **`OfflineTranslator.translate(..., wifiOnly:)`** — already present, now reached
  honestly: on a metered link with `wifiOnly: true`, a failed download reports
  `packNeedsWifi`, not `packDownloadFailed`.
- **The screen asks once, at the moment it costs something**: a dialog reading
  "Download on mobile data?" with the size named. Yes re-runs the download with
  `wifiOnly: false`; no leaves the pack for later with the Wi-Fi sentence, not a
  failure. Offline offers no data option, because there is nothing to spend.
- **`connectivity_plus`** declared as a direct dependency (it was transitive via
  another plugin, so the import was a latent breakage).

Tests: 3 in `offline_translator_test.dart` (needs-wifi vs failed vs offline vs
data-allowed) and 3 in `translate_screen_test.dart` (the offer appears, declining
is not a failure, offline offers nothing). 6 new, all pinning the exact state the
phone was photographed in.

**Not yet verified on the device** — the phone was disconnected before this could
be installed. The claim here is code plus tests, not a seen download on ooredoo.

## Adult feature plan - pointer

The 18 adult-priority features, their verified feasibility, the six slices, the
zero-download wins, and the explicit rejections live in
`docs/PLAN_ADULT_FEATURES_AR.md` (Arabic).

Status: **eight items shipped, eight open, one rejected, one deferred.** The
header of that document used to say "proposed, nothing implemented" and was
stale. What is actually in pushed commits:

| Slice | Item | Commit |
|---|---|---|
| A | Removed the dead `EmbeddingScorer`; added `describeRecall()` | `361e1a1` |
| B1 | `VoiceTurn` and an overridable language policy | `b76fb35` |
| B2 | `SilenceDetector`: a noisy room no longer holds the mic for 30 s | `71dc08d` |
| C1 | `page_scanner.dart` + `google_mlkit_document_scanner` | `6645eed` |
| C2 | Receipt arithmetic + mandatory confirmation screen | `ed7253d` |
| C4 | Other-script detection + one capped retry | `16f6bdf` |
| D1 | Repeating medicine + derived notification ids | `9239448` |
| D3 | On-device translator + language-pack disclosure | `5279fe8`, `2799360` |

**Rejected:** C3 `OfflinePunctuation` — there is no Arabic model, only `zh-en` at
61.7 MB.

**Locked by the user:** the digital mirror is removed, the screen-explainer is
deferred, slice F is deferred.

**`D3` was blocked on a decision and is now shipped.** ML Kit translates the
*text* on the phone but downloads a ~30 MB *language pack* per language from
Google, so "nothing is downloaded" was false while "your words never leave the
phone" is true. `OfflineTranslator.translate` therefore refuses with
`packMissing` unless `allowDownload` is explicit, which stops Google's
`translateText()` from fetching a pack unannounced. The screen names both
languages and the size in the dialog.

**`2799360` fixed a defect found only on a phone with wifi off**, which is why
device testing is not ceremony: pressing Translate with no connection left a
spinner turning forever and said nothing at all. Two causes — `translatePackWait`
("Waiting for a connection") had been generated into both locales and wired to
nothing, and `downloadModel` has no timeout of its own, so with no connection it
neither completed nor failed. Two minutes now turns the stall into
`packDownloadFailed`, whose sentence the screen already had.

**Still open from that plan:** B4 (speaker embedding, needs a 25–28 MB model), the
whole of slice E (visual understanding — blocked on model downloads), and the
deferred F. Every remaining item needs a download or a store action; nothing left
is pure code.


## Brain wiring: a restart forgot the choice, and the hedge hid the model

Two separate defects, both found from one report: the chosen brain was not
remembered after leaving the app, and a question answered after activating
LFM2.5 230M came back with a simple canned line.

**The choice was not restored.** FlutterGemma.initialize() rehydrates the
active model from SharedPreferences, but it rebuilds the source as
FileSource(getTargetPath(filename)) - the plugin's managed download folder.
A model installed through the system file picker lives where the person put it,
so that path does not exist, the restore gives up quietly, and the app came back
on the basic brain. LocalModelManager.restoreChosen() now reads the identity
the plugin itself persists (ctive_inference_filename), resolves the real path
through the app's registry (external-path mapping included), and re-activates
the model. It runs after initialize() and never throws.

**The screen could show a stale brain.** The restore is asynchronous, so a chat
screen opened before it finished read ctiveModelSpec == null and kept showing
"Basic brain". The root now owns the ProviderContainer, and the engine
initialization bumps the existing localChat.revision notifier when it
finishes; chat and brain screens already listen to it, so both re-read the
brain without a restart.

**The canned line pre-empted the model.** SpeculativeReply showed the
deterministic fallback after **900 ms** and cancelled the generation. On the
test phone the first turn pays for loading a 230M model, so the fallback
replaced answers the model was still writing - which is exactly why every
answer looked simple. A real brain now gets a 25 s window per turn
(egin(..., patience:)) while the typing bubble is visible; the short default
stays for the no-model case. The event is also written to DiagLog, so the
diagnostics screen can say whether a reply came from the model or the hedge.

**The guard gained one rule.** A small model can answer by re-typing the
question. ReplyGuard.finish(..., userText:) now rejects a reply whose opening
letters are the question's own (echoesUser), while a real answer that merely
mentions a word from the question is kept. Tests cover the exact shapes,
including punctuation and case.

Verification: lutter analyze clean on all touched files; 67 tests green
(speculative_reply_test.dart, 
eply_guard_test.dart), including two new
per-turn-patience cases and four echo cases.

## Brain wiring, part 2: the 230M was answering, and being ignored

The 230M brain was invoked and its replies were thrown away, silently.
Device evidence (diagnostics log): `session open (LFM2.5-230M_int4, cpu,
tools)` followed 21 s later by `chat: unusable model reply, fallback used` -
for "what is the capital of Japan?", answered with a hunger template. The reply
reason was not logged, so the failure looked like "the model cannot answer".

Two defects:

**The menu was handed to a brain that cannot read it.** The session opened with
`toolsEnabled: true` and a six-tool JSON schema menu, and the system prompt
explained the menu in the same turn. A 230M given that menu answers an ordinary
question with tool-call machinery, the guard's leaked-tool-call rule rejects it,
and the app shows the offline line for every message - indistinguishable, from
the sofa, from the model never loading. Fix: `ModelCapability.toolUse` added to
the catalogue; the 230M does not have it, the 1.2B does, an unknown model keeps
it (removing a working feature from a brain installed by a newer build would be
worse). `_ensureSession` resolves both the instruction text and the mechanism
from the model actually being opened (after any long-form promotion), so the
description never describes a menu the brain was not given.

**The fallback answered a different question than the one asked.** Even with
the model silenced, the deterministic fallback answered a factual question with
the pet's body needs ("Noor's tummy is rumbling"). `asksSomething` now detects a
question (EN + AR incl. `؟`), need-branches stay but are gated on not being a
question, and a question the pet cannot answer is answered with an honest
"I do not know" (Arabic: `لا أعرف`) instead of "tell me more".

**Failures are now named, not counted.** `ReplyVerdict` / `ReplyRejection`
(`empty`, `toolCall`, `unsafe`, `echo`, `wrongLanguage`) with `ReplyGuard
.inspect()`; `finish()` delegates to `inspect()` so the log and the UI can never
disagree. The chat log records the rejection reason and the offending text, so
the next occurrence is diagnosable from the device instead of guessed.

Verification: `flutter analyze` clean on touched files; 171 targeted tests
green (reply_guard, chat_mood_priority, kids_stable, chat_smarts,
model_router, hedge_wiring, local_chat_service) including the new
toolUse-gating and honest-"don't know" cases. On-device confirmation pending:
a fresh build must open the session without the menu for the 230M and the
diagnostics must show the reply (or a named rejection reason).

## Brain fix shipped: run 47844447508

Commit b625074 (b6250746e7d5e35c9691726f033f25cbe84e17a4) built green on all
three CI jobs (Analyze/Test, release APK+AAB, debug APK); repo restored to
PRIVATE after the build. Release assets re-uploaded to tag `release-latest`:

- app-release.apk sha256 a6fe98623f3142c8205e6186fe5644ad5f68dbb44a4c42ac7a3cd796c610442c (285,692,183 bytes)
- app-release.aab sha256 8f380550822ed04badb74a80864c806c8e4f755c77bd35c6f7a0236b5c1d3710 (286,272,665 bytes)

On-device verification pending: phone not attached to adb at the time of the
build. When it is: install with `adb install -r -d`, relaunch, ask
"what is the capital of Japan?", then read Diagnostics — the session must open
without the menu (230M), and the reply must either answer or be logged with a
named rejection reason instead of an unexplained fallback.

Note: main is one commit ahead of the APK on `release-latest`. 493a1a8 adds a
mounted-guard in the shell tab switch (defensive, not a behaviour change) and is
not in the b625074 build; it will ride in the next CI build.

## Final build and the emulator smoke harness (2026-12-08)

The chat defect (a rejected reply whose log printed a Dart closure instead of the
text, and a `Bad state: Session is closed` that surfaced as an unexplained
fallback) was fixed in `local_chat_service.dart`: the log now prints the text,
and a turn that dies mid-session is retried exactly once on a freshly built
session (`_isDeadSession`, loose match on session/channel + clos/dead/gone/no
longer/invalid) before falling back honestly. Two regression tests were added
(session dies once -> rebuilt and answers; dies twice -> fallback, two session
opens, honest offline line). Full suite green locally: 2625 tests.

Commits in this build line:

| commit | what |
| --- | --- |
| `062daf7` | fix(chat): rebuild a dead session once; print the rejected text |
| `de2b6cb` | add `.github/workflows/emulator-smoke.yml` |
| `b20050d` | ci: pass `--repo` to `gh release download` in the workflow |
| `c07d14c` | ci: force TCG for the runner emulator; wait for the process |
| `469bf5a` | ci: move the smoke body to `tool/emulator_smoke.sh` (the action runs `script:` line by line); raise the job timeout |

Final CI run **47920575749** (at `062daf7`): all three jobs green — Analyze/Test,
signed release APK+AAB (including the "Prove the APK carries the release
certificate" step), debug APK. Repo restored to PRIVATE afterwards (verified).

Release assets on tag `release-latest` (uploaded 2026-12-07T21:37Z):

- `app-release.apk` sha256 `42a675a7a66daab166aea1743ab2c678ac7dd024201f69c4341e4488f6277270` (285,692,183 bytes)
- `app-release.aab` sha256 `06d307235c09c08b8f756a7d18d7a2c0015ec44614e8808db194902dc1072839` (286,275,472 bytes)

APK contains native libraries for `arm64-v8a`, `armeabi-v7a`, `x86_64`;
`versionCode=4`, `versionName=3.0.0`.

**Correction (2026-12-08): the ABI claim above was wrong, and it was the
release defect that mattered most.** Those three directories are real, but only
`arm64-v8a` contained the Flutter engine. The build used
`flutter build apk --release --target-platform android-arm64`
(`.github/workflows/flutter-build.yml`), which limits *only* the Dart AOT output
to arm64 and leaves the plugin `.so` files in all three directories. The result
advertises x86_64 and armeabi-v7a and cannot start on either:

```
lib/arm64-v8a:   19 files, including libflutter.so + libapp.so
lib/x86_64:      11 files, no libflutter.so, no libapp.so
lib/armeabi-v7a: 11 files, no libflutter.so, no libapp.so
```

Confirmed on the emulator (run `48045621906`, artifacts downloaded and
inspected):

```
E FlutterLoader: Flutter initialization failed.
E FlutterLoader: java.util.concurrent.ExecutionException:
   java.lang.UnsatisfiedLinkError: dlopen failed:
   "/data/data/com.animai.rafiq/app_lib/libflutter.so"
   is for EM_AARCH64 (183) instead of EM_X86_64
```

So the APK installed on an x86_64 emulator and died before its first frame,
which looks exactly like "the app is broken" and is not. The AAB was never
affected: it carries `base/lib/{arm64-v8a,armeabi-v7a,x86_64}/libflutter.so`,
so a Play install was always fine. Only the sideloadable APK was unusable on
anything but arm64.

Fixed: both build steps dropped `--target-platform`, and a new step
`Prove the APK is whole on every ABI it declares` fails the build if any ABI
directory lacks `libflutter.so` or `libapp.so`. That step now calls
`tool/apk_abi_check.py`, so the code that gates a build is the same code that
can re-check what was published:
`python tool/apk_abi_check.py <path-or-release-url>`.

**Verified fixed on the published artifact, run `48192530549` at `914bf5b`:**

```
ABI             libs  engine + Dart AOT
arm64-v8a         19  ok
armeabi-v7a       13  ok
x86_64            13  ok
PASS: every declared ABI carries libflutter.so and libapp.so
```

`app-release.apk` sha256 `241f326d22fecee08ae43aa98fdc98e4a8ce63ba94e8ae3c954905541fc29ba0`
(334,254,641 bytes), `app-release.aab` sha256
`c3b0cc7c2c645714512a64b9e35bfecab9f7509d8094791ceedccce77feb4ed8`. The APK grew
from 285 MB to 334 MB, which is what adding two engines costs and is the
expected direction of the fix.

The smoke workflow gained the
same check before it boots an emulator, so 35 minutes are not spent discovering
the artifact is wrong. The smoke logcat gate was also narrowed to our own
process: it previously matched `FATAL EXCEPTION` from *any* app (Gmail crashed
in that run and was reported as ours) and did not check for a failed Flutter
engine at all.

### Paywall count: the wardrobe said 20, the closet holds 21

`PremiumLimits.freeWardrobeItems` was written as `4 + 4 + 2 + 5 + 5 = 20`, and
`premium_screen.dart` renders that number beside the wardrobe line, so it was
the figure a buyer read. The hats table has **five** non-premium entries, not
four:

```dart
static const Map<DogHat, Unlock> hats = {
  DogHat.none: Unlock.free,
  DogHat.party: Unlock.free,
  DogHat.flower: Unlock(interactions: 25),
  DogHat.cap: Unlock(stage: 1),
  DogHat.beanie: Unlock(interactions: 120),   // <- left out of the count
  DogHat.crown: Unlock(premium: true),
};
```

`beanie` costs 120 interactions, so it is **earned** rather than free on day one,
but it is not a purchase: the free app contains it and the paid app does not
remove it. The comment above the constant listed `none, party, flower, cap` and
omitted it, so the arithmetic agreed with the comment and both disagreed with
the closet.

The test that was meant to catch this restated the same sum —
`// 4 free hats + 4 neck + 2 glasses + 5 beds + 5 collars = 20` — and asserted
20, so it passed for as long as the defect existed. It now counts the real
tables:

```dart
final freeHats = WardrobeItems.hats.values.where((u) => !u.premium).length;
...
expect(PremiumLimits.freeWardrobeItems,
       freeHats + freeNeck + freeGlasses + freeBeds + freeCollars);
expect(PremiumLimits.freeWardrobeItems + PremiumLimits.premiumWardrobeItems,
       everything);
```

Fixed in `95bd3c4`. Any future item that is added, or marked premium, now moves
the number or fails the suite.

### Screen sweep: 16 real defects the logic tests could not see

`test/screen_sweep_test.dart` builds **every** screen in `lib/` (39 swept, 7
more covered by their own fixture tests) on a 360x800 dp phone at 3x, in
English and Arabic, at the default font **and at the 2.0x accessibility font
Android's "Largest" setting uses**. It asserts one thing: the screen builds and
lays out without an exception. A `RenderFlex overflowed` is an exception, which
is why it finds layout breakage that a widget test with fixed sizes cannot.

First run: 4 defects. Adding the 2x font pass: 9 more. A later pass over the
screens that had no test file of their own: 3 more. All 16 are real and all
are fixed:

| # | Screen | Defect | Fix |
|---|--------|--------|-----|
| 1 | `chat_screen` | `Localizations.localeOf` called in `initState`; the framework forbids it, it threw, and the throw was swallowed — so the monthly letter was written in the wrong language, silently | moved to `didChangeDependencies` with a one-shot guard |
| 2 | `chat_screen` | `MaterialBanner`'s internal row gave the action its natural width and squeezed the message to a 931dp column, overflowing the screen by 336dp in Arabic | replaced with `_BrainBanner`, message and button both flexible |
| 3 | `home_screen` | `_dream()` read the locale in `initState` through a `catch`, so the dream silently never happened | locale passed in from `didChangeDependencies` |
| 4 | `home_screen` | `dispose()` used `ref`, which throws "Cannot use ref after the widget was disposed" on every unmount | notifier captured in `initState` |
| 5 | `learn_screen` | language row built from two hard-coded strings, one of them Arabic; overflowed 38dp in English, 23dp in Arabic | wrapped in `Flexible`, both labels from the ARB |
| 6 | `aac_screen` | tile column overflowed its grid cell | `FittedBox` scale-down |
| 7 | `aac_screen` | sentence bar shared one `Row` with the buttons: at 2x the sentence became a 50dp column and pushed the board off screen (314dp) | sentence gets its own line, buttons their own row |
| 8 | `aac_screen` | "Speak" button overflowed the row by 10dp at 2x | `Flexible` + ellipsis |
| 9 | `alarm_screen` | `Column` in `body` with no scroll; 39dp over at 2x | `SingleChildScrollView` |
| 10 | `alarm_screen` | five expanding paws plus the snooze label in one `Row`; 84dp over | paws and button on separate lines |
| 11 | `kids_rest_screen` | `Spacer`-based column, 192dp over at 2x | scroll view, no `Spacer` |
| 12 | `routine_screen` | `Spacer`-based column, 118dp over at 2x | scroll view, no `Spacer` |
| 13 | `intro_screen` | two `Spacer`s plus a page-dot `Row`; 327dp over at 2x, 37dp of it from the row | scroll view, dots in a `Wrap` |
| 14 | `onboarding_screen` | species option `Row` wider than the phone at 2x (368dp) | `Wrap` |
| 15 | `grounding_screen` | `Spacer`-based column, 207dp over at 2x | scroll view |
| 16 | `brain_screen` | two rows with a fixed-width badge beside an `Expanded` label; 193dp over | badges `Flexible` with ellipsis |

The sweep runs as part of `flutter test`, so a regression in any of these fails
CI. `test/qr_view_render_test.dart` adds the pixel-level check the store-link
card was missing: it renders the QR to a real RGBA buffer and compares every
module against the matrix the `qr` package produced, plus the quiet zone and a
long-payload case.

### Emulator smoke harness (passing since run 48266422482)

`.github/workflows/emulator-smoke.yml` + `tool/emulator_smoke.sh` install the
pinned APK (sha256 checked), launch it, capture home + chat screenshots, fail on
`FATAL EXCEPTION` / `ANR`, and upload the artifacts. Manual dispatch only.

Run outcomes — every one failed to produce verification, and none of the
failures is an app defect:

| run | commit | outcome |
| --- | --- | --- |
| 47977081114 | `de2b6cb` | 2 s, no steps ran — Actions billing block on a private repo |
| 47979319612 | | step "Download the release APK" failed: `gh` ran outside a git repo; fixed in `b20050d` with `--repo` |
| 47980734065 | `b20050d` | step 5 failed: the emulator-runner executes `script:` **one line at a time**, so the inline multi-line `for`/`if`/heredoc broke (`sh: Syntax error: end of file unexpected`). The emulator itself booted (~10 min) and the APK installed (~11 min) under software TCG |
| 47994626963 | `c07d14c` | same line-by-line break |
| 48004637827 | `469bf5a` | job never started: "recent account payments have failed or your spending limit needs to be increased" - an account-level Actions billing block; flipping the repo public no longer helps |
| 48226501356 | `0b293be` | API 34 google_apis under TCG: `sys.boot_completed` never became 1 in 40+ min (system_server thrash). No app verdict possible; fixed by moving the smoke to API 29 `default` (`031bc01`) |
| 48238624271 | `6b2a807` | failed at pin-check in 2 min: the `release-latest` APK had been rebuilt by CI from `0b293be` (sha256 `40407207...`), so the pin `fc26e28...` was stale by construction - every push rotates the hash |
| 48257299414 | `031bc01` | API 29 boots in ~2 min, APK installs, app launches (pid 3592), then the transport dies at first render: without `-gpu swiftshader_indirect` the qemu process dies under the Flutter frame. Fixed by pinning SwiftShader (`deeeff4`) |
| 48266422482 | `031bc01` | **PASS.** First frame proven in logcat (`Displayed com.animai.rafiq/.MainActivity: +13s193ms`, live pid, GC normal, no FATAL/UnsatisfiedLinkError). A SystemUI ANR dialog (TCG-slow system image, not our app) covered the screen and swallowed input, so the chat step was skipped |
| 48274429811 | `a006d56` | **PASS** with the ANR dialog dismissed via its "Wait" button: onboarding intro page captured clean |
| 48285316584 | `d4684c8` | **PASS**: Skip lands on companion choice (pet preview drawn); typing a name + ENTER completes onboarding to the real home screen (Noor, vitals, actions, bottom nav) |
| 48336328560 | `71106f7` | **PASS**: five-tab tour (Talk/Calm/My day/More all render) and Feed tapped by measured coordinates - XP 0→5/400, dog drawn eating from its bowl. Feed verified end-to-end on the emulator |
| 48342624131 | `3af84da` | chat round-trip attempt: joke chip answered live on the offline path; the typed question was still being injected by TCG when ENTER landed |
| 48347323302 | `4e0e8a3` | full text typed but hardware ENTER did not submit (multiline field, maxLines 4: ENTER inserts a newline); fixed by tapping the orange send button |
| 48352523506 | `31fb5a8` | send tap worked (field cleared) but the "Stay in touch?" notification primer covered the reply; fixed by dismissing it with "Not now" |
| 48357632668 | `94a4aa4` | **PASS - chat round-trip complete**: joke answered, typed question sent, honest no-brain fallback captured ("I am only a little puppy... I do not know that one. But I am listening!"); the sent bubble is truncated at "what is the capital" by slow TCG text injection, the send itself is proven |
| 48375173305 | `23557a7` (main) | **PASS on the merged main build** (APK sha256 `3013d3b2...`, built by CI run 48369873645 at `23557a7`): full tour + chat round-trip reproduced on the release artifact now current - joke answered, typed question sent, honest fallback captured. CI 48369873645 itself is green on all three jobs (Analyze and test / release / debug) |

### Local emulator: not viable on this machine

Windows Hypervisor Platform and VirtualMachinePlatform report Enabled, but the
emulator finds no usable CPU accelerator (AEHD not installed) — this is a nested
host with no exposed VT-x. Forcing software TCG (`ANDROID_I_WANT_MY_TCG=yes`,
`-no-accel`) leaves qemu idling at **0.6 s of CPU over 28 minutes** with the
device stuck `offline`: the guest never executes. A throwaway `animai_smoke` AVD
was created and deleted; no other inspector's AVD or device was touched.

### Explicitly not verified

- The `062daf7` release binary was **not run on any device or emulator**. The
  dead-session retry and the earlier on-device findings (brain re-activation,
  "Noor" rename, honest "I don't know", tool menu withheld from the 230M) were
  confirmed on the previous build `b625074` on the physical phone; this build
  carries them plus the retry, and its runtime behaviour is unverified.
- The physical phone was not attached to adb, and was in use by another inspector
  (`com.productchat.studio`), so per the shared-device rule it was left alone.

## Session additions - comprehensive audit and emulator verification (2026-12-09)

- CI bookkeeping: run 48229510594 (`6b2a807`) failed only on a flake in
  `focus_session_test` (async drain race in the test helper, not app code);
  fixed in `622e909` (8/8 local repeats green). Run 48253770956 (`031bc01`)
  is fully green including the Test step.
- The emulator harness now verifies the release APK end to end on the
  pinned artifact: boot (API 29 AOSP), install, first frame, onboarding
  completion, home screen, Feed action, all five tabs, and a chat
  round-trip on the offline path. Runs are tabled in the emulator section
  above; per-run artifacts (screenshots, logcat, focus) are downloadable
  from each run.
- A full static audit (218 Dart files, 71,870 lines; 0 empty/null handlers;
  0 TODO/FIXME) and an AI-routing review (findings F1-F10) are recorded in
  `docs/COMPREHENSIVE_AUDIT_AR.md`. One fix from it already landed:
  factual `readOut` completions now run at temperature 0.3 instead of the
  creative 1.0 (`dcc3db5`), and the one unlabelled IconButton gained its
  tooltip.
- Version bump 2026-12-10: `3.0.0+4` -> `3.1.2+8`. The Internal testing track
  already carries versionCode 7 (3.1.2, released 2026-10-14, verified in
  Console), and Play rejects lower versionCodes on a track, so the current
  code cannot upload to Internal testing as-is. Same versionName, next code.
- Still explicitly unverified: any downloaded-brain behaviour (no model
  exists on the emulator and no HF token exists locally for the gated
  embedder, I-05), live voice, real purchases/ads, and the Play submission
  itself. The physical phone remains owned by another inspector's session
  and was not touched throughout.

### To close the gap

1. Restore GitHub Actions billing (payment / spending limit). Then one manual
   dispatch of `emulator-smoke` runs the whole check unattended.
2. Or, when the phone is free and attached: `adb install -r -d app-release.apk`,
   launch, ask "ما هي عاصمة اليابان؟" / "what is the capital of Japan?", and read
   Diagnostics — the session must open and the reply must either answer or be
   logged with a named rejection reason.

## Session additions - manual device check and natural-voice root cause (2026-12-10/11)

Manual pass on the physical phone (RMX3910), in the windows when the
foreground was free; AnimAi was force-stopped (hand-off) whenever another
inspector took the foreground. Verified working end to end:

- Home actions Feed/Drink/Golden treat (+XP/vitals each), Call-by-name
  comes running, Teach-trick voice entry, Focus session start/give-up
  (no credit for leaving early), Documents list + reader + Summarise
  (extractive fallback) + ML Kit scanner entry, Diary page generation.
- Chat with the installed LFM2.5-230M: Arabic reply generated but factually
  wrong ("العاصمة اليابانية هي توري"), English reply correct ("Tokyo");
  joke chip generated a knock-knock joke; typing indicator + Stop state
  observed; hands-free toggle, read-aloud toggle, memory sheet (empty
  week), microphone listening (red ring) all exercised.
- Calm: Breathing patterns (Box run/stop), Grounding 5-4-3-2-1 completed
  to 100%, Waiting timer (pause/+1min/stop exact), Support screen content,
  AAC sentence building (smart category board, Say/Undo/Clear), Feelings
  recording + suggestions, Emotion quiz (one question per day by design),
  Routine map + editor + time picker (cancelled unchanged), Social stories
  (5-card story to its end card), Sensory settings file export.
- My day: task add/complete, gratitude bury + dig-up (exact text/date),
  water glass counter, mood recording, focus card (0 sessions after
  give-up), screen-time card (real usage), wake-up alarm demo (5 pats ->
  dismiss + joke), bedtime story generated in full.
- More/Settings: Kids mode full cycle (create PIN+60min limit -> Brain/
  Premium rows hidden -> Settings PIN gate wrong-rejected/right-accepted
  -> 3 minutes counted -> disable with PIN); app language EN<->AR round
  trip; joke style and voice-command language pickers round-tripped;
  spoken language set to Arabic (restore to English still pending);
  companion/work segmented switch round-tripped; motion Half/Full
  round-tripped; tap-delay 0.4s round-tripped; Floating Pet toggle opens
  the system overlay-permission list without granting; Delete-all dialog
  opened and cancelled (data intact); Privacy choices resets UMP consent
  with a snackbar that merely repeats its title.
- Brain screen: catalog of 4 chat models + gated EmbeddingGemma with an
  honest HF-token dialog (token not stored), advanced section with the
  long-writing model-swap switch and local .litertlm picker entry.
  Diagnostics on device: active LFM2.5-230M, recall by Arabic roots with
  meaning off (no embedder), copy-report works.
- Wardrobe: coat/marks/ears changes apply live to the preview; Crown
  (premium) equips under the trial; stage-gated items show locks; the
  original look was restored afterwards. Memory pairs: flip/mismatch
  flip-back and a matched pair (1 of 6) verified.

Defects and gaps recorded from this pass:

- **Natural voice never sounded.** Files are downloaded, hash-verified and
  switched on, yet every utterance used the phone stock TTS. Root causes:
  (1) `NaturalVoiceEngine` never called `sherpa_onnx.initBindings()`, so
  engine creation threw before any native code ran - in every language;
  fixed in `c63d4a6` together with DiagLog failure recording (the old
  `debugPrint`-only path is a no-op in release). (2) With bindings
  initialised, the Windows build of plugin 2.0.4 crashes natively on both
  Supertonic-3 and Supertonic-2 archives ("version [28] not supported,
  only 1 to 10") - whether the Android build matches must be verified on
  device with the fixed build before claiming the voice is repaired.
  The Arabic download itself is proven good: archive exists upstream
  (128,774,318 bytes) and its SHA-256 matches the pinned manifest hash.
- **Translate pack download fails on mobile data.** After both consent
  dialogs, ML Kit's download does not complete within the app's 2-minute
  per-pack timeout on this 4G link (twice), ending in the generic
  "pack could not be downloaded". Fix direction: longer timeout for a
  consented metered download and/or parallel pack fetches.
- Arabic generated answers are fluent but factually unreliable on the
  230M ("Tori" for Tokyo) and one stored Arabic joke reads as gibberish.
- Show-and-tell entries have no delete affordance in the UI.
- Floating Pet opens the generic Android overlay-permission list instead
  of deep-linking to this app's entry.
- The installed build during this pass was `55d4915` (3.0.0+4); the
  `3.1.2+8` + voice-fix build (`c63d4a6`, APK `f16559ec…`) is downloaded
  and awaiting a free-device install to verify the voice fix and finish
  the remaining manual areas (rename dialog, care-reminders deep link,
  intro reopen, brain install-from-file flow, translate retry).

Store state at the same date: en+ar listings saved with updated copy,
five 1080x1920 screenshots uploaded, tags set to Communication +
Personal assistant, Data safety complete in the dashboard checklist,
both products exist and are priced (Lifetime USD 14.99, Monthly
USD 2.99, both Active since 2026-10-13), and draft releases with
name/notes exist on Production and Internal testing. Remaining human
steps: drag the vc8 AAB onto a track, set nothing else, and press
Submit for review (production) when ready.

### 2026-12-11 evening: chat freeze verified fixed on device; voice language-mixing root-caused and fixed

Two owner-reported symptoms remained open after the manual pass above:
the chat froze before (almost) every answer, and voice commands outside
chat stopped being heard, with language selection behaving as if the
languages were mixed. The exact on-device message was "speech
recognition needs the internet or the offline language pack (Settings >
Google > Voice > Offline speech recognition)".

**Chat freeze — root cause and fix (`3cfc852`, now verified on device).**
The native conversation session was rebuilt (close + reopen + prefill,
on the UI isolate) whenever the session budget was crossed, and the
budget was crossed within a few turns because the system instruction
alone consumed about half of it. The fix raised the budget
(4200 -> 6400 chars), trimmed the recent-history block, yields a frame
before rebuild/staging, and logs every rebuild reason to DiagLog.
Verified on the `9cdffb0` build (3.1.2+8) installed on the phone:
Diagnostics showed exactly one `chat: session rebuild (first)` across
reactivated brain (21:04:51), session open (21:06:40) and multiple
further exchanges (21:06:47) — no per-message rebuilds, and the UI
stayed responsive while typing and sending. One model-quality note,
not a freeze: the 230M echoed the greeting back ("Hello Noor, how are
you today?" -> same sentence), which the echo guard rejected and
answered with the fallback line.

**Voice — "mixed languages" and the offline-pack message — root cause
and fix (`9cdffb0`, CI `48845587053` green).** The owner's quoted
message is the app's own `voiceNeedsNetwork` snackbar verbatim,
reachable from two places, both meaning Android recogniser error
2/4/13 (network / server / language-unavailable). The device's default
recognition service is Google TTS's `GoogleTTSRecognitionService`.
The policy bug: in `auto` mode the recogniser language was decided by
UI language and phone region (this phone is DZ, so Arabic), and the
"decisive guess" learning loop was dead code — `noteDetectedLanguage`
had zero callers in `lib/`. So an English speaker on this phone got an
Arabic window every time; with no Arabic offline pack (and no usable
network path for the pipe recogniser) every window died with error
13/2 and the snackbar above. Fixes:

- `guessLanguageFromScript` (pure, unit-tested in
  `voice_turn_test.dart`): a finished utterance now feeds the policy
  by script evidence (>=3 letters, >=80% one script), wired into the
  chat mic, the handover listen, and the home pipe window. Pinned
  settings still win over any guess.
- The home pipe window, on error 2/4/13, retries **once in the other
  language** (one-shot override, `auto` mode only, re-armed by any
  successful hearing) instead of failing identically every window,
  and no longer also says "heard nothing" after a failure.
- The chat mic now surfaces `voiceNeedsNetwork` on
  network/server/language errors instead of closing silently, and
  speech-to-text errors are recorded in DiagLog (`speech: ...`)
  instead of release-invisible `debugPrint` only.

**Builds.** CI `48799104562` (`3cfc852`) and `48845587053` (`9cdffb0`)
both green. Current `release-latest`: APK sha256
`0964fbf0b1c130fd648d4642c852d470be07e3387268f3c41be0eb9fd32af6b9`
(341,905,969 bytes); AAB sha256
`6c5cf89b866cb917464b6355c6b14b6e5b0b34896112399a1ced49a652c8abc6`
(289,165,108 bytes). The APK was installed on the phone
(3.1.2+8, confirmed in Diagnostics as build `9cdffb0`) after two
GitHub downloads died mid-transfer (HTTP/2 PROTOCOL_ERROR) and a
third resumed file had to be discarded because CI replaced
`release-latest` underneath it; the final copy's SHA-256 matches the
GitHub digest exactly.

**Inspection-end note.** The shared-device rule says close AnimAi when
inspection ends. At the end of this session the owner was himself
actively testing voice on the same phone (two "How are you?" chat
exchanges and a joke-chip tap landed during the check), so the app
was deliberately left running in his hands rather than force-stopped
mid-test. Owner-ear verification of the new voice behaviour on this
build is therefore still the owner's to pronounce; the freeze fix
above is verified by DiagLog evidence, not by impression.

**Still open after this pass:** owner confirmation that voice
commands are heard again (both languages) on `9cdffb0`; translate
pack retry on mobile data with the 10-minute timeout (`3cfc852`,
unverified); rename-pet dialog cancel, care-reminders deep link, and
intro reopen (interrupted by takeovers in the earlier pass);
Diagnostics' "listening for" line still hard-codes `uiArabic: true`
(`diagnostics_screen.dart:65`) so it misreports the planned language;
dragging the vc8 AAB onto Internal testing (and only then production
submit) remains the owner's step.

### 2026-12-12: owner confirms voice + chat speed; read-aloud freeze moved off the UI isolate; model catalog re-pinned

The owner tested the `9cdffb0` build on the phone and reported, in his
words: speaking directly to the dog works again; the chat writes its
answer fast now; answers are still often wrong or unrelated (the 230M
ceiling); and a freeze remains specifically **while the answer is
being pronounced** in chat. He also asked that the AI models give much
better answers — educational for children, helpful for autistic users
and adults — and clarified he means answers generated by the AI model
itself, not canned template lines (prompt-quality improvements are
welcome too).

**Read-aloud freeze — root cause and fix (`c7150c0`).** The remaining
freeze lived in the mouth, not the brain: `generateWithConfig` is a
synchronous native call, and `NaturalVoiceEngine.synthesize` ran it on
the UI isolate for the whole answer. The engine now lives in a
long-lived worker isolate (model loaded once there, not per
utterance); `VoiceService` splits replies into sentence chunks
(`speechChunks`, pure and tested), synthesises them in the worker,
and plays the WAVs back to back through a generation-guarded chain
that `stopSpeaking` unwinds. Spawn failure falls back to the old
direct call, and synthesis errors keep falling back to the system
voice with a DiagLog record. Verified on device as far as the shared
phone allowed: the `1c0b7a8` build (below) installed cleanly, the
process survived the owner's full Arabic chat session with
read-aloud on (no native crash from synthesis inside the isolate),
and Diagnostics showed no synthesis-failure events. A clean
"scroll while it pronounces" capture was *not* obtained — the phone
was taken by other inspectors four times during the attempt — so the
owner's ear remains the final arbiter for this specific symptom.

**Answer quality.** Two code changes, plus the model itself:
(1) the system instruction (EN+AR) now tells the pet to answer what
was actually asked, admit uncertainty instead of guessing, never echo
the user back, and teach gently in short clear sentences for children
and different learners while staying clear and useful for adults;
(2) chat temperature 0.8 -> 0.5 (at 0.8 the small brains invented
facts confidently — a capital city came back as "Tori"); stories keep
their hotter path. The ceiling is still the installed brain:
`LFM2.5-230M_int4`. The catalog's recommended default is
`LFM2.5-1.2B-Instruct_int4` (702 MB, conversation + long-form +
tool use) and its best quality is Gemma 4 E2B (2.5 GB). A verified
copy of the 1.2B file (SHA-256 `e904729a...`, matching Hugging Face's
current `X-Linked-ETag`) sits at `Desktop\animai-models\` for the
Brain screen's install-from-file picker, and in-app download works
again after the next fix.

**Catalog hashes were stale — in-app model downloads would all have
failed verification (`1c0b7a8`).** Verified 2026-12-11 against
Hugging Face response headers: the 1.2B file was re-exported (same
size, new hash), the 230M was re-exported (176,756,720 ->
176,816,128 bytes), and the Qwen3 0.6B catalog URL now 404s (upstream
renamed the file; size 497,516,544 -> 613,722,264). All three pins
updated; Gemma 4 E2B's pin verified unchanged. Without this, tapping
"download" on the recommended brain would have ended in a checksum
failure — plausibly part of why the phone still ran the 230M.

**Manual items finished this pass:** rename-pet dialog opened and
cancelled with the name intact (Settings > Rename pet); spoken
command language confirmed `auto` ("Automatic: Arabic and English
together") and pet-spoken language confirmed "follow the app
language" — both restored; home interactions (stat circles, pet tap,
Feed row) verified responsive with XP accruing; the Care reminders
row tap produced no visible navigation (recorded, not pursued under
contention); intro reopen not reached. Translate-pack retry on
mobile data with the 10-minute timeout remains unverified.

**Current builds.** CI `48871799547` (`c7150c0`) and `48881563766`
(`1c0b7a8`) both completed success. `release-latest`: APK sha256
`3b9dd4c2a986d2e025fb6bb7d972cca76f34af656ecd10e4e8ef66d1059e5b7c`
(341,922,353 bytes), AAB sha256
`e3d6eef43cf957a8aaa33ad76e2d4468a482fed8589c46aa7c1350b4a104f2a4`
(289,200,294 bytes) — the AAB is on the Desktop for the owner's drag
onto Internal testing. The promo batch 3 (v13-v18) was built and
QC-passed locally (`graded3\`, `QC_ALL_OK`) and then postponed at the
owner's instruction; it is not uploaded anywhere.

**Owner's remaining steps, in order:** (1) drag
`Desktop\app-release.aab` onto the Internal testing draft release
and Save; (2) install the 1.2B brain (Brain screen download, or the
verified file in `Desktop\animai-models\` via install-from-file) for
materially better answers — this also needs storage headroom;
(3) confirm by ear that read-aloud no longer freezes the chat;
(4) only after inspection, production Submit for review.

### 2026-12-12 (later): intro reopen and care-reminders verified; translate packs still will not land on this 4G link; diagnostics language line fixed

- **Intro reopen verified on device:** Settings > "How AnimAi works"
  opens `IntroScreen` (4 pages); Skip returns to Settings with the pet
  and data intact. (Same-tap accident during the check toggled "The
  steady sound" twice; it was restored to off and re-verified grey.)
- **Care reminders verified:** the row requests notification
  permission; `POST_NOTIFICATIONS` and `RECORD_AUDIO` both read
  `granted=true` on the phone, which is why tapping the row is a
  silent no-op — correct behaviour, not a dead row.
- **Translate retry, measured honestly:** two mobile-data attempts
  with the corrected flow (download dialog -> ML Kit queues
  WAITING_FOR_WIFI -> "Download on mobile data?" consent ->
  `downloadModel(isWifiRequired: false)` with a 10-minute budget).
  The first was interrupted by a device takeover at the 10-minute
  mark; the second ran a full 10 minutes in the foreground and the
  packs still had not landed (the download dialog returned). The
  app-side flow reads back correctly against the ML Kit API, and
  GMS emitted no diagnostics in logcat; on this phone/link the
  ~60 MB of packs simply do not arrive inside 10 minutes. First-time
  pack download on Wi-Fi remains the reliable path (the screen copy
  already says so), and everything else in the app works on mobile
  data. Recorded as an environmental limit, not passed off as fixed.
- **Diagnostics listening-language line fixed (`756b09c`):** it
  hard-coded `uiArabic: true` and so always reported "listening for:
  ar"; it now reads the real UI locale in `didChangeDependencies`.
  CI run `48901290336`: analyze+test and the signed release build
  succeeded (artifacts uploaded); the debug-APK job failed on a
  Maven Central HTTP 429 (rate limit) — infrastructure, not code —
  and was re-run.
- **Current `release-latest` (`756b09c`):** APK sha256
  `679fccf349bb3c71a0a669b2c9949a398b8b07da2584edffd1156c37a7b2912d`
  (341,922,353 bytes); AAB sha256
  `d4b259ab61dea6ba61f293a20c84746a048a958aeb610a7126326ea9da120906`
  (289,201,257 bytes), copied to `Desktop\app-release.aab` for the
  owner's Internal testing drag. This supersedes the `e3d6eef4...`
  AAB named earlier in this file.

### 2026-12-12 (later still): 1.2B hedge cancellation reproduced and fixed; read-aloud lag overlapped; model research delivered

The owner installed the latest build, switched to the 1.2B brain, and
reported: the freeze is gone, but answers arrived as the canned
"I am only a little puppy..." line after a long wait, and pronouncing
them took ~15 s with the send button busy. Reproduced live on the
phone with Diagnostics as the witness:

- The canned line was **not** a guard rejection. DiagLog read
  `chat: session rebuild (first)` 07:53:38 -> `session open
  (LFM2.5-1.2B-Instruct_int4, cpu, tools)` 07:53:53 ->
  `chat: hedge shown (no token in 25s)` 07:54:03. Session open alone
  took ~15 s, so the flat 25 s hedge patience (counted from send)
  expired before generation produced a token and cancelled a real
  answer the bigger brain was still writing.
- Fix (`f92b0d6`, test updated in `621050e`): patience is now sized by
  the active brain's tier (`LocalChatService.firstTokenPatience`:
  light 25 s, smart 90 s, genius 150 s), and the chat screen warms the
  session on open (`warmUpSession`) so load+prefill lands while the
  person is typing instead of after send.
- Read-aloud lag: the first utterance paid the worker isolate's
  one-time ~120 MB model load. `VoiceService.warmUpNatural()` now
  loads it at app start in the background (`voice: worker warmed` in
  DiagLog), synthesis of chunk N+1 overlaps playback of chunk N, and
  Supertonic threads went 2 -> min(4, cores). CI: analyze+test green
  (2,687 tests after the hedge-wiring assertion update); the debug-APK
  job flaked twice on Maven Central HTTP 429 while the signed release
  build succeeded both times; the rerun for `621050e` completed
  success. Current `release-latest`: APK sha256
  `453be208af4118eabbed1a8b99cfb8acef5adb0d47a1727b57a692872bdb1c17`,
  AAB sha256
  `e552e8338f50988b9bf5b79316c246973fa759df12a605f2098beadcb6ee878f`
  (289,212,918 bytes, copied to `Desktop\app-release.aab`).
- **Device verification of this build is pending:** the phone dropped
  off USB adb (`adb devices` empty) before the install step; the APK
  is downloaded and hash-verified locally, ready to install the
  moment the cable is back. Expected evidence then: a factual chat
  question answered by the model (not the hedge line), no
  `hedge shown` event, and `voice: worker warmed` in Diagnostics.

**Model research (owner-requested, delivered):**
`reports/أفضل نماذج هواتف خفيفة ذكية.md` (notes in
`research_notes/أفضل نماذج هواتف خفيفة ذكية/`), superseded where
evidence conflicted by the expanded capability-first round below.

**JSON-envelope leak + first-turn hedge race, fixed (`4abdba3`,
`badf42f`).** Owner screenshots (2026-12-12 16:00, build `453be208`)
showed the 1.2B wrapping answers in the tool-response shape stored in
its own history — `{"status": "success", "message": "The capital of
Egypt is Cairo."}}` plus prose — streaming raw mid-turn, and the
first two questions still ending in the canned line. Fixes:
`ReplyGuard.unwrapEnvelope` salvages the sentence inside such an
envelope (safety/language/echo checks still applied; envelopes with
no sentence field keep the toolCall rejection) and `clean` suppresses
a half-arrived envelope while streaming so scaffolding never flashes;
`_ensureSession` is single-flight, so the chat-open warm-up and a
quick first send share one native open instead of contending two.
Speech latency: sentences now speak **as they complete during
streaming** (`completedSentences` + a queued drain in `VoiceService`)
instead of waiting for the whole reply; only the unspoken tail speaks
at the end. Verified by 153 targeted tests + clean analyze + full CI
success (`48999363963`); on-device confirmation pending (phone USB
dropped during the session; builds installed without launch at the
owner's instruction). Current `release-latest` (`badf42f`): APK
sha256 `66a87a51fef7ecb469ac410f62fc2b88595cc767ed29c1d96890df354693b1d5`,
AAB sha256 `f23a04ea90837c37c14cd9dfe39e9db692b8992480d6a256e5dd21b0726b048d`
(289,244,109 bytes, on `Desktop\app-release.aab`). Remaining written-
reply speed levers are the brain itself (CPU tok/s) and the existing
Fast GPU inference opt-in; flutter_gemma 1.8.4 exposes no thread knob.

**Tools off on the conversation session; Home voice answers too
(`c89a344`).** Device Diagnostics on the owner's phone (2026-12-12
19:09) showed the real failure chain behind the remaining canned-line
answers: `action: rejected Noor` twice, then `chat: reply rejected
(toolCall), 334 chars` with leaked call prose (`start_breathing(...`,
`{"remember_fact": ...}`). The 1.2B with the native tool menu burns a
full rejected generation plus a retry on ordinary questions — the
230M lesson recurring on the bigger brain. The conversation session
now opens without native tools for every brain (chat actions return
later via a path that does not tax ordinary conversation), and the
session warm-up now matches the send session exactly (no rebuild
between them). Separately, speech addressed to the dog on Home (mic
button or its name — never overheard windows, which stay gated as
before) that is not a trick is now answered by the same brain as
Talk, spoken into the bubble over its head with a thinking bubble
while the first token is on its way; without an installed brain
(outside kids mode) the honest unknown-trick line remains. Verified
by targeted tests (153) + clean analyze + full CI success
(`49012231856`); on-device confirmation pending — the phone dropped
off USB adb before the install step, with the verified APK
(`fcc996f8...`) ready locally. Current `release-latest` (`c89a344`):
APK sha256 `fcc996f804b163379119e6b30d683fa4fb17c7d5730dd94f957a28084f3b4064`
(341,660,209 bytes); AAB sha256
`383d77602444597194ae4bd9de1ce6d564b2abb16f1dccfc1c1ae2a1cd2a9e56`
(289,074,567 bytes, on `Desktop\app-release.aab`).

**On-device verification of `c89a344` (2026-12-13 06:40):** installed
build confirmed running (Diagnostics build `c89a344`, 1.2B active).
Events: `voice: worker warmed` 06:40:46 (20 s after launch);
conversation session opened **without tools** 06:41:35;
`chat: model reply sent` 06:42:13 for "What is the capital of
Japan?" — a real prose answer, no JSON envelope, no hedge, no
rejection. Two residues, neither a crash: generation took ~38 s
(session open to reply sent; first-turn prefill on CPU dominates,
later turns reuse the KV), and the answer deflected ("I need more
info! ... talk about water") — the 1.2B confused by the long mixed
history including proactive pet bubbles. One
`throwaway completion failed (Bad state: Client shut down while
creating a conversation)` at 06:41:13: a throwaway (one-shot) session
creation raced the conversation open during warm-up and was shut
down by the plugin's single-client limit; caught and logged, turn
unaffected. Streaming-speech audibility was not captured (logcat had
rotated; speaker state on device unknown) — owner-ear check pending.
App closed after inspection per the shared-device rule.

**Voice download progress + backup export/import (`c3d8be5`).** After
the owner's factory reset wiped app data (voice files and enable flag
with it), the remaining voice gaps were closed: the "Natural Arabic
voice" download is one multilingual Supertonic-3 archive (Arabic,
English and 29 more languages in the same 123 MB — there is no
separate English file or button, by design; the settings copy now
says so in both locales). The download streams with byte counts and
the row shows the percentage (`naturalVoiceInstallingPercent`)
instead of an anonymous spinner. Settings gained voice backup
export/import through the system file dialogs, exactly like the brain
screen's model file picker: export zips the installed voice files to
a path the person picks; import restores from such a ZIP writing only
allow-listed names and refusing an incomplete backup whole (unit
tests cover the round-trip, the missing-file refusal, and path-slip
entries). A verified copy of the upstream archive also sits at
`Desktop\animai-models\sherpa-onnx-supertonic-3-tts-int8-2026-05-11.tar.bz2`
(SHA-256 `82fa96f9...`, matching the pinned manifest) as PC-side
insurance. Current `release-latest` (`c3d8be5`): APK sha256
`e45bfbbf566fa3e850f8bce3f68ed46912bfbcc19d1156056a146cbd04dc1fc5`
(343,839,433 bytes); AAB sha256
`b628ed150f1c3f231e3b06cca5d557e7c6cee5f068f6b9ff773d22b88ddc2e55`
(291,139,869 bytes, on `Desktop\app-release.aab`). On-device install
of this build is pending phone USB reconnect (APK downloaded and
hash-verified locally, ready to install without launching).

**GPU auto-probe: crashed once on device, self-healed to CPU
(`f31ebf0`, verdict-hardened in `76fc59c`).** The owner reported
replies still taking very long (written and spoken) and asked for
instant answers with voice during generation. Streaming-speech
(sentences spoken as they complete, `badf42f`) and the streamed voice
installer (`2f1b825`, fixing the freeze at 99% — the download itself
was fine; the in-memory unpack peaked past a gigabyte and the OS
killed the app) both landed. For generation speed, a crash-safe GPU
auto-probe (`f31ebf0`) tries the GPU delegate once on smart/genius
tiers: 'trying' persisted before the open, 'ok' after it. On the
owner's phone it segfaulted at engine creation (tombstone_24,
18:35:51 — the documented Mali/Adreno-class failure), and the next
launch converted 'trying' to 'bad' exactly as designed
(`chat: gpu probe died on a previous launch, staying on cpu`), then
answered on CPU with no tools and no rejection. Hardening in
`76fc59c`: a 'bad' verdict now overrides even the explicit Fast GPU
toggle (otherwise the toggle would crash-loop every chat open on
this device), and a preferences load failure no longer latches a
permanent CPU verdict. Current `release-latest` (`76fc59c`): APK
sha256 `b5b7a1cdb28b982705570d5242f8b242842cef8b136d200bbd2b1365e9a8a68f`
(343,872,201 bytes, installed without launch); AAB sha256
`3b722e6b9721beeb7acf8e715e6abab308be441d8986cffbfaf88b046c9f6d15`
(291,212,592 bytes, on `Desktop\app-release.aab`). Honest speed
ceiling on this phone: CPU int4 1.2B decode/pre-fill is tens of
seconds on first turns; GPU is unavailable (driver crash), so the
remaining levers are the smaller brain (fast, less accurate) or a
future engine with a working GPU path for this SoC.

**Stale-voice queue fixed (`f152bdf`); ready-made speed tools
researched.** Owner-reported: speech lagged so far behind generation
that the pet read the *previous* answer's text over the new reply.
Root cause in the streaming-speech queue: sentences only ever
appended, so a finished turn's unspoken sentences played over the
next turn, and a fast generation could backlog the voice minutes
behind the text. Fixes: `beginStreamTurn()` (stop + clear) runs at
every chat turn start and before a Home voice answer, and the
pending backlog is capped at 3 sentences (oldest unspoken dropped —
they were already read as text). Ready-made external solutions
researched per owner's direction (GitHub/web, not reinvented):
speculative decoding exists in flutter_gemma 1.8.4+
(`enableSpeculativeDecoding`) but only pays off with embedded MTP
drafters (Gemma 4 family), measured *slower* on GPU in llamadart's
Gemma 4 benchmarks, and carries a LiteRT-LM budget bug (draft tokens
count toward max_output_tokens) — not applicable to LFM2.5-1.2B.
flutter_gemma (incl. final 1.11.4) exposes no CPU thread knob at
any version. **llamadart** (leehack/llamadart) is the ready-made
engine upgrade: one Dart API over llama.cpp (GGUF) and LiteRT-LM
(.litertlm), with `numberOfThreads` and prefill-chunk knobs on both
backends; llama.cpp CPU decode measured ~2-3x LiteRT CPU on
Tensor-class silicon (Qwen3-1.7B 17.7 vs 6.7 tok/s, xebench), while
LiteRT GPU remains faster where the delegate works (it segfaults on
the test phone — see probe verdict above). Migration path fits the
existing ChatEngine seam: a LlamaDartEngine beside the current one,
GGUF files hash-pinned in the catalog exactly like .litertlm today.
Current `release-latest` (`f152bdf`): APK sha256
`e5fd7d4836be8dccc123b3b98834ffca20672f328c0a81bece236112a1ad1dea`,
AAB sha256 `3378975aaac97d7df9420aaf9fcb031fecf56fa2190b8b31e7d2dec3e3bdbb44`
(291,213,079 bytes). NOTE: the first download of this build fetched
stale CDN bytes (hash mismatch at identical size); deleted and
re-downloaded hash-gated — always verify sha256 before installing
or copying the AAB to the Desktop.

**Voice sentence-gap prefetch + llamadart engine spike (`367ecc7`,
`89ac645`).** Owner-reported after the stale-queue fix: long pauses
at every sentence boundary and speech not tracking the written reply.
Cause: each streamed sentence's synthesis started only after the
previous sentence finished playing. The drain loop now prefetches
the next sentence's first chunk while the current one plays (verified
by analyze + tests; owner-ear check pending). For generation speed,
the researched ready-made tool was adopted as a spike:
`LlamaDartChatEngine` (llamadart 0.28.0, GGUF via llama.cpp, 4
threads, thinking off) behind the existing ChatEngine seam — NOT yet
selected by AIService. Integration finding: llamadart's bundled
LiteRT-LM runtime duplicates flutter_gemma_litertlm's native library
names and fails native-assets verification; pubspec now restricts
llamadart to its `llama_cpp` runtime family only, which builds clean
locally and in full CI (analyze+test, debug APK, signed release all
green, run `49183377418`). Next phase: GGUF catalog entries with
pinned hashes, install flow, engine selection, on-device tok/s
comparison against LiteRT CPU on the owner's phone. Current
`release-latest` (`89ac645`): APK sha256
`530e6cff320e11d3278ace28f492742a6046959dc2494c915bbbf97abbe6c600`
(438,098,755 bytes — llama.cpp native libs included; installed
without launch 2026-12-14 01:42); AAB sha256
`4ef8183f33653fbd74ab3ea1befa439ec23f9cf3798b0b420c98d58cd0784878`
(355,511,256 bytes; Desktop copy follows its hash-gated download).

**Voice prefetch + llamadart phase 2 wiring (`367ecc7`, `89ac645`,
`541ea77`, CI fixes `4dbab6b`).** Owner-reported: long pauses at
sentence boundaries and speech not tracking the written reply. The
drain loop now prefetches the next sentence's synthesis while the
current one plays (`367ecc7`). The researched speed lever then
landed in two steps: a llamadart engine spike behind the ChatEngine
seam (`89ac645`; pubspec restricts llamadart to its `llama_cpp`
runtime family because its bundled LiteRT-LM runtime duplicates
flutter_gemma_litertlm's native library names and fails
native-assets verification), and the full GGUF wiring (`541ea77`):
Qwen3-1.7B-GGUF and LFM2.5-1.2B-GGUF catalog entries with HF-verified
sizes/hashes, streamed GGUF download with percent progress and hash
verification in LocalModelManager, activation persisted, AIService
selecting llamadart vs the plugin engine from the active brain, and
Brain-screen install/activate/delete/picker routing for .gguf. CI
caught three slips, fixed in `4dbab6b`: preflight rejected .gguf
URLs/files, the Qwen GGUF pin was one hex char short of the HF
ETag, and the GGUF directory scan threw where path_provider is
unavailable in unit tests. Current `release-latest` (`4dbab6b`):
APK sha256 `37ea19802b6a8a3b72bab0675ed7c50d06642db3c5cbe4ed97aa814dae8b5466`
(445,389,635 bytes); AAB sha256
`0b5957a01bcf66136d4033cc9f0598584c6142fc53c3650b8b1a4c05bf5705b9`
(361,586,978 bytes). Install of this build on the phone is pending
USB reconnect (APK downloaded and hash-verified locally). Promotion
gate remains on-device tok/s: install a GGUF brain from the Brain
screen and compare reply latency against the LiteRT path before
any default switch.

**GGUF phase 2 verified on device (`541ea77` + CI fixes `4dbab6b`).**
The owner downloaded Qwen3-1.7B-Q4_K_M.gguf on this PC (hash-gated,
SHA-256 `b139949c...` matching HF) and it was pushed to the phone's
Download folder and installed from the Brain file picker
(`brain: file installed`, Diagnostics 19:23:09), which copied and
hash-verified it into the GGUF directory and activated it. First
llama.cpp session: `session open (qwen3-1.7b-gguf, llama.cpp,
threads 4)` 19:25:42, `chat: model reply sent` 19:26:22 — a correct
one-sentence factual answer ("The capital of Japan is Tokyo.") with
no hedge, no rejection and no framework/async errors recorded. The
Brain screen's "Current brain" pill still names the plugin model
(cosmetic: it reads the plugin spec, not the GGUF selection; chat
itself runs on llama.cpp). First-turn latency is dominated by model
load/prefill on CPU (~40 s open-to-reply here, comparable to the
LiteRT first turn); steady-state decode advantage is the xebench
class gap (llama.cpp CPU ~17.7 tok/s vs LiteRT CPU ~6.7 tok/s for
this model on Tensor-class parts) and follow-up turns on the warm
session. Natural voice reinstalled by the owner the same morning
froze at 99% on the old build; the streamed installer (`2f1b825`)
completed it cleanly and Diagnostics shows `voice: worker warmed`.

**Activation truth fix (`98449d7`).** Owner-reported: the GGUF
card's "Use this brain" changed nothing on screen and the pill kept
naming the old LiteRT model, even though chat was already running on
llama.cpp. Reproduced on device: both labels (Brain pill/card
Active state, Diagnostics "Active model") derived from the plugin
spec alone, which a GGUF selection never updates. One persisted
choice now drives everything: the GGUF selection in preferences
wins when set; activating or installing a plugin brain clears it
(manager-side, both paths); `AIService.modelChanged()` syncs the
engine to the persisted choice before invalidating, so no call site
can leave engine and selection disagreeing; Brain pill/cards and
Diagnostics read the effective engine (`localChat.activeModelId`).
GGUF cards also report their real runtime (llama.cpp) instead of
LiteRT-LM. Current `release-latest` (`98449d7`, CI green after a
Maven-429 rerun of the release job): APK sha256
`073980a53a19282b5aa84ac686c84b18dd7a6c18aa5670c1fa2193b5318f8df3`
(445,389,635 bytes, downloaded and hash-verified locally; install
pending phone USB reconnect); AAB sha256
`2ccba879d4bde838f6234140b54f57afe75ef6c98cd590a597fbef3ee7bc7bf1`
(361,591,620 bytes; Desktop copy follows its hash-gated download).

**Device freeze hardening (`bd6e7ff`).** The owner reported the
phone frozen solid (ANR storm 2026-12-15 05:54, load average ~30, no
reboot — uptime continuous, no new tombstone). streamed speech
synthesises while the brain generates, and both ran at full thread
counts against each other (llama.cpp 4 + sherpa 4 + LiteRT/UI).
Hardening: service-side generation watchdog (no token within the
tier hedge window stops the native generation from inside the
service, DiagLog-recorded), llama.cpp threads 4 -> 3, sherpa threads
capped at 2. Verified by analyze + targeted tests + full CI success
(`49474076590`). Current `release-latest` (`bd6e7ff`): APK sha256
`a49fede0a3c8883911607419de4f28d0f29bff8f93b1746bf3e0267c6aae3ebb`
(445,389,635 bytes, installed without launch 2026-12-15 08:04, app
then closed per the shared-device rule); AAB sha256
`a6e5dadf06f9e2430e86a081a2dd3084d8fd3f078e5078c660200f5c2bb6084f`
(361,594,241 bytes, hash-verified copy on `Desktop\app-release.aab`).

**Ready-made speed tuning adopted (`bc953da` + clause streaming).**
Researched upstream instead of reinventing (llamadart
performance-tuning guide, sherpa-onnx issue #3813, independent
Supertonic benchmarks): Supertonic diffusion steps 8 -> 6 (~1.4x
synthesis, quality floor other shippers settled on; below 5 the voice
turns metallic), llamadart generation flushes every token piece
(`streamBatchTokenThreshold/ByteThreshold` 1 instead of defaults
8/512, which batched native output before the UI and speech queue
could see it), and streaming speech now also closes a speakable unit
at clause punctuation (`,`/`،`/`؛`/`;`/`:`) once the clause reaches
20 characters — first audio no longer waits for a long first
sentence to end, while short clauses still ride along to the full
stop and digit separators ("1,000", "3:30") never split
(`completedSentences`, 4 new unit tests). Speculative decoding was
checked and rejected for this app: it only pays with embedded MTP
drafters (Gemma 4 family), measured *slower* on Android GPU/CPU in
llamadart's own Pixel runs, and draft tokens eat the output budget
in LiteRT-LM (issue #2816); the LFM2.5 target it would draft for has
no verified drafter file. llamadart 0.28 -> 0.30 was also checked:
0.29/0.30 keep the same llama.cpp v1.1.1 baseline and their only
native change is a KleidiAI F16-matmul dispatch fix (this app runs
Q4_K_M), so the upgrade is churn without a measured gain. The
`bc953da` build was downloaded and hash-verified but superseded
before install by the clause-streaming build (`b355cca`). That build
was installed on the owner's phone 2026-12-15 13:28 (install -r, data
preserved; APK sha256
`1fd80e60579ab1c0884e448726793a8406936807a811ae650ba1a5219af20af3`,
AAB sha256
`d6e59fdd669e124f35298fa525f276092745c2e6a2b3527278fa3a138450a27b` on
Desktop) and measured with read-aloud ON: fixed prompt "What is the
capital of Japan? Answer in two short sentences." showed the typing
bubble at the +3 s poll and the complete reply
("The capital of Japan is Tokyo. It's a big city with lots of
culture and fun!") with the send button restored at the +7 s poll —
send-to-complete under 7 s including speech synthesis contention.
An Arabic fixed prompt answered correctly in Arabic with a comma
clause ("عاصمة اليابان هي طوكيو، وهي مدينة نابضة بالحياة. ...");
its timing poll was lost to a uiautomator dump failure, so no
number is claimed for it. The owner then took the phone himself
(new messages appeared that no inspector sent), so the inspection
ended with a Home hand-off; he closed the app himself afterwards.
Owner verdict on that build: text fast enough now, but speech still
lagged the writing and paused at punctuation. Root cause found in
the streaming queue: a separate playback chain per sentence raced
the single player, every chunk paid a player stop() before starting,
and first audio waited for a >=20-char clause. Fixed by one
continuous drain loop per reply (next clause synthesised while the
current plays, chunks back-to-back with no stop() between, per-chunk
system-voice fallback, explicit end-of-reply close) and by lowering
the clause floor to 14 characters. Audibility of the new loop is
the owner's ear check on the next install — not yet verified.

**Adaptive llama.cpp threads (big-core sizing).** The owner's phone
is a Realme C65 (Helio G85: 2× Cortex-A75 + 6× Cortex-A55, confirmed
on-device via adb: `cpu_capacity` 516×6 + 1024×2, max freqs 1.8GHz×6
+ 2.0GHz×2). The previous fixed 3 threads put one ggml compute thread
on an A55, stalling every per-operation barrier. `LlamaDartChatEngine`
now sizes threads from the scheduler topology (capacities, freq
fallback at a tighter ratio, clamp 1..4; unverifiable hosts keep 3),
which selects **2 threads on this phone**. The continuous speech loop
build (`311a0c9`) was installed 2026-12-15 18:08 (APK sha256
`dda4f789172e8bdb2eb72db392d463d7f7bd3ce7189b555db314822bbda34e0b`,
AAB sha256
`f29a3287507f924d8c46a300e721b3872ecc6f038890d88d641bf41455ef4b36`
copied to Desktop) but its audibility and the 2-thread timing are
the owner's checks on the next free window. Note: one v20 download
loop spun for hours on a mistyped hash pin in the download script
(5 chars dropped); the file itself was correct and verified against
the live GitHub digest before install.

**v22 reverted at the owner's verdict; Piper added on the v21 base.**
The owner judged `614b8ca` (prefill pool + Home warm-up + clause
floor 10) not successful and asked for the previous build back, so
it is reverted whole. On that v21 base, an optional **Piper fast
voice for streamed chat** is added: VITS piper ar_JO-kareem-medium
(Arabic) and en_US-lessac-medium (English) via sherpa-onnx, hash-
pinned streamed installs (download or from a device file), used by
the streaming-speech loop only — Supertonic still speaks one-shot
lines. License note recorded for the owner before building: the
piper-voices Hugging Face cards tag both models MIT, but the Lessac
recordings behind lessac are historically non-commercial and
espeak-ng phonemization is GPL-3.0; the voices are therefore
runtime-downloaded (never bundled in the AAB) and inert until the
owner installs them. Audibility/quality verdict is the owner's ear.

**v21+Piper installed; owner reports three defects, two fixed.**
The revert+Piper build (`fbf6ea3`) was installed 2026-12-16 08:27
(APK sha256
`407ea813ff882d2864cc9b3bca4e0eded6b16d90ba34429fcbe5f962d371bd30`,
AAB sha256
`27686016690cb19d9f67cc70ed92c66f24bcbad6963b8a1819a56f0ac02982eb`
on Desktop; both Piper tarballs also pushed to the phone's Download
folder and kept on the PC Desktop). Owner then reported: (1) with
Supertonic off and Piper Arabic installed, one-shot pet speech still
used the old system voice — `_tryNatural` never tried Piper, now
fixed by `_startPiper` ahead of `_startNatural` on the same
overlapped chain; (2) no sound at all after enabling the new voice —
same root cause plus no Arabic system voice on the phone (the
`tts_no_voice` path), now covered by (1) with per-chunk fallback
and DiagLog events if Piper synthesis itself fails on device;
(3) the Qwen3-1.7B-GGUF choice did not survive a restart —
`restoreChosen()` re-activated the plugin record through
`activate()`, whose explicit-switch side effect clears
`gguf_active_file`; startup rehydration now returns early when a
GGUF choice is persisted (regression test added). On-device
audibility of Piper itself remains the owner's ear check.

**Expanded model research (owner-requested redo, delivered):**
`reports/نماذج هواتف موسعة القدرات.md` (notes in
`research_notes/نماذج هواتف موسعة القدرات/`). Broad scope per the
owner's correction: capability frontier per size class (reasoning
latency economics quantified — thinking off by default for chat,
capped opt-in only), tool-calling reality (usable ≤2B: Qwen3-1.7B and
LFM2.5-1.2B only), shipped-KV context caps (1,280-4,096) vs native
claims, NEW capabilities ranked by value/MB (vision: SmolVLM2-500M
346 MiB Apache-2.0 or LFM2.5-VL-450M 388 MiB under the $10M cliff;
offline Arabic ASR: Moonshine-Base-ar sherpa 135 MB, determinism win
not a proven WER win; retrieval upgrade deferred), and community
proven models (Falcon-H1-Arabic-3B blocked by gating/license/no phone
file; HALA-1.2B excluded CC-BY-NC; NileChat-3B dialect proof with a
Command R+ teacher-license trap; SmolKalam as a training recipe, not
weights). Tiered adoption: LFM2.5-1.2B int4 conditional primary,
Qwen3-1.7B clean-license GPU tier, Qwen3-0.6B budget, Gemma4-E2B/Qwen3-4B
stretch only. All sizes HF-API-verified 2026-12-12; unverified vendor
claims flagged as such in the report. Headlines: no single
≤1 GB model wins Arabic quality + CPU speed + clean license at once.
Recommended adoption is tiered — LFM2.5-1.2B int4 (701.9 MiB) as the
conditional primary (only CPU-viable smart pick at ~31 tok/s on a
Pixel-8a-class phone, Arabic named as a core language but no published
Arabic benchmark for 2.5, and an LFM Open License cliff at $10M
revenue entity-wide); Qwen3-1.7B wi4b32 (931.9 MiB, Apache-2.0) as the
clean-license long-term pick (best measured Arabic ≤2B: ArabicMMLU
49.7%, but GPU-specialist — ~6.7 tok/s CPU-only); Qwen3-0.6B wi4
(327.6 MiB, Apache-2.0) as the low-end entry; Gemma4-E2B (2468 MiB,
Apache-2.0) only as a stretch tier after on-device Arabic proof.
Unofficial `.litertlm` mirrors add nothing new (byte-identical copies;
conversion never launders the base license). The report also records
what the app must enforce itself regardless of model (few-shot simple
Arabic, admit-uncertainty, echo/repetition guards, temperature
0.1-0.3 for factual kids' questions vs the current 0.5, KV-cache caps
on litertlm builds) and a concrete on-device verification plan
(hash-pin every file, measure TTFT/tok/s/RSS on the real phone).


**v25 (898f387): Piper no-sound root cause fixed; TTS silence tightened.**
CI run 50010345972 succeeded (Analyze and test, debug APK, signed
release APK and AAB). Live release-latest body: Signed release from
898f387 - CI run 50010345972. APK 456123931 bytes sha256
5b48ccc75077dec2021b301b3018fba2a6eb38f5851ce373886093c05b1c4694
downloaded and verified locally (sha256 match, ZIP 1958 entries no bad
entry, arm64/armeabi-v7a/x86_64 libpiper_phonemize_core.so plus espeak
assets present). AAB 371427388 bytes live digest sha256
3842cb7fc07ecbea0a2b409c781260f4450f065e65bcf435842be94918e5eb69
(live digest only; not downloaded locally, NOT copied to Desktop, NOT
uploaded to Google Play).

Root cause of both Piper voices producing no sound: sherpa_onnx 2.0.4
dropped its embedded espeak-ng/piper-phonemize frontend (PR #4055) and
ignores Vits dataDir; raw text sent to VITS returns 0 samples. Fix:
added piper_phonemize 1.6.1 (GPL-3.0; bundles native phonemizer and
~17.99 MB espeak-ng-data Flutter assets), initialize it from the voice
directory's espeak-ng-data, phonemize each chunk with the voice's
espeak voice (ar / en-us), and call
generateWithConfig(text: '', phonemeCodepoints: ...). Installed check
now requires phontab/phondata/phonindex/intonations.

Local Windows synthesis probe (PC, NOT the phone): raw-text AR and EN
returned 0 samples with the native error; phonemized AR returned
121171 samples (5.50 s, maxAbs 0.4845, rms 0.0659), EN returned 80896
samples (3.67 s, maxAbs 0.6287, rms 0.0861). Supertonic probe on the
same 52-char Arabic sentence found 300-600 ms leading silence, ~300-340
ms gaps at comma/question mark and 500-700 ms trailing silence even at
silenceScale 0.0 (trailing/leading remain model output). Added
voice_pcm.dart tightenSpeechSilence: deterministic trim to 20 ms lead,
50 ms tail, internal quiet runs capped at 130 ms, applied to both Piper
and Supertonic WAVs before playback; 4 unit tests cover trimming,
short-gap preservation, silent input and noise floors. Targeted tests:
87 passed (voice_pcm, piper_voice_manifest, natural_voice, voice_turn,
voice_language); targeted analyze: No issues found.

Device status: phone was not connected (adb shows no devices) for the
whole post-build verification window. The 898f387 APK was NOT installed
on the phone and Piper/Supertonic audibility, latency and pause length
on the Realme were NOT verified. Pending owner reconnection and phone
test; Play upload remains blocked until owner approval.

**v26 (d6d84c5): startup ANR fixed; one fast voice resident.** CI run
50045269988 succeeded (Analyze and test, debug APK, signed release APK
and AAB). Live release-latest assets: APK 456123931 bytes sha256
243ef2660c7bd885f8894e8efb61e3d1df6847fd120d98f872e4a143f657a566,
AAB 371422700 bytes sha256
7fb40761a8899f7f427180f02f83237e55ff410fd956230332a323fa1b74e610
(live digests; AAB not downloaded, NOT copied to Desktop, NOT uploaded
to Google Play).

Owner report: after installing the 898f387 APK the app and its screen
froze completely. Root cause proven from
`dumpsys dropbox --print data_app_anr` (entry 2026-12-17 11:16:44,
pid 14548): RssHwmKb 2,495,220 and VmSwapKb 2,253,192 on a 5,747 MB
device with ~200 MB free; psi memory full avg10=19.95, io full
avg10=40.78; two DartWorker threads hot inside llama_decode/ggml
(utm 11197 and 6432); InputManagerService blocked 16 s, so input
dispatch timed out after 10,069 ms waiting for FocusEvent. Killed with
reason=6 (ANR). An earlier 2026-12-15 ANR of the same app shows the
same pattern at RssHwmKb 2,902,456, so the pressure predates Piper,
but warming both fast voices at startup next to the natural voice and
the language model is what tipped it over.

Fix: removed the warmUpPiper() call from main.dart and deleted the
method from voice_service.dart; PiperVoiceEngine._prepare now frees
every other voice's OfflineTts before loading, so exactly one Piper
model is resident and switching language reloads in about a second.
warmUpNatural() is unchanged. Targeted analyze: No issues found.
Targeted tests: 10 passed (voice_pcm, piper_voice_manifest).

Device status: the phone is disconnected from adb (no devices) so the
d6d84c5 APK could NOT be installed and the freeze, Piper audio and
Supertonic latency/pauses remain UNVERIFIED on hardware. Pending owner
reconnection; Play upload stays blocked until the owner tests the APK
on the phone and approves.

**v27 (f26e482): three owner-reported defects fixed at their cause.**
CI run 50141362332 on f26e482: success (Analyze and test, debug APK,
signed release APK and AAB, every ABI proven whole, release certificate
proven). Live release-latest assets at the time of writing: APK
456140543 bytes sha256
89e1049fe50af77cc502034b3333cdbc3e0ef1a99cc102423d6e047e3df6cd0b,
AAB 371437470 bytes sha256
eef2467d77c965498c6e97cdae79fca76d492278d0588803807ec9e4d745ba1a
(live digests; any docs-only push after this entry rotates them again,
the code commit is still f26e482. AAB not downloaded, NOT copied to
Desktop, NOT uploaded to Google Play.)

1. Arabic voice slow and wrong harakat. New ArabicSpeechText
   (lib/ai/arabic_speech_text.dart) normalises text before the Piper
   phonemizer sees it: tatweel, ZWNJ/ZWJ/BOM, word joiner and bidi
   marks are dropped, Arabic-Indic (U+0660-U+0669) and Persian
   (U+06F0-U+06F9) digits become ASCII so espeak-ng's number rules run,
   and the space Arabic habitually puts before its own punctuation is
   collapsed. Harakat are deliberately KEPT: they are the one thing in
   the text that improves espeak-ng's pronunciation, and stripping them
   would have made the sound worse while looking like a fix. The Arabic
   path then gets a 1.12 speed offset applied on top of the user's rate;
   English is untouched. 8 unit tests cover the normaliser.

2. Voice-language picker confusing. Arabic and English are pinned above
   the list and the other 29 languages live behind a collapsed "More
   languages" row, so the common case is one tap from the top instead of
   a scroll through thirty rows. The list stays complete, the "phone
   voice reads this" mark is restored for languages the downloaded voice
   cannot say, and every row now shares one shape. 7 widget tests,
   including one that asserts both app languages are reachable without
   expanding anything.

3. 230M model answering with generic refusals. Confirmed the string is
   the model's own assistant template, not app code. Three changes:
   ReplyGuard rejects the template ("As an AI language model, I don't
   have personal preferences", plus the Arabic shapes) and three-in-a-
   row sentence loops, each with its own rejection reason so the
   diagnostics log names which fired; the system instruction now names
   the banned sentences instead of only saying "never be an AI"; and the
   GGUF engine raises the repeated-token penalty from the 1.1 default to
   1.3 over 128 tokens, because at 1.1 the 230M emitted the same
   sentence two or three times in one short reply.

Note on the Arabic detector: the first version of the refusal patterns
used `نموذج لغوي` unanchored, which would have rejected a correct answer
to "what is an AI?". It is now anchored on "أنا". The reply_guard suite
caught it.

Verification: targeted flutter analyze clean on all nine touched files;
89 tests in the touched suites and 173 in the voice/chat regression
suites pass.

Device status: the f26e482 APK has NOT been installed on the phone and
none of the three fixes is verified on hardware -- adb reported no
connected device for the whole post-build window. Pending the owner
reconnecting and testing the APK; Play upload stays blocked until the
owner approves.

**v27 device install (correction to the paragraph above).** The f26e482
APK (456140543 bytes, sha256
89e1049fe50af77cc502034b3333cdbc3e0ef1a99cc102423d6e047e3df6cd0b) was
downloaded on the PC, hash-checked, signature-checked
(CN=Rafiq AnimAi, cert SHA-256
a1fcf2df617d7231c7d5d05b36c95973170c06cd7f4a831ae6c6e7ecfe6b747e,
package com.animai.rafiq, versionCode 8, versionName 3.1.2, minSdk 26,
targetSdk 36, arm64-v8a + armeabi-v7a + x86_64) and installed with
`adb install -r` at 2026-12-17 22:27:46 on IR7X5DJ7KZGEHMS8. The install
launched the app (the phone's package manager opens an updated app);
the assistant force-stopped it immediately so the device was handed back
clean, before any test ran. So: the APK is on the phone, but the three
fixes are still NOT verified on hardware -- the owner has to run them.

The a23599f push (this documentation only) rebuilt release-latest, so the
live digests are now APK sha256
c33b891f8d8f025f2c24f40dd9bfa0da5805be4015f462a1a70c8164f8bf196f and
AAB sha256 32897c73a091d0de1f6b09c8568f0fd790acf945321f4d69ac7316ed8b99effd.
Same source as f26e482; the phone holds the f26e482 build.

Note for the release step: versionCode is still 8 / versionName 3.1.2
across v26 and v27, so three different builds currently share one
version number and are told apart only by digest. A version bump belongs
with the next publish, not with this fix set.

**v28 (ee4cf40): the app can now do a real adult task, and no longer
pretends a phone is a toy.** Batch one of two owner-approved blocks: the
file work, with the lightness pass still to follow. Nothing below is
verified on hardware — see the device status at the end.

What it does: Settings → "Search my files", or the assistant asked
"ابحث في ملفاتي عن فاتورة الماء", opens one screen that can pick a folder
in Android's system picker, search it by file name or by the text inside
each file, and read any hit through the same reader used for imported
documents. Imported text is stored, not a copy of the file: the person
already owns the original, and `materialise`'s temporary copy is deleted
whether the import worked or not.

Access is SAF by default and full access opt-in, both real:

- **SAF** — `rafiq/files` (`pickFolder` returns a record so "cancelled" and
  "this platform has no picker" are distinguishable; `roots`, `forget`,
  `search`, `materialise`). A grant covers one subtree, survives reboot,
  and nothing in the app can widen it.
- **All files** — `rafiq/permissions` (`allFiles`, `requestAllFiles`,
  `openAllFiles`), `MANAGE_EXTERNAL_STORAGE` declared and reachable only
  through an explain-first switch in Settings. The switch renders Android's
  own answer, never a stored flag, and turning it *off* opens the app's
  entry in the system all-files list rather than requesting it again —
  below Android 11 the request call *grants*, which would be the opposite
  of what the person just asked for. `READ_EXTERNAL_STORAGE` is declared
  with `maxSdkVersion="29"` for Android 8–10.

Defects found and fixed inside the batch, each of which would have shipped
as a user-visible bug:

1. **Isar offsets.** `Document` gained three columns. Named `zFolder` /
   `zzModifiedAt` / `zzzTextChars` they sort between existing columns,
   because Isar orders properties by database name and `zFolder` sorts
   *before* `zTags` — every row stored by v27 would have kept its bytes but
   changed its meaning. Renamed to `zz` / `zzz` / `zzzz` so they sort last,
   and `build_runner` regenerated and checked: the generated property list
   now ends `…zTags, zzFolder, zzzModifiedAt, zzzzTextChars`.
2. **Split Arabic characters in the text walk.** `FileArchive.scan`
   decoded each 64 KB read on its own, so a three-byte Arabic letter on the
   boundary became two replacement characters and any word containing it
   could never match — in the walker whose main purpose is Arabic search.
   The carry is now bytes (12 bytes, the longest UTF-8 sequence) and the
   decode happens once over the kept tail.
3. **`String.fromCharCodes` on plain text.** Byte-per-character decoding
   turns Arabic UTF-8 into mojibake, which reads as a corrupt file rather
   than a bug in the reader. Now `utf8.decode(allowMalformed: true)`.
4. **The search offered formats the reader refused.** The walk lists txt,
   md, csv, json, log, rtf, html, htm, xml, srt and vtt; the extractor
   accepted only some of them, so the list could show a hit that imported
   as "no readable text". The extractor now accepts the same set.
5. **Duplicates.** Matching on name and folder alone would have called a
   picker-imported `report.pdf` the same document as one at the root of a
   granted folder. The platform URI is checked first; name-within-folder is
   the fallback for providers that hand out a new URI after a re-grant.
6. **One row writer.** The archive had its own copy of the row shape
   (`encodePages`, `_kindName`); it now goes through
   `DocumentStore.saveFile`, which is the only place that knows what a
   `Document` looks like.
7. **Red for "nothing matched".** "Nothing matched in the folders you
   added" is an answer, not an error. Note text and severity are now set
   together so a non-error can never be painted as one.
8. **Stale permission on a stacked screen.** The search re-reads
   `allFiles` on every run instead of trusting the value read when the
   screen opened, so granting full access in Settings behind this route
   takes effect on the next search.
9. **`materialise` lost the extension.** The cache copy is now named after
   the original file, because the extractor chooses its parser from the
   suffix.

Also removed rather than left unused: Kotlin `pickFile`, `outline`,
`collectChildren`, `pendingFileResult`, `fileRequestCode`; Dart
`pickFile()`, `ArchiveHit.sameFileAs`, `DocumentArchive.fromFolders`; and
the ARB key `archiveAllFilesDesc`, which no screen read.

Verification: `flutter analyze` clean on the seven touched Dart targets
(493.9 s), `dart format` clean, `flutter gen-l10n` regenerated with ARB
parity checked both ways (1,078 keys each, zero missing, zero extra), and
21 tests in `test/document_extractor_test.dart` pass — including the three
new ones: a searched `.csv` imports with its text, Arabic survives the
decode, and one invalid byte does not fail a readable file.

Device status: none of this has run on a phone. The SAF picker, the
all-files page, the walk over a real provider and the RTL mirroring are
all unverified on hardware. The v27 APK on the phone predates this
commit. Play upload stays blocked until the owner tests the APK and
approves.

## Post-v28 ledger (8bf70ad … 59886b2)

Five commits after the v28 batch, in order, each pushed and built by CI:

| commit | what it changed | CI |
| --- | --- | --- |
| `8bf70ad` | a found file can be opened or shared from the search result without importing it (`rafiq/system` `openFile`/`shareFile`, `share_paths.xml` cache path, `test/system_file_handoff_test.dart`) | green |
| `0ac3617` | the mixture notices: "nothing new" and "all already there" are separate sentences instead of one wrong one | 50295112412 green |
| `5751ad5` | archive byte cap and truncation notice, provider-walk hardening, cross-walk-only dedupe, lazy list build, `pet_action` fix | 50315140998 green |
| `f95c086` | Piper model is unloaded when the voice is removed, the natural warm-up is skipped when Piper will speak, backup imports are byte-capped, the hand-off cache is pruned | 50325759300 red (one unused import) |
| `c06fb99` | `initState` no longer reads context, the empty-match notice is honest, citations accept Arabic-Indic digits, the translate screen checks `mounted` after its dialogs, a VPN on cellular still offers mobile data | 50328983037 red (one test helper) |
| `59886b2` | scanned PDFs are read through Android's own `PdfRenderer`; busy state is held across the whole receipt check; the Piper manifest test creates its folder | 50338648362 green |

The two red runs were repaired in the next commit, not skipped: the unused
`dart:ui` import in `voice_service.dart` (test-built, so `f95c086` never
produced an artifact) and `test/piper_voice_manifest_test.dart`, whose
`writeInstalledFiles` helper wrote inside a directory only an earlier test
had created — the test failed on the CI runner's clean `/tmp`, not on a
machine where the folder happened to survive.

### Scanned PDFs (59886b2)

The old path promised something it could not do: a PDF with no text layer
was reported as "a picture", the import screen offered to read it, and the
reader handed the `.pdf` to Tesseract — whose Android plugin calls
`baseApi.setImage(File)`, a leptonica image decode that does not accept PDF.
Every such read ended in "that file could not be read" after a dialog that
had just said it could.

Now a PDF goes through `rafiq/pdf` → `rasterPdf` in `MainActivity.kt`:
`PdfRenderer` opens the file, each page is drawn onto a white ARGB bitmap
(1800 px wide, height capped at 4200 px, ~216 dpi), JPEG-encoded into
`cacheDir/pdfocr`, and read by the same Tesseract model as a photo. Choices
that matter:

- **No new dependency.** Android's framework renderer already ships in every
  device the app supports; adding a PDF rasteriser would have grown the
  APK, which is the thing this release is trying to shrink.
- **A page limit, stated.** 20 pages per read, and when the file is longer
  the screen says how many pages were left (`documentScanPartial`) instead
  of returning a shorter document silently.
- **Cleanup on every path.** Page pictures are deleted in a `finally` per
  page, a failed run deletes the ones it wrote, and a crash is covered by a
  24-hour sweep of the same folder at the next call.
- **Blank pages are skipped, not numbered away.** A page whose read is empty
  is dropped but the pages after it keep their printed numbers, because a
  citation has to name the page a person can turn to.
- **A locked file says so.** `PdfRenderer` throws `SecurityException` for a
  password-protected PDF; that is mapped to `documentPassword`, not to
  "unreadable".
- **One model resident.** Each page is read through the same single-language
  call, so the 20-page loop does not swap models between pages.

`test/pdf_ocr_test.dart` replaces both platform channels: page numbers,
the truncation count, temporary-file deletion, all-blank pages, an unshipped
language (refused before anything is rendered), a renderer failure, a locked
file, and a script-mismatch suggestion.

Also in the same commit: `_checkReceipt` now returns while busy and keeps
`_busy` set through the reading and the confirmation dialog (it used to
clear it right after the photo, so a second import could start on top of the
first read), `_import` reports a picker or store failure instead of throwing
into the zone, `_confirmDelete` refuses while busy and checks `mounted`
before removing, and `_readAndRoute` catches a tessdata or store failure.

**v29 (audit pass 2): 27 defects found by reading the whole tree again.**
Full second pass over every screen, service and Kotlin file after v28. Each
item below was read at its call site, not inferred from a diff; the false
positives are listed too, because "checked and clean" is what makes the next
pass cheap.

Platform and process edges:

1. **A widget tap that cold-starts the app did nothing.** `rafiq://feed` was
   routed in Dart, but the click stream `home_widget` exposes only carries a
   tap that arrives while the engine is already alive. `_onLink` in `app.dart`
   now also bumps `widgetFeedRequestProvider`, which the home screen listens
   to, so a tap that starts the process lands on the feed too.
2. **Reminders fired at the wrong hour outside UTC.** `flutter_local_notifications`
   resolves its clock through the `timezone` database, which cannot read
   Android's abbreviated zone name ("CET"). `rafiq/system` gained `timeZone`
   (`java.util.TimeZone.getDefault().id`), `TimeZoneStore` caches it, and
   `NotificationService.init()` awaits it before scheduling anything.
3. **A folder that survives reboot was reported as temporary.** The picker's
   persist result was dropped, so a re-granted folder said "temporary" while
   the grant was actually durable. `pickFolder` now returns
   `"persisted"`, `ArchiveRoot.persisted` carries it, and the screen shows
   `archiveFolderTemporary` only when it is genuinely not durable. The note
   is no longer wiped by a background root reload.
4. **Two waits could answer twice.** A pending folder, storage or
   activity-permission result left dangling when the activity was destroyed
   is now answered from `onDestroy`; Flutter no longer holds a channel
   callback that can never arrive.
5. **`dial` trusted whatever it was given.** The number is now reduced to
   digits, `+`, `*` and `#`, needs three digits, and is URI-encoded, so a
   model-produced string cannot change the meaning of the `tel:` intent. A
   bad number returns `BAD_NUMBER` instead of opening an empty dialer.
6. **The alarm was set to light every screen.** v28 removed
   `showWhenLocked` / `turnScreenOn` from the manifest because those
   attributes applied to the whole activity; the alarm then had no way to be
   seen on a sleeping phone. `wakeScreen` on `rafiq/system` sets and clears
   the flags at runtime, called from `AlarmScreen.initState` and `dispose`
   only.
7. **Two frames of words were dropped on every microphone stop.** The audio
   thread drained nothing between `running = false` and `record.stop()`, so
   ~30 ms at the end of the phrase was lost — exactly the phrase that
   triggered the wake word. `CallListener` now drains non-blocking into the
   ring before stopping.
8. **No battery reading when the sticky broadcast was absent.** `WorldSense`
   asked `BatteryManager` directly as a fallback, so the pet still reacts to
   a charging phone after a process restart.

State, purchase and schedules:

9. **A subscription could stay live past expiry.** `in_app_purchase_android`
   0.5.3's `PurchaseWrapper` has no `expiryTimeMillis`, so `_stillLive` reads
   `originalJson` out of `verificationData.serverVerificationData`.
10. **A purchase was recorded before the platform completed it.** Order is
    now complete-then-record, and a verify error calls `refreshEntitlement`
    instead of silently keeping the old answer.
11. **A reminder scheduled in the past fired immediately.** `scheduleOnce`
    now returns a bool and refuses a past time; the hourly medicine series
    starts at the next real slot.
12. **A care slot could be shown for the wrong hour.** `_slotFor` in the
    medicine screen computed from the wall clock twice and could land on a
    different slot than the one being read; it is computed once.
13. **The floating button started without its notification permission.**
    `floating_service` requests `POST_NOTIFICATIONS` before starting the
    overlay, and positions by pixel ratio rather than raw pixels.

Screens:

14. **The chat hedge timer survived a dispose.** Cancelled in `dispose`, and
    the timer callback re-checks `mounted`.
15. **The alarm greeting could be started twice.** `_waking` gates
    `_wakeUp()` before its first await.
16. **Learn's "next" set state after a pop.** `_next` now checks `mounted`.
17. **Brain's install and activate could overlap.** `_activate` refuses while
    busy and re-checks `_busyId` after the confirmation dialog.
18. **The wait screen announced its end more than once.** `_finishedAnnounced`
    latches, reset in `_start` / `_stop`.
19. **"About N more days" ignored experience.** A stage needs both age and
    XP; the row now shows a countdown only once the XP is actually there,
    because "about 20 more days" at 6,000 XP short is simply false.
20. **The weekly sentence repeated a tool.** Two breath sessions in one day
    printed "Breathing · Breathing"; the sentence dedupes, the counts do
    not.
21. **Show-and-tell filed the same photo twice.** A second chip tap filed the
    same picture again under a different word; the caption is now latched per
    photo and released when a new one is taken.

Strings, where the app contradicted itself:

22. **The intro promised the pet does not look at the picture, and all six
    replies said "I looked".** For a child who reads literally that is a lie.
    The replies now thank the child for the word, in both languages, in the
    ARB files and the generated classes.

Checked and found clean (not defects): `emotion_quiz_screen`'s 600 ms timer
(guarded by `mounted` and `_answered`), `breathing_screen`'s double `_finish`
(`_running` gate before any await), `aac_screen`'s `tile.spoken`,
`sensory_profile_screen._busy` (reset in `finally` on both paths),
`WardrobeScreen`'s `PurchaseService.hasAccess` read inside `build` (a grant
pushes a new pet state, so the rebuild is guaranteed), and the AI-layer items
the scan flagged in `chat_memory`, `semantic_index`, `memory_compactor`,
`chat_context`, `root_scorer`, `learning_profile`, `weekly_memory`,
`riddle_game`, `app_language`, `habits_provider` and `speculative_reply`
(each read again at its call site; the guard or the ordering was already
there).

Version: `pubspec.yaml` moved to `3.2.0+9`, matching the build the phone and
Play will see. Three builds previously shared `3.1.2+8` and were told apart
only by digest.

Device status: versionCode 9 / versionName 3.2.0 (456501759 bytes, sha256
`f2f9b2158dfef6ca490ca7fdcc45e6a213965b13d7a0817b992a5584f6ef7ee7`)
is built and published to `release-latest` but **not installed on the phone
and not verified on hardware**. The PDF rasteriser, the page limit, the
receipt flow and the whole archive feature remain unverified on a device.
Play upload stays blocked until the owner tests the APK and approves.

