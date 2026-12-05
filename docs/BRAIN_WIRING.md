# Where the brain is wired — the model's real reach

The standing question was "is the brain wired to the pet, to chat, or to the rest
of the functions?" The answer, from reading the code rather than the plans:
**it is wired to chat and to four text-generation features. It is not wired to
the pet's own voice, and that is by design — but the listing does not say so.**

This document is the evidence. Every row names the file and line that decides
which engine answers.

## The single funnel

One `AIService` per pet, built in `PetNotifier` (`lib/providers/pet_provider.dart:56`),
holding one `LocalChatService` (`lib/ai/ai_service.dart:35`). The service owns
exactly **two** ways to touch the engine:

| Entry point | File:line | Reached by |
|---|---|---|
| `_ensureSession` → `_engine.open` | `local_chat_service.dart:184`, `:221` | `stream()` → chat |
| `_throwaway` → `_engine.open` | `local_chat_service.dart:591`, `:620` | `oneShot()` and `readOut()` |

There is no third call site (`grep _engine.open` returns those two lines only),
and only one `LocalChatService` exists in the app, so a gate at these two points
covers every path. That is what makes the kids-mode fix in `74ec2a5` complete
rather than a patch on one screen.

## The full reach

| What the person experiences | Path | Engine answers? | Gated by kids mode? |
|---|---|---|---|
| Chat — typed or spoken | `chat_screen` → `ai.chatStream` → `LocalChatService.stream` | yes, streaming | yes — `useModel: !kidsMode` at `chat_screen.dart:467` |
| Document ask / summarise / translate | `document_tools_screen.dart:30` → `localChat.readOut` | yes | yes — `_useModel` in `_throwaway` |
| Bedtime story | `story_screen.dart:77` → `localChat.oneShot` | yes | yes |
| Diary page | `diary_screen.dart:127` → `localChat.oneShot` | yes | yes |
| On-demand joke | `ai.tellJoke` → `localChat.oneShot` (`ai_service.dart:419`) | yes | yes |
| Dream at first launch | `dreamNow` → `chat.oneShot` (`dream_service.dart:111`) | yes, optional | yes (already passed `useModel`) |
| **The pet's reaction to being fed, petted, cleaned** | `pet_provider.react` → `ai.generateReaction` → `localReaction` (`ai_service.dart:271`, `:302`) | **no — templates** | n/a |
| **The pet's spontaneous remarks** | `home_screen` `_speech.say(...)` from `l10n` | **no — templates** | n/a |
| **Riddles and guessing games** | `RiddleGame` | **no — deterministic** | n/a |
| **Morning greeting / dream retelling** | `DreamEngine.dreamt` template, optionally rewritten by the model | template, model optional | yes |
| **Water, steps, next reminder** | `_answerFromContext` before the model is asked (`ai_service.dart:172`) | **no — read from local data** | n/a |
| **Receipt arithmetic** | confirmed numbers only, added in Dart | **no** | n/a |

## What this means in plain terms

Chat answers three questions honestly: **yes**, **no**, and **only when a model
is installed and the person is not in kids mode**.

1. **To chat: yes.** The model reads the message, the persona, the recalled
   memories, the day's context and a tool menu, and streams one answer. The
   action ("remind me at 8") rides on the same inference, not a second one.
2. **To the four side features: yes, and this was the hole.** Until `74ec2a5`,
   documents, story, diary and the prepared joke reached the model with kids
   mode on. They no longer do.
3. **To the pet's body: no.** Feeding it, washing it, petting it, and the remark
   it makes about the weather are all template lines chosen by
   `localReaction` and `l10n`. A 1.2 B model is not asked to write "Thank you
   for the apple". This is deliberate and it is the right call: it is fast, it
   is free, it is identical every time, and it cannot produce something odd for
   a child to read.
4. **To the numbers: no, never.** Steps, water, receipts and reminder times are
   read and added in Dart. The model can phrase them; it cannot compute them.

## The gap this document exposes

The store listing says the pet "answers in a natural voice", which is true of
chat. It does not claim the pet's everyday reactions are generated, and the
`docs/INTELLIGENCE.md` table already records the split. What no document said
before this one is that **the pet's personality is templates and the model is a
conversation partner** — a distinction a reviewer, or a buyer reading "the brain
is on your phone", could reasonably misread.

Two claims are therefore worth keeping precise in the listing:

- "The model is optional" — true: every path above degrades to a template.
- "Conversation never reaches the model in kids mode" — now true everywhere,
  after `74ec2a5`.

## What was not verified

- No reply from the model was ever observed on the device in this session: the
  typed question was never submitted, and the phone disconnected from `adb`
  before a test could run. Everything above is read from the code, not observed
  at runtime.
- The 230M brain's install and activation *were* verified on the device
  ("Current brain: LFM2.5 230M"), and the chat wiring *was* verified in code
  (`chat_screen.dart:467` passes `useModel`, `_run` short-circuits at `:347`).
  The two ends are confirmed; the middle — a generated answer — is not.
