# Development log

A record of what changed and why, newest first. The reasoning matters more
than the diff: a future reader needs to know what problem each change solved,
not just that a file was touched.

---

## 2026-11-28

### The app has five places, and they have names

`lib/features/shell/app_shell.dart`, `lib/features/wellbeing/calm_screen.dart`,
`lib/features/settings/more_screen.dart`, `lib/core/theme/app_theme.dart`,
`test/app_shell_test.dart`, `test/calm_screen_test.dart`,
`test/design_system_test.dart`.

The feature set had outgrown the shape it was drawn in. The home app bar held
five icons - sun, wardrobe, chat, settings, plus the debug controls - on a
360 dp phone, which left the pet's name truncated to a few letters. Every
calming tool sat behind "My day" and then behind a modal sheet that had already
grown past the height of the phone: on the first device pass the social stories
row was simply unreachable, cut off below the fold with no scroll.

A person who cannot find the breathing exercise has not been given a breathing
exercise. This pass changes the shape and not the feature count.

- Five destinations, each with a word under it: Home, Talk, Calm, My day, More.
  A sixth would have left 60 dp per label, and Arabic labels are longer than
  English ones.
- Each tab is built the first time it is opened and kept alive afterwards.
  Building all five at launch would run the chat's model probe and the day
  screen's habits query before either was asked for; disposing them on leave
  would throw away a half-written chat message. Tickers are stopped offstage so
  a hidden tab does not keep painting.
- Calm is a place, not a sheet: the same ten tools, one tap each, in a fixed
  order (regulate the body, say what is happening, understand what comes next,
  adjust the senses), 68 dp rows, no animation, no question to answer.
- Back on any tab returns to the pet before it leaves the app. On gesture
  navigation the old behaviour was one careless swipe closing everything.
- "More" carries settings, brain, wardrobe, premium, the weekly summary, the
  legal page and diagnostics. Settings stays behind the parent PIN in kids
  mode; brain and premium disappear there entirely, because a child does not
  download a 2 GB model or buy a subscription.
- One theme. Spacing, radius, card shape, button height, input decoration and
  the navigation bar height are decided once in `AppTheme.dark()` instead of
  per screen.
- Documents moved out of the calm sheet into "My day": reading a letter is
  deliberate work, not a calming exercise.

Two things this pass deliberately did not do. It did not touch
`home_screen.dart`'s 2,600 lines (`O-09` stays open; removing four icons does
not shrink a file). And it did not write the first-run cards (`AT-18`): those
come last, against a feature set that is finished, because a card describing a
feature that does not exist is a promise the app breaks on the second screen.

Tests went from 1,833 to 1,846, all passing, and `flutter analyze lib test` is
clean. Two more tests came after the device check: one asserts that every
`*Screen` class in `lib/features` is constructed somewhere outside its own
declaration, and one that the pet's clock stops when its tab is not the one on
screen. Arabic RTL at 320 dp and a 1.6x system font are also asserted.

## 2026-11-18

### The pet notices the person, not only itself

`lib/ai/noticing.dart`, `test/noticing_test.dart` (24 cases), five ARB keys in
both languages, wired into `_lineForTheMoment` in `home_screen.dart` ahead of
`spontaneousRemark`.

The app could already speak unprompted, but only about its own body: hungry,
thirsty, tired, lonely, playful. That is a pet narrating itself. The thing a
companion does that a toy cannot is notice *you*: that you mentioned an exam two
days ago, that you have been away, that yesterday was heavy, that you have
drunk one glass of water by five in the afternoon.

`Noticing.next(...)` returns at most one `Notice`, and refuses far more often
than it agrees:

- a body need outranks anything it noticed (`needIsUrgent`) — a hungry pet that
  talks about your water is a broken pet, not an attentive one;
- at most one notice per five hours, via a cooldown that is state, not a clock
  read;
- every notice is anchored to stored evidence — a `ChatMemory` fact, the
  last-interaction time, yesterday's `MoodEntry`, today's water or steps;
- no evidence, no line. Silence is the default;
- it takes `now` as a parameter and calls no model, so the same inputs always
  give the same answer and a test can replay a day.

Two defects were caught before this shipped:

1. **The chain stopped at the first candidate, not the first unspoken one.** Once
   the exam had been asked about, `_told` rejected it and the method returned
   null — so the water and steps notices, which had never fired, could not fire
   for the rest of that day. Replaced with a candidate list that skips what has
   already been said rather than aborting.
2. **A greeting has to outrank a question.** After three days away the first
   thing worth saying is "you were gone", not "how was the exam", so
   `welcomeBack` is ordered first and the event keeps for its own moment.

The thresholds are deliberately conservative and each one has a reason in code:
water before 16:00 is just morning, steps below 6000 are a normal day, an event
younger than 16 hours has not happened yet.

### The fact list folds instead of filling

`lib/ai/memory_compactor.dart`, `lib/ai/chat_memory.dart`
(`compactIfDue`), hooked in `AIService.init`; `test/memory_compactor_test.dart`
19 cases.

`ChatMemory` has always been bounded at 40 facts, and the bound had no opinion
about *which* 40. The oldest was evicted whenever a new one arrived. Three
consequences, all of them real:

- the same like said twice in different words ("football", "playing football",
  "أحب كرة القدم", "أحب لعب كرة القدم") burned four slots and told the model
  nothing new;
- an `event` from three weeks ago was dead weight — the follow-up window is
  four days — but it could still push out a living fact;
- the person's name and birthday were ordinary entries, so a chatty week could
  evict the two facts that are not replaceable.

Compaction now merges equivalent values within a kind, drops events older than
21 days, and protects `name` and `birthday` when the list is trimmed. It runs
at most weekly, with the clock stored in `rafiq_memory.json`, so opening the app
ten times a day does the work once. No model, no network, and tests assert that
**every kept value is a value the person actually said** — the compactor may
choose between memories, never author one.

Two defects were found by writing the tests, and both were the kind that would
have shipped silently:

1. Equivalence by tokens alone merged `thing 0` and `thing 1`. `RecallTokenizer`
   drops one-character words, so both became `{thing, number}`. A digit
   signature (Latin, Arabic-Indic and Persian digits) is now compared before any
   merge, because a number is content.
2. `remember(save: true)` is fire-and-forget on purpose, but two overlapping
   `writeAsString` calls have no ordering guarantee: an older snapshot could
   land last and undo the compaction it had just performed. Writes are now
   chained through one future, so order is guaranteed without making any caller
   wait for the disk.

### "hi" stops costing a 1.2 B inference

`lib/ai/chat_fast_path.dart`, `test/chat_fast_path_test.dart`, wired at
`lib/ai/ai_service.dart` before the notes are built.

`ChatFallbackPolicy` has always been able to write "Hello Toufik! Nimbus is so
happy to see you". The flaw was *when*: it was only consulted after the model
had been asked, or when no model existed. So the cheapest messages — a
greeting, a thank-you, a goodnight — were the ones paying two to six seconds of
generation and a slice of battery each.

The fast path decides before any session is opened. Its discipline is that it
matches **whole messages from a closed set**, never a substring:

- a greeting with anything attached ("hi, I failed my exam", "مرحبا، عندي
  مشكلة") goes to the model, because the cheerful wave is the wrong answer to a
  bad day;
- a message with a digit is a time or a count, so it goes to the model;
- a question word or a problem word ("why", "help", "ليش", "مشكلة") goes to the
  model;
- more than four words is a conversation, not a greeting.

Two defects were found by the tests while writing this, and both are the kind
that make a feature look present while doing nothing:

1. `'how's it going'` sat in the table while normalisation strips apostrophes,
   so it could never match itself. The table is now passed through the same
   `normalise` function that matches, at class load.
2. `تصبح على خير` and `إلى اللقاء` were unreachable for the same reason: `ى`
   folds to `ي`. Fixed by the same change, and a test now asserts that **every
   listed phrase actually matches itself** — the check whose absence let four
   dead entries sit in plain sight.

A mood guard was written and then removed: `ليلة سعيدة` is a goodnight that
contains "سعيدة" (happy), so treating any emotional word as disqualifying
blocked a legitimate phrase. Exact-match already excludes emotional sentences
that carry content, which was the actual risk.

`ChatFastPath.answered` / `.seen` are counters, not prose: the diagnostics
screen now prints the ratio, so "35–45% of messages need no inference" can be
checked on a real phone instead of believed.

### The pet dreams about the day you actually had

`lib/ai/dream_engine.dart` and `lib/ai/dream_service.dart`, plus
`test/dream_engine_test.dart` and `test/dream_service_test.dart`.

The app already records what happened: `DiaryStore` counts every meal, walk,
joke and chat, and `HabitsStore` holds the water, the steps and the mood. The
diary uses that to write a page at night. A dream uses the same knowledge the
other way round: it is written **before** the person opens the app, out of
yesterday's real events, and it is waiting for them.

The split is the design. `DreamEngine.dreamt` chooses the *subject* from the
day's facts with no model at all, and that choice is the whole feature, so it is
deterministic and tested:

- a low mood outranks every activity, because a pet that dreams of the ball on
  the day its person was sad is not paying attention;
- a good thing the person actually wrote outranks even a good mood, because
  their own words are the most meaningful line in the file;
- among ordinary days the activity with the most of it wins, with steps counted
  as walking so the pedometer can speak for a day the button did not;
- a day with nothing at all is still a quiet dream, not no dream, because a pet
  that only dreams on busy days is a scoreboard.

`DreamEngine.tell`/the template then writes it, and the model may improve the
wording but never decides whether a dream happens. A pet that only dreams on a
phone with a 1.2 B model installed has a class system.

Two behaviours worth naming:

- **It says one thing all morning.** The line actually told is stored with the
  dream, and `morningLine` reads it back instead of re-deriving it. Re-deriving
  would quietly swap the sentence on every rebuild and expose the whole thing.
- **It will not arrive at six in the evening.** `dueDay` returns null after
  noon: a dream about last night delivered nine hours late reads as a glitch.

Dreams live in the diary file, not a third one, keyed by day, bounded to thirty
nights, and wiped by "Delete all data" because a dream is personal data.

### The errors the framework never saw

`lib/core/utils/crash_guard.dart`, `test/crash_guard_test.dart`.

`FlutterError.onError` catches what is thrown **inside a frame**. An unawaited
future that completes with an error goes to `PlatformDispatcher.instance.onError`
instead, and the app was not setting it. On a device that is:

    E/flutter: [ERROR:flutter/runtime/dart_vm_initializer.cc(39)]
    Unhandled Exception: ...

which is invisible to the user, invisible to diagnostics, and gone when logcat
rotates. The likeliest shape of such a bug here is a plugin call inside
`unawaited` or a notification callback - the person sees a screen that never
updates and the report says "it stopped working".

The handler returns `true`, which is what keeps the isolate alive, and that is
asserted rather than assumed. It records the exception and the stack, truncated
from the **end** so the throw site survives, to `last_async_error.txt` next to
the framework error rather than over it. It records nothing else: no pet, no
message, no memory fact, and nothing is ever transmitted. The diagnostics screen
shows it and the person decides whether to copy it.

### The chat service is testable, because it no longer knows what `gemma` is

The most failure-prone file in the app was `local_chat_service.dart`: it owns
the one-generation-at-a-time lock, the context budget, the session rebuild
rules, the cancel path and the fallback ladder. It had zero tests. Not because
nobody cared, but because every one of those branches ended in `FlutterGemma`,
and testing that needs a model file, a platform channel and a phone.

`lib/ai/chat_engine.dart` is the seam: `ChatEngine` with `hasModel`,
`activeModelId` and `open`, `ChatSession` with `addUser`, `addToolResponse`,
`reply`, `stop`, `close`, and a sealed `EngineReply` that is either
`EngineText` or `EngineToolCall`. Nothing about LiteRT, `.task` files or
backends appears in it. `lib/ai/flutter_gemma_chat_engine.dart` is the only
file in the repository that imports the plugin, and it exists to translate,
including dropping `ThinkingResponse` so a reasoning model's scratchpad never
reaches the pet's mouth.

It is deliberately not a general abstraction. Every method exists because one
line of the service calls it.

`test/local_chat_service_test.dart` drives the whole thing with a scripted
fake: 31 cases, all of them milliseconds. The lock, the budget rebuild, the
model-swap rebuild, the backend-switch rebuild, cancel-mid-stream keeping the
partial reply, the offline cooldown, a backend that throws mid-stream, an
unsafe reply, a wrong-language reply, a reasoning block, the tool-call
protocol, the oneShot decline, the persona. The twenty-messages rule is a
test: `inferenceCount == 20`.

### One inference per message

The worst waste in the app was invisible: every message that *might* be a
request cost two generations. A throwaway session classified it — and
generated prose that was immediately discarded — and then the conversation
session wrote the actual reply. Twenty messages cost forty generations, and on
a phone that is the difference between a pet that answers and a pet that
thinks.

The tool menu now rides on the conversation session itself. A turn that is an
action yields a tool call; a turn that is not yields prose; both from the same
generation. `AIService.detectAction`, `LocalChatService.detectAction` and
`_handleModelAction` are all gone.

Four defects surfaced while writing those tests. Each is fixed in the code,
not worked around in the test:

- **A refused tool call silenced the model.** `PetAction.parse` rejected an
  invented action name, the call was answered `unknown_action` to keep the
  history balanced, and then the turn ended — so the user got the offline
  canned line for a message the model had merely misread. The refusal is
  written into the history and the model is asked once more, bounded at two
  attempts so a model that keeps inventing tools cannot spin.
- **A throwing action callback killed the session.** Scheduling a reminder can
  fail (permission, storage). That is the app's problem, not the model's: the
  callback's error is logged and swallowed, the turn survives, and the screen
  shows its own "that did not work" line.
- **The action menu was English in Arabic conversations.** It was appended
  straight onto an Arabic persona, and a small model handed English paragraphs
  drifts into English. The prose is now translated; the tool *names* stay
  English in both, because the parser matches them exactly and a translated
  identifier is a call that never validates.
- **`send()` could not run in kids mode.** The only way to exercise the
  offline policy through the service was to consume the whole stream.

### Routing that was written but never called

`ModelRouter.classifyMessage` and `languageFor` existed, were documented, and
were called from nowhere. Both now decide the chat path: the profile (a
long-form request gets 640 tokens and a 900-character ceiling instead of 160
and 320, which was silently truncating exactly the requests that asked for
more) and the reply language.

`worthSwapping` was a raw size ratio, so it proposed swapping between two
models of nearly identical capability and paying a full reload for the
privilege. It is now a band rule: within 0.5x-2.0x is the same band, and no
swap. `maxSwapCost` bounds what a swap may cost at all, and `modelById` looks
a catalog entry up by id.

---

## 2026-11-15

### Recall that understands Arabic

The old `ChatRecall` compared whole messages with a Jaccard overlap over every
word. It failed in the two cases that matter most.

**Arabic attaches its particles.** "أنا متضايق من الشغل" and "مديري ضغط عليّ في
العمل" share no token: one says الشغل, the other العمل, and both carry prefixes
that make even identical stems differ.

**Short messages drown.** A three-word question compared against a
twenty-word message scored near zero even when exactly on topic, because the
denominator was the union of both vocabularies.

The new scorer (`lib/ai/chat_recall.dart`):

- strips the Arabic proclitics (وال، بال، كال، فال، لل، ال، و، ف، ب، ك، ل) and
  the definite article before comparing;
- weights rare words above common ones with a bounded inverse document
  frequency (1.0 to 3.0), so one rare word cannot dominate a query;
- normalizes by the query length, not the union, so a short precise question
  can score high against a long message.

A short question against a long on-topic message now scores above 0.5 where it
used to score near zero. 26 assertions verified against a standalone mirror of
the arithmetic before the code was pushed.

It is still lexical. It cannot relate متضايق to ضغط. The seam for that is the
candidate list: an embedding-backed scorer replaces the ranking without
touching callers.

The old class was removed rather than kept alongside. Two recall
implementations is how behaviour drifts.

### A guard against the failure that kept recurring

Three separate times during this work, Arabic text was silently destroyed by
an edit that read UTF-8 through the console codepage. The persona prompt lost
900 characters. The router's keywords became artifacts that matched nothing.
Five files gained a BOM.

None of it produced a compile error. The app built, the existing tests passed,
and the pet simply answered in the wrong language.

`test/source_encoding_test.dart` now asserts five things across every `.dart`
and `.arb` file:

1. valid UTF-8, no replacement characters;
2. no BOM;
3. no cp1252 mojibake;
4. no soft hyphen splitting an Arabic word;
5. each file with load-bearing Arabic keeps at least a floor of Arabic
   characters.

The floors are the important part. A block can be deleted while the file still
compiles; only a count catches that.

Running it found real damage immediately: `app_en.arb` had 24 typographic
marks and 20 emoji mangled into cp1252 renderings. The English UI was showing
`a€"` where an em dash belongs.

### Typed actions

Every decision that turned a message into something the app did was a regular
expression. The model was only ever asked for prose, at the end of the path.

`lib/ai/pet_action.dart` defines a closed set of six things the app already
knew how to do. The model is offered them as tool declarations through native
function calling and asked to call one only when the message is a request.

Parsing is strict and total: an invented action, a missing argument, a
reminder in the past, an unknown behaviour name all parse to null, and the
caller falls back to the rule-based parser, which is unchanged. A wrong action
is worse than no action.

`detectAction` runs in a throwaway session so a tool call never pollutes the
conversation history.

### Model routing

Four models ship, from 169 MB to 2.5 GB, and the old code used whichever one
was installed for everything. A one-line joke and a bedtime story paid the same
price.

The obvious router keeps a small model resident and loads a large one on
demand. The engine's own documentation warns against exactly that: each
concurrent session holds 100 to 500 MB of context, and a second session beside
a 1.2B model on a phone is an out-of-memory, not a speed-up.

So `ModelRouter` does not multiplex. It decides which single model a task
deserves and lets the existing single-session service load it. The invariant
that matters is that it never returns a model that is not installed, because
proposing a swap to an absent file would make the caller reload for nothing.

### Contextual learning

`LearningProfile` learned "likes play". It now learns "likes play in the
evening when excited", by writing a contextual key alongside the plain one.

The contextual key moves faster; the general key moves slowly, so one odd
evening cannot rewrite the character but a stable pattern shows up within a
week. The blend weight is the divergence between the two values, not a sample
counter: the counter would not survive a restart, and a weight that silently
changes after a reload is worse than a constant.

### Fixes

- **Reply guard false positives.** Blocked words were matched as bare
  substrings, so the word for nationality was rejected because the word for
  sex sits inside it, and "Essex" was rejected because "sex" sits inside it.
  A pet that mentioned where its person is from had its whole answer silently
  swapped for the fallback. Matching is now on word boundaries, with explicit
  Arabic letter guards because `\b` does not apply to Arabic script.
- **Reminder timezone.** Daily notifications were pinned to UTC while
  repeating with `DateTimeComponents.time`, so every alarm drifted an hour
  across a daylight saving change.
- **Hot-path rebuild.** The home screen watched the whole `PetState`, which the
  simulation replaces every second, rebuilding a 1,900-line tree at 1 Hz for a
  title and a growth bar that change on the order of minutes.
- **Accessibility.** The pet is a `CustomPaint`, so TalkBack saw an unlabelled
  box where the animal is. `DogStage` now carries a semantic label with the
  pet's name and what it is doing.
- **CI publish step.** A rerun failed on `ReleaseAsset.name already exists`
  because an asset from an interrupted upload was still attached and
  `--clobber` did not replace it. The step is now idempotent.
- **JDK pin.** The runner image moved to Java 25, which Gradle 8.14 cannot
  parse. The app already targets Java 17, so the JDK is pinned rather than
  chasing a Gradle major Flutter has not adopted.

---

## What was removed and why

- **`google_fonts`.** Zero references, and the package fetches fonts over the
  network at runtime, which contradicts the no-server promise.
- **The legacy flat renderer path.** `PetSpecies.all` covers every species, so
  `_startLegacyIfNeeded` always returned early. Dead code that looked live.
- **The old `ChatRecall`.** Superseded, not kept alongside.

---

## A note on process

The most expensive lesson of this work: a change that compiles is not a change
that works. Three separate silent failures were caught by CI and by nothing
else. The encoding guard exists so the next one is caught in seconds rather
than after a full round trip.
