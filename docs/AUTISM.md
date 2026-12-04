# Kids mode for autistic children — a design proposal

> Written against the code as it is today, not against the plan. Every claim
> about behaviour below cites a file and a line I read. Every claim about
> autism cites a paper and says what its effect size actually was, because
> "good for autistic children" is a phrase that has been used to sell a great
> deal of bad software.

## 1. Why this is its own document

`docs/ANIMALS.md` is about making the animal convincing. This is about making
the app *safe and useful for a specific child*, which is a different problem
with a different failure mode: the animal being wrong is disappointing, the
app being wrong for a sensory-sensitive child is harmful.

It also must not be folded into the 72-ledger (`docs/STATUS.md`), because the
ledger measures features that were promised and delivered, and this measures
whether a child can use the thing at all.

## 2. What the app already does that happens to be right

Worth stating first, because most of the foundation is luck rather than design
and it should not be broken by accident.

| Property | Where | Why it matters here |
|---|---|---|
| **The pet never dies, never starves, never resets** | No death/morale-decay code anywhere; `NeedsSystem` lowers comfort, never kills | Loss-aversion loop is the standard mobile retention trick and a known anxiety amplifier. It is absent. Keep it absent. |
| **No streaks, no "you missed a day"** | `_streak` exists only in `learn_game.dart` and measures *word* mastery, not visit frequency | No guilt mechanic. A missed day costs nothing. |
| **Notices are rate-limited and silence is the default** | `noticing.dart` — max one notice per 5 h, body need outranks it, every notice anchored to stored evidence | An unpredictable notification stream is exactly wrong for this child. This is already correct. |
| **Kids mode never calls the model** | `local_chat_service.dart:249` — `if (!useModel)` returns the built-in brain | Deterministic replies. The same input gives the same answer every time. That is a feature for this child, not a limitation. |
| **Fast path answers whole messages from a closed set** | `chat_fast_path.dart` — whole-message match, never substring | "مرحبا" always gets the same greeting. Predictable. |
| **Crisis detection is 5 fixed regexes, not the model** | `crisis_guard.dart` | A 230M model must never be the safety net. It is not. |
| **Breathing, grounding, focus already exist** | `wellbeing/breathing_screen.dart` (`BreathPattern.at`), `grounding_screen.dart` (5-4-3-2-1), `focus_screen.dart` | The regulation toolkit is built. It needs an entry point a child can find alone. |
| **The pet settles beside the user** | `breathing_screen.dart:82` — `settle(DogPosture.lie, seconds: 1e6)` | Co-regulation by proxy already works. |

## 3. What the app does that is wrong for this child

Read from code, not guessed.

1. **`soundEnabled` is the only sensory control.** The entire settings surface
   is `soundEnabled`, `languageMode`, `speakReplies`, `ramadanMode`,
   `floatingPet`, `listenForName`, `jokeLevel`, `voiceLanguage`, `kidsMode`,
   `windowRain` (`app_settings.dart:12..61`). There is no way to:
   - turn off the purr/breathing body loop while keeping one-shot cues,
   - reduce or stop the idle animation (the animal is never still),
   - turn off haptics independently,
   - slow the animation down,
   - make the room darker (the room follows the wall clock, not the child).
2. **The animal is never still.** `DogBrain.step` always advances posture,
   gait, springs, breathing, blinking, tail. A child who needs one static thing
   to look at cannot get one.
3. **Kids mode's exit is a PIN gate in front of settings** — correct for
   purchases, but the child has no way to *ask* for a break, only to hit a wall
   (`kids_rest_screen.dart`) when time runs out with no warning.
4. **Time is invisible.** The daily limit is a number in settings
   (`kidsModeOn(limit, used)`). The rest screen arrives with no countdown, so
   the transition is sudden. Sudden transitions are the single most reliable
   trigger for a meltdown.
5. **Chat is open-ended.** Even in kids mode the child can type anything, and
   the built-in brain answers from templates. That is safer than a model, but
   it is still an unbounded conversational partner, which is not what most
   autistic children need from an app.
6. **The face shows an emotion; nothing names it.** `PetEmotion` has 12 values
   and `PetFace` has 9 channels, and all of that expressiveness is spent on the
   animal. For a child with alexithymia — a very common co-occurrence — the
   animal is the one thing in their life that displays a legible emotion, and
   the app never connects it to a word.

