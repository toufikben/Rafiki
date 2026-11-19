# Maximum intelligence — what the pet could actually do

This is the concrete design for using the model the app already ships, written
after reading the code rather than the plans. Every claim below names the file
it comes from.

The rule that shapes all of it: **the goal is not a bigger model. It is
spending fewer inferences, and spending the ones we spend on something the
person can feel.**

---

## Where the app stands today

`lib/ai/local_chat_service.dart` owns one session, one generation at a time, a
token budget and a fallback ladder. `lib/ai/ai_service.dart` decides what a
message is before it reaches the model:

| Path | Who answers | Costs an inference |
|---|---|---|
| A joke request | `JokeBook` then the model | sometimes |
| A riddle request or a guess | `RiddleGame` | no |
| A typed action ("remind me") | tool menu on the same session | no extra |
| Everything else | the model, streaming | yes |

Two facts from reading the code, not from the docs:

1. **The reply and the action share one inference.** The tool menu rides on the
   conversation session (`local_chat_service.dart`), so there is no second call
   to decide intent. That was B-01 and it is closed.
2. **A short greeting still costs a full generation.** `ChatFallbackPolicy`
   can answer "hi" from templates, but the path only reaches it *after* the
   model has been asked, or when there is no model at all.

---

## Layer 0 — answer from templates first (cheapest, biggest win) — **BUILT**

**The problem it solves:** every "مرحبا" today pays a full 1.2 B generation for a
sentence the app can already write. On a phone that is 2–6 seconds of warm
battery for nothing.

**What was built:** `lib/ai/chat_fast_path.dart`, called from
`AIService.chatStream` before any session is opened. `ChatFastPath.decide(text)`
returns a `FastPathKind` or null:

- a greeting, a thank-you, a farewell, "good night", "how are you";
- the five kinds are the closed set. An exact repeat of the last message was
  considered and dropped: repeating a person's sentence back at them reads as
  a glitch, not as listening.

**Why this is not a downgrade:** the pet's personality lives in these lines
already, and a fast answer to "hi" feels *more* alive than a delayed one. The
model keeps every message that has content.

**Measured, not claimed:** `ChatFastPath.answered` / `.seen` count the ratio on
a real phone and the diagnostics screen prints it. The target is 35–45%.

**Risk:** a template answer to something that deserved thought. Mitigated by
matching only whole messages from a closed set (never a substring), rejecting
anything with a digit, a question word, a problem word, or more than four
words, and falling through to the model on any doubt.

---

## Layer 1 — the intent gate (already designed for, not built)

**The problem it solves:** the model does two jobs at once — decide whether this
is an instruction, and write the reply. The first job is classification and does
not need 1.2 B parameters.

**What to build:** FunctionGemma 270M (purpose-built for function calling, 0.3 s
time to first token, 82–88% zero-shot) as an optional second model used only as
a gate. It answers one question: *is this a request to do something, and
which?* If yes, `PetAction.parse` handles it and the big model writes the
acknowledgement. If no, the big model writes the reply as it does now.

**Why this is safe to defer:** the tool menu already works on the conversation
session. The gate is an optimisation, not a fix, and it costs an extra model
file on disk. It becomes worth it when the fast path is measured and the
remaining messages are known to be mostly conversational.

**The seam already exists:** `Scorer` in `lib/ai/recall_scorer.dart` is the same
pattern — an interface with a shipped implementation and a better one declared
`isReady == false` rather than pretending.

---

## Layer 2 — meaning instead of words (the biggest product lever)

**The problem it solves:** the pet forgets. Not because it does not store —
`ChatMemory` keeps 200 messages and 40 facts — but because `ChatRecall.related`
finds an older line by *shared words*. "امتحان" and "اختبار" are the same thing
to a person and two unrelated strings to it.

**What to build:** EmbeddingGemma 2 in the `Scorer` interface. It puts text,
image and audio in one 768-dimensional space, which means the same vectors that
make recall work also make the other features below possible.

**The proof it is worth it:** the recall path already runs on every message
(`ai_service.dart:117`) and already quotes the result into the prompt. Improving
what it finds changes what the pet says, with no new UI at all.

**The honest cost:** 270–740 MB. It must be an explicit, opt-in download with
the SHA-256 preflight that already exists, and the app must be fully functional
without it — which is why `bestScorer()` falls back rather than failing.

---

## Layer 3 — the pet stops waiting to be spoken to

This is where the app stops being a chat window and starts being a companion.
None of it needs a new model.

| Feature | What it uses that already exists | New code |
|---|---|---|
| **The Dream** (built) | `DiaryStore` counts, `HabitsStore` water/steps/mood | `dream_engine.dart`, `dream_service.dart` |
| **The Noticing** (built) | `ChatContext.moodOf`, `NeedsSystem`, the diary | `noticing.dart` — a rule that decides when to speak first |
| **The Tell** | `BehaviorEngine` behaviours, `pet_emotion.dart` | a micro-expression that leaks the real mood for 400 ms |
| **Growing Up** | `evolutionStage`, `lookSeed`, `DiaryStore` history | a change driven by months, not XP alone |

The common thread: the app already records everything needed. What it lacks is
the decision to *use* it without being asked.

---

## What is explicitly not proposed

- **A bigger conversation model.** The 1.2 B already writes better Arabic than
  its size suggests, and the failure users report is memory and timing, not
  eloquence.
- **Cloud inference.** It would break the one promise the app makes.
- **A second full model for chatting.** Two models in memory on a mid-range
  phone is how the app gets killed by the OS in the background.
- **GPU by default.** Verified SIGSEGV in `libLiteRtOpenAccelerator.so` on Mali
  and Adreno. The rationale is now a comment in
  `flutter_gemma_chat_engine.dart` so it cannot be "optimised" back.

---

## The order, and why

1. **Fast path** — saves the most, risks the least, needs no download.
2. **Device integration test** — proves none of the above breaks on a phone,
   which today nothing does.
3. **Crash reporting** — makes the next failure visible instead of silent.
4. **Scorer seam** — done; makes the semantic work a one-file change.
5. **The Dream** — done; the first feature that makes the pet feel like it was
   thinking about the person.
6. **Embeddings** — the expensive one, and only worth starting once 1–5 hold.
