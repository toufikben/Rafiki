# Status — the one-number ledger

**Baseline:** `main` at `8a91ffd` (2026-11-17) plus the truth-setting commit.
**Rule:** this is the only document allowed to state a percentage, and every
number in it names the items that make it up.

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
| L-01 | 539 keys in each catalogue, equal | `test/source_encoding_test.dart` asserts the set equality |
| L-02 | Full RTL, grammatical gender in Arabic | `app_locale.dart`, ARB `select` arms |
| L-03 | Dialect-aware voice commands | `lib/engine/voice_commands.dart` |
| L-04 | Every placeholder survives translation | `source_encoding_test.dart`, new |
| L-05 | No empty Arabic string | `source_encoding_test.dart` |
| L-06 | Encoding guard covers lib, test, tool, docs, `.github`, assets, res, integration_test | `test/source_encoding_test.dart`, 280 files scanned |

## 3. Engineering discipline — 8 items, 7 DONE, 1 PARTIAL

| # | Item | Status | Evidence |
|---|---|---|---|
| E-01 | `flutter analyze` clean | DONE | CI |
| E-02 | 455 test cases across 61 files | DONE | `test/` |
| E-03 | Coverage floor gate | DONE | CI `Coverage gate` step |
| E-04 | OSV dependency scan | DONE | CI |
| E-05 | Pre-commit encoding hook | **DONE (new)** | `.githooks/pre-commit`, proven to refuse a damaged commit |
| E-06 | CI encoding gate ahead of generation | **DONE (new)** | `.github/workflows/flutter-build.yml:40` |
| E-07 | LF normalisation across checkouts | **DONE (new)** | `.gitattributes` |
| E-08 | `dart format` is a hard gate | PARTIAL | `continue-on-error: true` — the tree was never formatted |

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

## 5. Defects — 10 items, 0 DONE, 10 OPEN

Every one is confirmed by reading code. No item here is speculative.

| # | Defect | Severity | Anchor |
|---|---|---|---|
| B-01 | **Two inferences per chat message.** `detectAction` builds a throwaway session, generates, then discards the text; `chatStream` then generates again | **P0** | `local_chat_service.dart:367,386,391,409,428` + `chat_screen.dart:194,273,339` |
| B-02 | Premium has two sources of truth; `pet.isPremium` grants access independently of `PurchaseService` | P1 | `wardrobe_screen.dart:81`, `purchase_service.dart:29`, `pet_state.dart:45` |
| B-03 | ~~Encoding guard blind spot~~ | **FIXED** | guard widened; the four `.yml` sites are clean |
| B-04 | Router policy is dead code: `worthSwapping`, `classifyMessage`, `languageFor` called only from tests | P2 | `model_router.dart:92,107,133` |
| B-05 | `LocalChatService`, 624 lines, holds the lock + budget + fallback ladder, has zero direct tests | P2 | no `test/local_chat_service_test.dart` |
| B-06 | No golden eval set; every prompt change is unmeasured | P2 | no `test/eval/` |
| B-07 | No `integration_test/`; nothing tests startup→adopt→feed→persist on a device | P2 | absent |
| B-08 | No crash reporting; a native engine fault is invisible | P2 | absent |
| B-09 | Catalog has 4 entries; no specialist tier (intent, embeddings, speech, small VL) | P3 | `recommended_models.dart` |
| B-10 | Backend is a CPU/GPU boolean; NPU exists in the runtime and is unused | P3 | `local_chat_service.dart:120` |

## 6. Intelligence — 7 items, 3 DONE, 4 OPEN

| # | Item | Status |
|---|---|---|
| I-01 | Streaming chat with reply guard | DONE |
| I-02 | Lexical recall handling Arabic proclitics | DONE |
| I-03 | Contextual learning per action, time slot, mood | DONE |
| I-04 | Single-inference chat path | OPEN — B-01 |
| I-05 | Semantic recall (embeddings) | OPEN |
| I-06 | Intent gate on a specialist model | OPEN |
| I-07 | Weekly memory compaction | OPEN |

## 7. Open work inherited from ROADMAP — 11 items, 0 DONE

| # | Item | Priority |
|---|---|---|
| O-01 | Crash reporting (opt-in, no conversation content) | High |
| O-02 | Integration tests on a device | High |
| O-03 | Embeddings for recall | High |
| O-04 | Evaluation harness, 60 ar + 40 en | High |
| O-05 | Speculative generation | Medium |
| O-06 | Weekly memory summary | Medium |
| O-07 | Accessibility pass on HUD and stat rings | Medium |
| O-08 | Isar → Drift (Isar 3.1.0+1 is unmaintained) | Later |
| O-09 | Split `home_screen.dart` (2,086 lines, not the documented 1,900) | Later |
| O-10 | Play compliance pack for restricted permissions | Later |
| O-11 | Play Asset Delivery for models | Later |

## 8. New work this plan adds — 14 items, 0 DONE

The innovation catalogue. Each gets a row here when it starts.

| # | Feature | Cost | Effort |
|---|---|---|---|
| N-01 | The Noticing — the pet speaks first | 0 MB | S |
| N-02 | The Dream — morning dream from yesterday | 0 MB | S |
| N-03 | The Tell — micro-expression leakage | 0 MB | S |
| N-04 | Shared diary — the pet's version of your day | 0 MB | S |
| N-05 | Roommate — YAMNet hears the world | 4 MB | M |
| N-06 | Confidant — tone of voice, no transcript | 0 MB | M |
| N-07 | Growing Up — months-long visible change | 0 MB | M |
| N-08 | The Walk — steps as a shared journey | 0 MB | M |
| N-09 | The Letter — 30-day letters, sealed replies | 0 MB | S |
| N-10 | Life Archive — one 768-d space for text, image, audio | 270–740 M | L |
| N-11 | Playtime — three small games | 0 MB | S |
| N-12 | Neighbourhood — QR pet cards, no server | 0 MB | S |
| N-13 | Show and Tell — camera, in character | 1.6–2.5 GB | M |
| N-14 | Real Voice — VAD + ASR + Piper TTS | 50–300 MB | L |

---

## The arithmetic

| Section | Items | DONE |
|---|---|---|
| Foundation | 12 | 12 |
| Localisation | 6 | 6 |
| Engineering | 8 | 7 |
| Documents | 7 | 7 |
| Defects | 10 | 0 |
| Intelligence | 7 | 3 |
| Inherited open work | 11 | 0 |
| New work | 14 | 0 |
| **Total** | **75** | **35** |

**35 of 75 = 46.7%.**

That is the honest number, and it is lower than the figure it replaces. The
difference is not lost work — it is work that was never counted: ten confirmed
defects, eleven inherited gaps, and fourteen features the app does not have.

## What moves the number

The four defects that matter, in order: **B-01** (the app is measurably slow for
every message), **B-02** (a paying user's entitlement can be forged by a
restored backup), **B-05** (the most dangerous file has no tests), **B-06**
(nothing proves a prompt change did not regress).

Closing those four plus their tests moves this ledger from 46.7% to 52.0% and,
more importantly, from "unmeasured" to "measured" on the two metrics that decide
whether the app feels alive: first-token latency and inferences per message.