## 4. What the evidence actually says

Being precise about effect sizes, because this section is where a proposal
usually starts lying.

- Digital interventions for autistic children and adolescents: **Hedges'
  g = 0.62** (95% CI 0.36–0.88) across 28 studies, medium-to-large — and the
  effect was **significantly larger for social-emotional skills than for
  language, cognitive, daily-living or physical skills**. Computer-based beat
  tablet/phone-based. *(J Autism Dev Disord, 2024.)* This favours "the animal
  teaches feeling-words" over "the animal teaches vocabulary".
- Gamified digital health, 21 RCTs / 1,050 participants: emotional **0.56**,
  social **0.45**, executive function **−0.43** (i.e. improvement), motor
  **1.53** — but **no significant effect on behavioural problems** (−0.14,
  ns). *(Child Adolesc Psychiatry Ment Health, 2025.)* Read this as: expect the
  app to help a child *name and regulate*, not to reduce challenging behaviour.
  Any pitch claiming the latter is unearned.
- Visual schedules are an evidence-based practice (NCAEP). An iPad schedule vs
  an analogue one, single-subject ABCABC, **n = 3**: two of three children
  completed more activities independently; **all three started faster with
  either schedule than with verbal prompts alone**. *(J Appl School Psychol,
  2025.)* Small n, honest result: the win is *latency*, not magic.
- XR for anxiety-based avoidance: **"little evidence", certainty "very low"**
  (NIHR ARC-GM rapid synthesis, 2024). Do not build the immersive thing.
- Anxiety co-occurs in roughly **50–79%** of autistic children. Treat anxiety
  support as a core need, not an add-on.
- Only about **10% of autism apps** have evidence beyond anecdote *(Kim et al.,
  cited in Frontiers Psychiatry 2024)*. Being in the other 90% is the default
  outcome of shipping an "autism app".

**The honest summary:** predictability, visual structure, and emotion
vocabulary have real support. Gamified skill-drill has modest support. Anything
claiming to change behaviour or "treat" autism does not.

## 5. The stance, before any feature

1. **No diagnosis, no screening, no scoring.** This app will never tell a
   parent their child is autistic. It is not a medical device and must not
   behave like one. In the EU that has a regulatory meaning (MDR); in the US,
   the FDA's general-wellness line. Staying on the safe side is also the
   honest side.
2. **No masking training.** A large part of the autistic adult community
   describes "look me in the eye", "sit still", "use a normal voice" drills as
   the harm, not the help. Nothing in this app will reward a child for
   suppressing a stim, quieting their hands, or faking eye contact.
3. **The child is not a user to be retained.** No streaks, no "come back
   tomorrow", no loss. Already true; it must stay true.
4. **Consent and privacy.** A child's usage data is the most sensitive data the
   app will ever hold. It stays on the device. The app already transmits
   nothing about the child (`crisis_guard` reports nothing either); that
   remains a hard rule.
5. **The parent is the user too.** A feature that helps the child and adds work
   for an already-exhausted parent will not be used.

## 6. The proposals

Ordered by what to build first. Effort: S ≈ a day, M ≈ a few days, L ≈ a week.
Every item names the file it lands in, because a plan without a landing site is
a wish.

### Phase A — sensory safety (do this before anything else)

Nothing else matters if the app hurts to use. These are all `S` and all belong
in one new settings section.

| # | Item | What | Why |
|---|---|---|---|
| **AT-01** | **Stillness mode** | A brain flag that freezes the idle stream, keeps only breathing at 0.25 Hz and slow blinking. The animal is alive but *still*. Land in `dog_brain.dart` next to the existing `quiet` flag (which `breathing_screen.dart:86` already sets). | "The animal never stops moving" is the most common sensory complaint about pet apps. `quiet` already exists and is half of this. |
| **AT-02** | **Three independent audio switches** | Split `soundEnabled` into `cues` / `bodyLoop` / `haptics`. `audio_service.dart` already distinguishes them (`_startBodyLoop` vs one-shots, `HapticFeedback` calls). | A purr loop is a different stimulus from a single bark. A parent turning off sound to escape the purr also loses the bark they wanted. |
| **AT-03** | **Motion scale slider (0 / 0.5 / 1)** | Multiplies spring targets and gait amplitude; 0 is stillness, not a different animal. | Some children tolerate slow movement and not fast. The pieces (`_gaitAmount`, `SpringDamper`) already take a single number. |
| **AT-04** | **Dim room override** | Pin `RoomLight` to a fixed hour instead of the wall clock. `room_light.dart` is pure arithmetic on hour+minute, so this is a parameter, not a rewrite. | The window brightening at dusk is a real, unrequested change in the child's environment. |
| **AT-05** | **No surprise sounds, ever, in this mode** | Audit every trigger that can fire without the child's action (`alarmBark`, `startle`, impact dust + thud). Gate them. | A sudden bark at a child with sound sensitivity is the app causing the incident. |

