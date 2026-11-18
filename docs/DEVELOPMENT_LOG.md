# Development log

A record of what changed and why, newest first. The reasoning matters more
than the diff: a future reader needs to know what problem each change solved,
not just that a file was touched.

---

## 2026-11-18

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
