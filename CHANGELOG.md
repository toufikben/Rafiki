# Changelog

## 3.0.0 — One of a kind

### Added

- **Unique dog**: every new dog has its own coat (6), marks, ears and personality (playful, shy, lazy, curious, cheeky) that shows in its habits and its words; pick another puppy at adoption.
- **Wardrobe**: hats, bandana, bow tie, scarf, glasses and collar colours, earned by growing up and time together (some with AnimAi+).
- **Feels the phone**: shake it and the dog gets dizzy, tilt it and it trots downhill, it yawns in the dark, snacks when charging, and dances to music in headphones.
- **Tricks by voice**: sit, lie down, paw, spin, speak, jump; learned by repetition and praise, in English and Arabic dialects.
- **Smarter chat**: knows your day, hears how you feel, remembers older conversations, greets you first, plays riddles, hands-free voice conversation, a live mini dog in the header.
- **Diary**: the dog writes a page about your day together; share it as a card.
- **Alarm**: the dog wakes you and stops when you pat it five times; then today's plan and a joke. **Bedtime stories** read softly until it falls asleep.
- **Screen-time buddy**: a gentle break suggestion after long phone use, and today's screen time.
- **Play-dates**: share your dog's QR code or link; a friend's dog visits and they play together, no internet needed.
- **Learn words**: a picture game in English and Arabic for children.
- **Kids mode**: parent PIN, daily play limit, simple safe chat, no paid offers.

## 2.1.0 — Companion for real life

### Added

- Calm corner: breathe with the pet (calm 4-6, box, 4-7-8) while it lies beside you and breathes along; 5-4-3-2-1 grounding.
- Safety layer: fixed rules (English, Arabic MSA and dialects) recognise danger or deep distress before the model sees a message; the pet answers with care and opens a support page with the local emergency number, vetted helplines and findahelpline.com. The app never presents itself as a therapist.
- Gratitude bones: write one good thing a day; the pet digs one up on a hard day.
- Jokes that do not repeat: a built-in bank walked in a per-install order, and AI jokes from random topics and styles checked against every joke already told.
- Assistant: "remind me in 20 minutes to…", "ذكرني الساعة 8 مساءً بـ…", "add task…" understood offline; one-time reminders; today's tasks give the pet XP.

### Fixed

- A screen that read providers while closing left a subscription on a dead widget: an assertion on every pet tick.
- The floating pet stayed empty (the overlay could not open the database), was half its size (the plugin takes pixels) and never moved (it measured its own window as the screen).
- Bigger dog on the home screen; its shadow stays on the ground when carried; touching it stops it.
- Test builds are signed with one fixed debug key so they install over each other.

## 2.0.0 — Rafiki v2

### Fixed

- Needs now decay while the app is open (live 1 s ticks were truncated to zero minutes).
- Energy recovers through a real sleep cycle; the pet sleeps through the night; offline catch-up is capped at 48 h.
- Learned interactions now change behaviour (action and behaviour keys never matched).
- Model export no longer blocks the Android main thread (ANR); partial exports are cleaned up.
- Release builds: signing from key.properties/env, R8 keep rules, versionCode from pubspec.
- Removed the untrusted `us.aws.cdn.co` model redirect host; downloads are SHA-256 verified.

### Added

- New procedural dog: IK legs with planted feet, walk/trot/gallop, postures (sit, lie, sleep, play bow, beg, crouch, dangle), idle habits, eating/drinking with bowls, touch reactions, fetch.
- Synthesized foley sound set and gait-synced footsteps.
- Chat screen: streaming replies, long-term memory, voice input and spoken replies.
- Pet brain page (LFM2.5 1.2B default, Gemma 4 E2B, LFM2.5 230M, Qwen3 0.6B).
- AI-written jokes with an offline fallback.
- My day: water with the pet, mood check-in, focus sessions, bedtime; Arabic-only Ramadan mode.
- Floating pet that walks across the screen and peeks from edges; home-screen widget.
- Premium paywall with restore; UMP consent; rewarded ads only; smart care reminders.

### Removed

- The old flat dog renderer and the retired 3D documentation.

## 1.0.0 — Android vertical slice

### Added