### Phase B — predictability and transitions

The evidence-backed core. A visual schedule's measured win is **latency to
start**, and a predictable transition is what a meltdown usually needs.

| # | Item | What | Why |
|---|---|---|---|
| **AT-06** | **The daily limit becomes a visible countdown ring** | Replace the silent minute counter with an always-visible ring around the pet. `kidsModeProvider` already ticks a minute at a time (`app.dart:75`); only the display is missing. | Time blindness is near-universal here. A limit that arrives without warning is a punishment. |
| **AT-07** | **Two warnings before the wall** | At 5 min and 1 min, the pet *says* it is getting sleepy and lies down. No modal, no blocking. `kids_rest_screen.dart` already draws the sleeping pet. | Transition warning is the cheapest intervention in the entire literature. |
| **AT-08** | **The rest screen offers the calm corner instead of nothing** | Right now the child hits a wall with one button ("ask a parent"). Add: breathe with the sleeping pet, using the existing `BreathingScreen`. | The wall is the worst possible moment to offer nothing. |
| **AT-09** | **A "what happens next" strip** | Three icons: now / next / then. Static per day, editable by the parent. Data in `app_settings.dart`. | This *is* the visual schedule, which is the one thing in this area with an evidence base. |
| **AT-10** | **The same input always gives the same reply in kids mode** | Already true (`useModel: false`, closed-set fast path). Add a test that asserts it, so nobody "improves" it later by wiring the model in for variety. | Novelty is a feature for adults and a stressor for this child. |

### Phase C — emotion vocabulary (the highest-value idea here)

This is where the app's existing investment pays off, and it is the item I
would build first if only one thing gets built.

| # | Item | What | Why |
|---|---|---|---|
| **AT-11** | **The pet names its own face** | When `PetFace` resolves to an emotion, a small word appears *beside the animal in the animal's own voice*: "I feel calm" / "أشعر بالهدوء". The 12 `PetEmotion` values already exist and the 9-channel face already drives them. | The app already *displays* 12 emotions legibly. Connecting them to words turns the pet into a labelling scaffold — an actual therapeutic mechanism, not decoration. |
| **AT-12** | **"How does the pet feel?" — a 3-choice question, sometimes** | Once a day at most, ask the child to pick the word for the face. Both answers are accepted; no score, no streak, no wrong. | Discrimination practice with zero stakes. This is the social-emotional skill the 2024 meta-analysis says digital tools are best at (g > 0.62). |
| **AT-13** | **The child's own feeling gets the same words** | A 4-icon check-in (calm / tense / sad / tired) that changes nothing except the pet's behaviour: a tense child gets the pet lying down beside them, not the pet asking to play. `PetEmotion` and `settle` already support this. | The pet modelling a response to *the child's* state is the co-regulation the breathing screen already does, extended to the whole app. |
| **AT-14** | **No idioms, no sarcasm, no rhetorical questions, in this mode** | `jokeLevel` already supports a `kids` value forced by kids mode (`home_screen.dart:749`). Add a literal-language pass on all kids-mode strings and the fallback brain. | Idioms are the classic comprehension failure. The plumbing exists. |

### Phase D — the parent's side

| # | Item | What | Why |
|---|---|---|---|
| **AT-15** | **A plain weekly summary, on-device** | Minutes, which check-in answers, which calm tool was used and when. No advice, no score, no "your child is..." | Parents need data to bring to a clinician. Advice from an app is not wanted and risks being wrong. |
| **AT-16** | **Sensory profile memory** | The settings the parent settled on (stillness, which sounds off, motion scale) are saved as one named profile and restored in one tap after a reinstall. | The settings *are* the accessibility configuration. Losing them is a real cost. |
| **AT-17** | **A one-screen "what this app does not claim"** | Plain text: not a therapist, not a diagnosis, no data leaves the phone. | Trust is the whole product here, and the honest statement is short. |
| **AT-18** | **Explanation cards at first launch** | Four or five cards shown once, before the pet appears, each naming one thing the app can actually do. Skippable, re-openable from settings, never shown again unless asked. **Build this last** — see the note below. | The app has accumulated features that no first-run screen explains: eight OCR languages, a feelings board, a routine strip, an AAC board, a play clock, a breathing screen. A parent who never finds them paid for them and got nothing. |

### Why `AT-18` is deliberately last

A card that describes a feature which does not exist is worse than no card at
all: it is a promise the app breaks on the second screen. Every card must name
something the user can reach in two taps from the home screen, and the only way
to know that is true is to finish the features first and then write the cards
against what is actually there.

Two further constraints, both from the rest of this document:

- **Not a carousel with animation.** Swipeable pages with parallax and a
  bouncing "next" arrow are the opposite of what this app is for. Static cards,
  one tap forward, one tap to leave.
- **No "welcome to your new best friend".** The wording rules in §6 apply here
  more than anywhere: literal, no idiom, no exclamation, no promise of a
  relationship. A card says "الماسح يقرأ العربية والفارسية والأردية" and stops.

**What it must not become:** a sign-up flow, a permissions wall, a "personalise
your experience" quiz, or a place to sell premium. Those are the four things
first-run screens are usually for, and all four are wrong here.

### What I would refuse to build

- **Anything that measures or scores the child.** No "social skills level".
- **Any "your child may be autistic" prompt.** Not our call, never.
- **Immersive VR.** Evidence: little to none, certainty very low.
- **A talking therapist character.** It is a device-free promise we cannot keep
  and a liability we cannot carry.
- **Rewards for eye contact, quiet hands, or sitting still.**

## 7. How this gets tested

The Wave 4 and Wave 5 lessons apply directly — a value that is right and
unreachable is not a feature, and a painter that is never painted is never
tested.

- **Sensory switches must be proven to change the thing they name.**
  `AT-01` is a test that steps the brain 600 times and asserts the skeleton does
  not move. `AT-02` is a test that reads `audio_service.dart` and asserts the
  one-shot path and the body-loop path consult different flags.
- **`AT-06`/`AT-07` need a fake clock.** `KidsMode` already takes
  `DateTime Function()? clock` — the seams exist.
- **`AT-10` needs a determinism test**: same message, 50 times, one reply.
- **`AT-11` needs a paint test**, not a string test: assert a `Picture` was
  produced with the label, via `PictureRecorder`, as `posture_wave6_test.dart`
  already does.
- **Every proposal needs a reachability test** that reads the screen file and
  fails if the feature is defined and never called.

## 8. Risks, stated plainly

1. **A calm app can become an avoidance tool.** If the child uses it to escape
   every difficult moment, it has not helped. This is why `AT-13` changes the
   pet's behaviour and nothing else, and why there is no score to chase.
2. **The parent's settings are the child's environment.** `AT-16` is listed for
   that reason: losing them is a bigger deal than a normal preference reset.
3. **12 emotions may be too many.** If testing shows a child cannot
   discriminate them, the right answer is to show fewer in this mode, not to
   teach harder. That is a real possibility and should be the default
   assumption until shown otherwise.
4. **No claim of clinical benefit.** The app may support regulation and
   labelling. It will not be marketed as treatment, and the wording in-app must
   match the wording in the store listing.

## 9. Status

This section is a ledger, not a plan. Each line is either built and tested, or
it is not, and the difference is a commit.

**Built, tested, and green in CI:**