- Flutter Android application foundation with Riverpod, Isar persistence, onboarding, settings, notifications, ads and purchases scaffolding.
- Local pet needs engine with hunger, energy, hydration, cleanliness, affection, happiness, stress and sleep debt coupling.
- Adaptive local preference profile with bounded rewards and behavior probability updates.
- Dog audio mixer with breathing, panting, steps, bark and whine channels plus generic pet sounds.
- `flutter_scene` 3D path with rig manifest, secondary breathing/ear/tail motion, lighting, shadows, ambient occlusion, fog and dust environment.
- `flutter_gemma` and `flutter_gemma_litertlm` integration for optional Android on-device chat.
- Local chat UI with model-backed responses when an active model exists and an offline vital-state fallback otherwise.
- Arabic and English localization foundations.
- Roadmap and asset/licensing documentation.
- Curated on-device model catalog in Settings with Qwen3 0.6B as the best-quality default, LFM2.5 230M balanced and SmolLM2 135M lightest (no binary bundled; install stays explicit via `flutter_gemma`).
- One-tap verified `.litertlm` downloads in Settings (Qwen3 0.6B ~586 MB, LFM2.5 230M int4 ~168 MB, HEAD-verified against `litert-community` builds) with correct per-family `ModelType` (`qwen3` vs `general`); SmolLM marked unavailable (no `.litertlm` published, English-only).
- Keyboard-teardown guards (unfocus + settle + mounted) on model-dialog and chat-sheet pops to prevent the `InheritedElement._dependents` red screen; CI build tag stamped into Settings > Version for on-device build proof.
- `settleKeyboardForPop` waits for the real keyboard-inset signal (not a fixed delay) before dialog pops, and framework errors are recorded to `last_framework_error.txt` for adb retrieval when logcat rotates.
- Chat bottom sheet guards system-back/drag dismissal with the same keyboard-settle veto (`PopScope`), and model-URL preflight accepts trusted Hugging Face CDN redirect hosts instead of rejecting their signed URLs.
- Re-entry guards on every model-dialog button (Close, Cancel, Download, URL installs) so double-taps during async gaps cannot stack duplicate routes/pops and corrupt the overlay; `android:allowBackup="false"` so multi-hundred-MB model files and pet state never auto-upload or stale-restore.
- On-device Diagnostics screen (Settings > Diagnostics) with copyable report: build tag, model state, breadcrumb timeline of suspicious spots, and the recorded framework error.
- Dialog/chat text controllers promoted to screen-State fields: disposing them in the popup `finally` ran during the exit animation (route still mounted) and corrupted teardown — State disposal is guaranteed post-unmount.
- Model-URL preflight trusts Hugging Face-owned redirect hosts (`*.huggingface.co`, `*.hf.co`) so regional signed CDN links verify instead of being rejected.
- Chat engine self-heals (session retry with cooldown when no live session exists) and reports every init/send/fallback path with its cause to the diagnostics timeline.
- Shared model vault (`Download/RafiqModels` via MediaStore, Android 10+): export installed models with source sidecars, link them back after reinstall instead of downloading again, delete explicitly; uninstall never touches the vault (Android offers no uninstall hook — persistence is the safe default).
- Fast GPU inference opt-in (Settings, CPU default): per-message backend with session rebuild on switch; chat replies now role-play live vitals (hungry/sleepy/stressed/joyful) in Arabic and English; haptic feedback on the five care actions and chat send.
- Chat engine loads lazily on first message (never at startup) with the CPU backend: the OpenCL GPU path segfaults during engine creation on several Mali/Adreno devices (tombstone-verified), killing the app from the home page.
- Case/whitespace-tolerant authored-clip lookup plus wider exporter joint-name aliases for the dog rig runtime.
- UI polish: chat privacy/empty-state copy, status-HUD semantics, labeled pet stat values, onboarding name-field label with species-picker semantics and a privacy/terms entry point.

### Verification

- Isar code generation completed.
- `flutter analyze` completed with non-blocking dependency/toolchain notices.
- All current Flutter tests passed.
- Debug Android APK built successfully after LiteRT-LM native libraries were resolved.

### Not yet a store release

The final rigged `dog.glb` (committed asset measured 2026-09-25: static prototype, 0 animations, 0 skins), a bundled default model binary, on-device chat-generation verification, production ad and purchase identifiers (including the manifest AdMob application ID), release signing, privacy/terms review, physical-device performance profiling and Play Console release process remain pending. See [`docs/ROADMAP.md`](docs/ROADMAP.md).