| # | What was actually built | Where |
|---|---|---|
| `AT-02` | Three independent audio switches — cues, body loop, master | `audio_service.dart`, `app_settings.dart` |
| `AT-03` | Motion scale, 0 / 0.5 / 1, applied to gait amount *and* phase | `dog_brain.dart`, `settings_screen.dart` |
| `AT-04` | The room's light can be pinned to one hour | `home_screen.dart` (`_Floor.pinnedHour`), `app_settings.dart` |
| `AT-05` | The two random bark sites in `_chooseIdleAction` are gated | `dog_brain.dart` (`spontaneousSounds`) |
| `AT-06` | The daily limit is a ring around the pet | `play_clock.dart`, `play_clock_widgets.dart` |
| `AT-07` | Two warnings before the wall, non-modal | `play_clock.dart`, `play_clock_widgets.dart` |
| `AT-08` | The rest screen offers breathing with the sleeping animal | `kids_rest_screen.dart` |
| `AT-10` | The fallback joke is chosen from the text, not from chance | `chat_fallback_policy.dart` (`stable`, `_stableIndex`) |
| `AT-11` | Every emotion has a sentence in the pet's own voice, both languages, gendered Arabic | `emotion_words.dart` |
| `AT-13` | The child's named feeling changes the animal's posture | `feeling_response.dart`, `pet_settle_provider.dart` |
| `AT-14` | Literal language: no exclamation marks, and a kids joke list without puns | `chat_fallback_policy.dart` (`literal`) |
| `AT-01` | Stillness stops the gait, the fidgeting, and slows the breath and blink | `dog_brain.dart` (`stillBody`, `_frozen`), `springs.dart` (`slowFactor`) |
| `AT-12` | One question a day: which word fits the face, with no score and no correction | `emotion_quiz.dart`, `emotion_quiz_screen.dart`, `app_settings.dart` (`emotionQuizDay`) |

**Already existed, checked rather than rebuilt:**

- `AT-09` — **`RoutineScreen` (reachable from Calm), with `visual_routine.dart`
  behind it.** This is not a stub that happened to be close: `Routine.around()`
  returns the three steps around now, `_CurrentStep` draws the current one
  largest with a shrinking bar and "min later", `_Strip` draws the three, and
  `RoutineMoment` handles the gap between steps and the end of the day. It is
  *richer* than the row asked for, because the row wanted three static pictures
  and what exists also answers "how much is left".

  **A second strip was built this session and then deleted.** The row appeared
  to have no file behind it — the grep was for `next_then_strip.dart`, and the
  implementation is called `routine_screen.dart`. Two strips would have meant
  two definitions of "now" on the same phone, and the child's screen showing a
  schedule the Calm screen disagreed with. Recorded here because the near-miss
  matters: the failure mode was a plan document whose wording ("three icons")
  did not name the file that already did it.

  **What was genuinely missing and is still missing:** the routine is not
  editable by the parent. `DefaultRoutine.day` is a `const` list and no screen
  writes one. `AT-09`'s row says "editable by the parent", so this is the one
  part of the row that is unbuilt — see "Still open" below.

- `AT-17` — `legal_information_screen.dart` already does this and does it
  better than the row asked for. The row wanted one screen saying "not a
  therapist, not a diagnosis, no data leaves the phone". What exists says the
  same thing and then goes further: it names the ads SDK, it says out loud that
  speech recognition *may* send audio to its provider depending on the phone,
  and it says a model download goes to Hugging Face. Those three admissions are
  the difference between a reassuring sentence and a true one — an app that
  says "no data leaves the phone" while shipping AdMob and speech recognition
  is not being honest, it is being confident. Reachable from both settings and
  the onboarding screen.

  A dedicated `not_claimed_screen.dart` was also written this session and then
  deleted, for the same reason as the strip: it restated six of those seven
  lines in a second place, and two screens that both claim to be the honest one
  is how the two drift apart. The audit of the existing screen's strings is in
  the row below.

**Still open: none of `AT-01`…`AT-18` as a screen. `AT-09` editability is now built.**

`AT-18` is **built and wired**: `intro_screen.dart` has the four cards, and
`app.dart:166` shows it as the first-run gate (`_introDone`) and Settings
re-opens it (`introReopen`). `test/intro_screen_test.dart` covers it. This
heading said "Still open: `AT-18` alone" and was stale — `AT-18` shipped in
`89014fd` and the row above was never updated.

**`AT-09`'s editability half, built `2026-12-03`.** The row says "editable by the
parent"; the strip shipped without it, so the day was a fixed timetable the app
happened to have. Now:

| Piece | Where |
|---|---|
| Storage: one appended string field, offset 28 | `app_settings.dart` (`routineSpec`, `@Name('zzzzzzzzzRoutine')`) |
| The codec, with every refusal path | `routine_store.dart` (18 tests) |
| The editor: seven rows, a switch and a time each, reset | `routine_editor_screen.dart` (6 tests) |
| The strip reads it, and the edit button opens the editor | `routine_screen.dart` (`_loadStored`, `_edit`) |
| Reachable from Settings as well as the strip | `settings_screen.dart` |

Deliberate limits, each with a reason in the file:

- **The vocabulary is closed to seven ids.** `_stepLabel` resolves a word per id
  and falls back to the raw id, so an eighth step would draw a machine string in
  front of a child. `routine_store_test.dart` reads `routine_screen.dart` and
  fails if the two lists drift.
- **No reordering by drag.** The order is the times; a step moved earlier than
  the one above it is re-sorted on save, which is the only order `around()` knows.
- **No empty day.** An empty `Routine` is valid and would make the strip say the
  day is over at breakfast. The editor refuses; "back to the suggested day"
  exists instead.
- **The length is stored, not inferred from the gap to the next step.** The
  default day has real gaps (`wash` ends 07:05, breakfast starts 07:10), and
  inference would have stretched wash by five minutes — the app rewriting a day
  nobody touched. This was caught by a test, not by reading the code.

One bug worth recording: the codec's first version joined steps with `@` as well
as separating the id from its numbers, so `wake@390:15@bed@1230:20` split into
four pieces and **every step after the first vanished**. Three distinct
separators now, with a test that pins the exact string.

**Built but not verified in CI, and why:** the GitHub Actions runs for
`f16d096`, `14ead9c` and `3481a8e` all failed in 2–3 seconds with "The job was
not started because recent account payments have failed or your spending limit
needs to be increased". That was a billing state on the account, not a defect in
those commits.

**That block is gone.** Runs from 2026-12-04 execute normally again — run
`47292085244` (SHA `d2355ff`) took the full path through analyze, formatting,
the whole suite, the coverage gate, the OSV scan and the signed release build
without a billing error. So the ledger no longer needs the "verified locally
only" caveat, and CI is once again the evidence of record rather than
`flutter analyze lib test` on one machine.


`AT-15` is built: `weekly_summary.dart` (the arithmetic, as a value) and
`weekly_summary_screen.dart` (reachable from settings, not from the calm
corner — this is the parent's report, not the child's tool). `HabitsStore` gained
dated lists beside its two cumulative counters, because a count answers "how
many ever" and the week needs "when". The summary has no advice, no score and no
diagnosis vocabulary, and tests assert all three on the code with comments
stripped; a missing entry reads as null rather than as the lowest mood, and the
average divides by the days that have an entry rather than by seven.

`AT-16` is built: `sensory_profile.dart` (the format, the allow-list, the named
failures) and `sensory_profile_screen.dart` (save and restore, reachable from
settings). The file is JSON a parent can read and diff, and the export is an
explicit allow-list rather than a `toJson` over the settings row — the row holds
`parentPinHash` and `kidsMinutes`, and a profile file is something a parent puts
in cloud storage or pastes into a support email. A test asserts the PIN hash and
the minutes are absent, and that importing a profile does not clear either.

**Two things this document got wrong, recorded so they are not repeated:**

1. `AT-10` was marked "already true". It was not: the *fallback* path picked its
   joke with `_random.nextInt`, so the same question gave different answers.
2. Three of the sensory switches (`haptics`, `dimFlashing`, `touchDelayMs`) were
   stored and rendered but read by no code. A switch that saves a preference
   nobody reads is indistinguishable, to the person using it, from a switch that
   works. Every item in this document now needs a test that proves the setting
   reaches the thing it names.
3. `stillBody` was the same defect once more, and it was marked done. It froze
   the gait and nothing else: the pet kept sniffing, licking and wriggling on
   its own timer, which is precisely the "it never stops moving" complaint the
   setting exists to answer. `AT-01` was recorded as satisfied by a flag that
   was read in exactly one place. It now also stops the idle repertoire, holds
   the breath at the sleeping rate, and stretches the blink — and there are
   tests for each, including the control case that a *moving* brain does fidget,
   without which the first test would pass on a brain that never fidgets at all.
4. `AT-05` was recorded as gating "the two random bark sites in
   `_chooseIdleAction`". There is no `_chooseIdleAction`: the idle draw is
   inline in `step`, and the file holds **six** `_cues.add(DogCue.bark)` sites,
   of which exactly two are chance — the other four are `bark()` on command,
   `runToGreet`, `alarmBark` and `react('play')`, all of which the person asked
   for. A test written against "the two sites" without locating them inside the
   idle draw would have failed on correct code, which is how this was found.
5. `AppSettings.animalInitiates` was written as a plain getter and Isar
   **persisted it**, sorting it before every field on the class. That shifted
   the whole schema by one and moved `swapModels` from offset 25 to 26 — every
   stored row would have been read under the wrong name. A getter with a scalar
   return type needs `@ignore`; the generated file showed it in the same
   `build_runner` run, and `app_settings_schema_test` now pins both offsets.
6. The model router chose by **size** and called it capability. `longForm`
   returned `_largest(available)`, so a phone holding only the 230M routed diary
   pages to the 230M — "the largest available" was the only model there was.
   A capability gate (`ModelCapability`) now runs before any size comparison and
   returns null when nothing installed can do the task, which lets the caller
   fall back to its hand-written template. Two capabilities only, deliberately:
   `vision` and `ocr` are not declared, because OCR runs on Tesseract (a native
   library, not a model) and vision is not built. A capability no model declares
   and no code checks is a schema entry that lies about being meaningful.
7. `preferModel: swap.didSwap ? swap.to : null` was false in the one case that
   mattered. `didSwap` is false for `alreadyRight` — "the right model is already
   loaded" — so the call sites passed null, `oneShot` read null as "no opinion",
   and the completion ran on whatever was loaded. The comment above those lines
   claimed this was what stopped a small model writing the diary page; the code
   did the opposite. Fixed with `SwapDecision.mayUseActiveModel` and
   `preferredModel`, and the three tests that had encoded the old behaviour were
   rewritten rather than deleted — they were the reason nobody noticed.

8. The calm sheet reached ten rows and stopped. `_calmSheet` is a `Column` with
   `mainAxisSize: min` inside `SafeArea`, and a modal sheet does not scroll and
   does not report overflow - the rows past the fold are simply cut off. On the
   test device the sheet ended mid-row with the system gesture bar sitting on
   top of the last one, and **five screens were unreachable**: feelings, the
   emotion quiz, the routine, social stories and documents. Added while building
   the stories row, so it was mine, and it was found by looking at the device
   rather than by a test. A `SingleChildScrollView` now wraps the column. The
   general lesson: a row added to a list without re-checking the list's height
   is a row nobody can reach, and nothing anywhere says so.
9. A tool call leaked into the conversation as the pet's words. A chat bubble
   whose entire content was the tool menu - `<toolcode`, then
   `addreminder: Set a reminder...`, then two JSON parameter objects, then
   `logmood: Record how the person says they feel` - with the pet saying
   nothing at all. `ReplyGuard.finish` cleaned think-blocks, role tags and
   markdown but never rejected machinery, so any corrupted reply was shown
   verbatim. Now rejected rather than salvaged: a half-JSON reply has no half
   that was meant for the reader, and the offline fallback is a sentence the
   app wrote itself and can stand behind. Two mistakes inside the fix, both
   caught by tests rather than shipped: the tag regex required `>` and the
   observed text had a newline instead; and the check ran on the *cleaned*
   text, which `clean` had already stripped the tag from, so a tag-only leak
   would have passed as ordinary prose. The first test written asserts the
   device's string character for character.

10. Speed mapping for the optional natural voice was inverted. `rate` and
   `speed` are both multipliers of normal speech, so the conversion is
   `rate * 2`; the first version divided and turned the slow, child-friendly
   voice into one twice as fast. A test with `rate: 0.25` caught it. The same
   batch caught a BZip2 decoder that flattened the archive and then tried to
   parse its own output as a TAR, and a file named `voice_style.bin` taken from
   the config field's name instead of the archive's `voice.bin` - which would
   have reported a voice installed while the engine could never open it.

