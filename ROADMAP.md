# Rafiq roadmap / خارطة طريق رفيق

This document records the implementation state at the time of the GitHub upload. Statuses describe the repository, not a promise of store approval or a completed visual asset pipeline. Last repository sync review: 2026-10-02. The newest CI verdicts are recorded under [*Latest verification*](#latest-verification).

## Rafiki v2 (2026-10-04)

The v2 overhaul (PR #11) fixes the simulation (needs decay, sleep, learning), replaces the dog with a procedural IK rig, adds voice chat with memory, the Pet brain page, wellbeing habits, fetch, the roaming floating pet and the home-screen widget. The audit that drove it is summarised in [CHANGELOG.md](CHANGELOG.md). Cat and bunny are intentionally unchanged until the new dog is approved on a device.

## Completed batches

### Batch 1 — Flutter foundation and core pet loop

**Status: complete.** The Android Flutter project, Riverpod state layer, Isar persistence, onboarding, home screen, settings, evolution system, notifications, ads and purchases scaffolding were created. Test coverage was added for core needs and evolution behavior.

### Batch 2 — 3D scene foundation

**Status: complete, then removed.** This batch shipped `flutter_scene`, `DogSceneView` and `assets/models/dog/dog.glb` as a working Android 3D path, with the 2D renderer kept as a fallback if the asset failed to load. Batch 14 retired the whole path: the user chose the flat 2D companion, so the scene renderer, its GLB asset and its dependency are no longer in the tree. The history of what was built stays here and in Batches 3, 5 and 8.

### Batch 3 — Secondary animal motion

**Status: complete for the current asset contract.** `DogSecondaryMotion` adds procedural breathing, independent ear sway and spring-damped tail follow-through. It is name-driven and fail-safe for optional joints including `Chest`, `Spine`, `Ear_L`, `Ear_R`, and `Tail_01..03`; the current original prototype exposes named `Chest`, `Ear.L`, `Ear.R`, `Tail`, and `TailTip` nodes and receives the breathing layer.

### Batch 4 — Environment rendering

**Status: complete.** The scene environment includes warm directional PBR lighting, cascaded soft shadows, contact shadows, ambient occlusion, ground-hugging fog, a matte ground receiver and sparse dust particles with soft-depth fade. The settings are mobile-conscious and independently switchable.

### Batch 5 — Interactive animal audio

**Status: complete for the current vertical slice.** A multi-channel audio mixer was added for breathing, panting, steps, bark, whine and generic pet sounds. Body loops, steps and one-shot reactions use separate players. Cooldowns and speed-sensitive volume prevent repetitive or competing audio. 3D touch interactions now trigger a quieter bark on tap and a rate-limited step cue while dragging, with silent fallback when an asset is unavailable.

### Batch 6 — Local adaptive intelligence

**Status: complete.** A bounded, explainable contextual policy stores interaction rewards in a versioned JSON profile on `PetState`. Behavior probabilities adapt gradually to feeding, play, petting, cleaning and drinking while welfare constraints remain dominant.

### Batch 7 — Integrated vitals and local chat

**Status: complete for the current vertical slice.** Hunger, energy, hydration, cleanliness, affection, happiness, stress and sleep debt now interact. A LiteRT-LM adapter is registered through `flutter_gemma`; the chat UI uses an active local model when installed and a safe local fallback otherwise. Android `minSdk` is 26 for the native engine.

## Next implementation batches

### Batch 8 — Final model and animation production

**Status: implementation gate closed; production-asset gate pending.** A self-contained original stylized dog GLB is committed and loads through `DogSceneView`. Measured 2026-09-25 from the binary: valid glTF 2.0, 113,456 bytes, 21 named nodes, 20 primitives (~4,920 triangles, inside the 12k target), 5 materials, 1 embedded texture, **0 animations and 0 skins**. Known contract gaps: no jaw, no eyelids, only `Tail`/`TailTip` instead of the `Tail_01..03` chain, and `Paw` reused 4 times instead of unique paw joints. A testable `DogAnimationController`, manifest contract validator, and runtime `DogAnimationRuntime` clip binder with crossfade support are integrated. The runtime is safe when the current prototype has no authored clips and will bind `Idle`, `Walk`, `Run`, `Play`, `Sleep`, `Eat`, `Drink`, `Happy`, and `Sad` when the production GLB supplies them.

**Remaining work:** replace or extend the prototype with a licensed production-quality dog based on the approved visual references; add a named skeleton, optimized texture maps, and authored clips `Idle`, `Walk`, `Run`, `Play`, `Sleep`, `Eat`, `Drink`, `Happy`, and `Sad`; then validate animation blending and frame time on Android hardware.

**Current acceptance:** The Batch 8 implementation gate is closed: GLB loading, ground placement, environment rendering, fallback behavior, static material rendering, touch interaction, audio callbacks, clip-selection policy, runtime clip binding/crossfade and manifest-name validation are implemented. Flutter analysis, automated tests and debug APK builds are verified in the current environment. Android visual QA, authored locomotion, production rig validation and final visual matching remain the explicit production-asset gate.



**Execution decision:** Continue with Batch 9 while the production-asset gate for Batch 8 proceeds in parallel. Batch 9 is code-complete enough to improve offline privacy, model lifecycle and fallback behavior without depending on a final GLB. Do not block the application roadmap on the art asset, but do not mark the visual release gate green until the rigged GLB, authored clips and Android visual/performance checks are complete.

### Visual integration — Home scene status HUD

**Status: implemented, then redrawn by Batch 14.** The home scene overlays a live status card above the animal viewport. It shows the current mood from `PetState` and what the pet is doing as a `BehaviorType`; the third chip used to report the 3D scene state (`Loading`, `Prototype ready`, `Fallback active`, `2D renderer`) and went away with the 3D renderer.

The same viewport now exposes a manual test-controls button. It can temporarily override the mood and select any contract clip directly (`Idle`, `Walk`, `Run`, `Play`, `Sleep`, `Eat`, `Drink`, `Happy`, or `Sad`), sends the selected clip to the runtime when authored animation data exists, and includes a reset action that returns to the automatic behavior loop. Accessibility labels/tooltips were added to the manual-control switch, chat send/stop action, pet action buttons, and installed-model deletion action; GitHub Actions verified this change with analysis, tests, and a debug APK.

### Batch 9 — Model management and chat quality

**Status: in progress; core management and quality slice implemented. Priority: high.** Added an explicit settings flow backed by `LocalModelManager` for listing installed models, selecting a local `.litertlm` file with `file_picker`, installing from a user-supplied URL, progress reporting, cancellation, retry, uninstall and orphan cleanup. The UI also shows installed storage usage, active model identity and a Wi-Fi/mobile-data warning. A preflight layer now validates extension, existence, minimum local size and remote HTTPS-only URL/size metadata before installation. The settings catalog (`lib/ai/recommended_models.dart`) now names real engine-supported options with **Qwen3 0.6B as the best-quality default**, ahead of balanced LFM2.5 230M and lightest SmolLM2 135M; no binary is bundled and no download happens implicitly. The first-run path remains offline and never downloads implicitly. The deterministic fallback and privacy boundary are covered by tests. Chat now detects Arabic/English scripts, bounds native history by recreating the session after 12 turns and exposes a stop action that closes the active generation session.

**Remaining work:** improve platform-specific picker permissions and error copy, add a richer free-space confirmation when the platform exposes it, and perform model-runtime failure injection plus chat-generation verification on Android with a real installed Qwen3 0.6B build over adb (no Flutter/Android toolchain exists in the current automation environment, so this stays a field gate with CI analysis/tests as the interim check). The URL download flow now performs preflight and requires an explicit confirmation dialog showing model name, estimated size, current model storage, active model, data-use warning and cancel/download actions.

**Acceptance criteria:** chat works offline with no model, can switch to a user-installed model, never blocks the UI, handles model failure gracefully, and does not download without an explicit action.

### Beta readiness — Internal technical beta

**Status: not yet released.** The current codebase is suitable for an internal technical beta after a real-device smoke test. The beta gate requires testing the GLB, touch response, interactive audio, background/resume behavior, fallback paths and local chat on representative Android hardware. A public visual beta remains blocked by the production rigged model, authored clips, release signing, privacy review and performance QA.

### Batch 10 — Behavioral validation and performance

**Priority: high; deterministic closeout implemented; field execution assigned to the user.** Deterministic tests now cover vital coupling, normalized bounds, mood priority, learning serialization, corrupt-profile fallback, bounded convergence, animation transitions, the GLB contract manifest, audio cooldown windows, offline chat fallback behavior, and Isar save/reopen/delete persistence. The remaining CPU, memory, GPU frame-time, audio-latency, battery and model-runtime checks require a representative Android device and are intentionally left as the user's field smoke-test gate.

**Acceptance criteria:** no critical jank in the home loop, bounded memory when a local model is loaded, predictable behavior under time jumps, and documented quality/performance budgets.

### Batch 11 — Production hardening

**Status: in progress. Priority: high.** Added build-time `--dart-define` configuration for AdMob and purchase identifiers, release fail-closed behavior when production identifiers are absent, a user-facing privacy and terms screen, automated coverage for the release configuration boundary, accessibility labels for key pet controls, and a GitHub Actions pipeline that analyzes/tests then builds and uploads debug and release APK artifacts. GitHub Actions run `36053146407` for commit `7ab6aec` passed analysis/tests and debug APK generation/upload; the release APK job remains an expected failure until production signing/secrets are configured. The local debug APK was rebuilt and passed archive integrity inspection; details are in [`docs/DEBUG_APK_INSPECTION.md`](docs/DEBUG_APK_INSPECTION.md). Production identifiers, consent provider choice, crash-reporting provider, and release signing remain intentionally external inputs and are not invented or committed to the repository.

**Remaining work:** provide real production identifiers through the release environment (including replacing the sample AdMob application ID in `AndroidManifest.xml` with the production app ID at release time — never committed), select and configure a consent/crash-reporting provider, complete localization and accessibility review, and create a release-signed build outside the repository. The debug build path is ready for APK inspection; the CI release job is allowed to fail until signing and secrets are configured. The build commands and secret boundary are documented in [`docs/RELEASE_BUILD.md`](docs/RELEASE_BUILD.md).

**Acceptance criteria:** release build is signed outside the repository, no test identifiers are used in release mode, privacy-sensitive settings are clear, and Google Play pre-launch checks pass.

### Batch 12 — Store release and post-launch learning

**Priority: medium.** Create store assets, screenshots and listing text; run internal and closed testing; prepare staged rollout; add opt-in diagnostics that do not upload pet content; monitor crashes and performance; and tune reward curves based on anonymized product feedback only if the user explicitly consents.

### Branding — App name, icon and splash screen (user-requested)

**Status: implemented; the icon is verified on the phone, the splash awaits its own run.** The product is **AnimAi** everywhere a user can read a name — launcher label, `MaterialApp.title`, both ARB catalogues, the floating notification, the legal and diagnostics copy — and `test/brand_identity_test.dart` reads each of those files so the name cannot drift back apart. The launcher now ships an adaptive icon (`mipmap-anydpi-v26` over two hand-drawn vectors: the companion's face on the app's own indigo field) and the template's five Flutter PNGs are deleted, since `minSdk` 26 means the adaptive icon always resolves. Cold start is the same cloth: `launch_background.xml` paints `@color/brandIndigo` with the companion centred in it, and `values-v31/styles.xml` hands Android 12+ the same background and mark for its own system splash, so the brand does not appear once and then jump.

Art direction settled on the dog, matching the flat 2D companion that ships. `flutter_launcher_icons`/`flutter_native_splash` were considered and dropped: both need a raster source asset and a generation step in CI, while two vectors checked into the repo are reviewable, scale to any density, and cost the build nothing.

**Store identity: `com.animai.rafiq` (user-approved).** Google Play reserves a package name for good — once something is published under it the name never returns to the pool, and there is no transfer request to file. `com.rafiq.app` is already another developer's live listing ("Rafīq — Hajj & Umrah Companion"), so publishing under it was never an option. The id is now `com.animai.rafiq`: the brand plus the companion's own name, three segments as an App Bundle requires, and no listing under it. Only the build identity moved. The Dart package is still `rafiq`, and so are the `rafiq/model_vault` method channel and the `Download/RafiqModels` vault — renaming those two would orphan model files already exported on a phone, and neither is visible to the store. `test/brand_identity_test.dart` pins the namespace, the applicationId and the directory `MainActivity.kt` lives in, then scans `android/` and `lib/` for the taken id. The change landed while no signing key and no Play Console app exist yet, which is the only moment it is free: the store identity locks the day the Console app is created.

**Acceptance criteria:** Play Console internal test passes, rollback path is documented, and production configuration is reproducible from a clean checkout.

### Batch 13 — Arabic-first localization and RTL

**Status: implemented and CI-verified (run `36428994867`, 66 tests green), awaiting on-device Arabic/RTL review.** Every surface a user reads now goes through `AppLocalizations`: onboarding, home (action row, vitals semantics, chat sheet), the status HUD, Settings including the model-management dialog, and the diagnostics screen. `AppSettings.languageMode` (`system` | `ar` | `en`) is resolved by `lib/core/utils/app_locale.dart` and held in `appLanguageModeProvider`, so `MaterialApp.locale` follows the device or the explicit choice in Settings > اللغة — and Arabic brings full RTL with it. Notification text is translated by the caller (`PetNotifier._onEvolution`) because the service holds no `BuildContext`. The generated `AppLocalizations*` classes are committed deliberately: CI generates Isar sources only, so any ARB change must ship with a `flutter gen-l10n` regeneration in the same commit.

Deliberately still English: model catalog labels, licenses and notes plus `modelStorageGuidance()` (asset data rather than UI copy), the diagnostics report body (it is pasted to a developer), Android notification channel names (the platform caches them at first creation), file names, and the manual test controls sheet (QA-only surface).

### Batch 14 — Flat 2D companion: room to roam, feelings, and a voice (user-requested)

**Status: implemented; the motion slice is CI-verified (run `36614316934`, 298 tests, analyze clean) and the dog has been seen roaming on a real phone, but the irregular motion and the Arabic surfaces still await a human watching the screen.** The user asked for a companion that is much smaller and free to move, that does not sit on top of the phone's own work, that shows more feelings with matching sounds, and that talks back through a bubble above its head — "بالخصوص في وضع عائم".

- **Layout is one source of truth.** `FlatPetLayout` scales the 220x190 design through a single knob (`FloatingPetView.petScale`), stands the animal on ground at 0.88 of the viewport, and publishes `bodyRect` — the padded box the pet is allowed to be touched in. `FlatDogStage` writes that box to a notifier every frame, so a roaming pet keeps its hit test honest without rebuilding the widget tree.
- **The screen belongs to the user again.** Touches outside `bodyRect` are refused, so empty air above and around the dog reaches whatever is behind. The floating window is a 140x200 stamp (`FloatingService.windowWidth/windowHeight`) rather than a stage.
- **Feelings are derived, not authored.** `emotionFor(mood, stress)` feeds spring channels for the brow, mouth and a trembling eye, so a change of mood reads as the same dog coming round; each emotion has its own sound.
- **The pet starts the conversation.** `lib/ai/pet_remarks.dart` picks a line by need (hunger, thirst, tiredness, loneliness, playfulness), and when nothing hurts it tells a joke out of a rotating set — in Arabic and English. Most ticks stay silent (`_silentAboveRoll`), so it is a companion rather than a clock.
- **Words appear above the head.** `SpeechBubble` holds the current line; `SpeechBubbleLayer` anchors it to the pet's own box and keeps it inside the viewport. `RemarkTicker` is the single speaking schedule the home screen and the floating stamp share, and `OverlayPetApp` gives the overlay isolate its own translations and locale.

- **The answers are in the user's language too.** `AIService.generateReaction` takes the `AppLocalizations` it should speak in, and `PetNotifier` loads that catalogue through the same delegate `MaterialApp` uses, because a timer-driven reaction has no `BuildContext`. Every greeting, feeding, play, petting, cleaning, drinking and evolution line now exists in both ARB files, and a test draws each context eight times in Arabic and rejects any Latin letter.
- **The 3D track is gone, not hidden.** `lib/render/dog_{scene_view,animation_controller,animation_runtime,environment,interaction_motion,secondary_motion}.dart`, `assets/models/dog/`, `hook/build.dart`, `flutter_scene_generated/`, the `flutter_scene`/`vector_math`/`hooks` dependencies and the 2D/3D toggle are deleted. The status HUD lost its "3D: …" chip and now names what the pet is *doing* — `BehaviorType` through ten new ARB keys — which also means the manual test sheet overrides the behaviour the flat stage actually draws, instead of a GLB clip name nothing reads.

- **A gait belongs to travel, and a landing is felt.** Chasing a finger now lays down real steps (the stride wave and paw lift switch on above 8 px/s of actual velocity, so the dog stops marching once it arrives), and the body catches itself compressing when the lift spring falls back through the ground line — impulse scaled to how fast it was falling. Both are asserted on `DogPose`, not on pixels.

- **The dog no longer keeps a metronome.** Blink spacing jitters around its mean and sometimes lands in a pair (`BlinkSchedule(seed:)`), the two ears run on different springs with their own drift so they never trace one curve, and the tail is a three-segment chain whose middle and tip are each dragged by the segment in front of them (`tailMid`, `tailTip`). The `reaction` channel, computed for weeks but read by nothing, now reaches the canvas: a pat pulls the muzzle back off the neck and pins the ears, a pull leans the dog into the hand. `test/pet_2d_organic_motion_test.dart` proves each of those on the pose and on where the painter lays ink, not on screenshots.

One known cost of the stamp: a bubble needs headroom, so the window is 60 points taller than the pet. See *Known remaining gaps*.

### Batch 15 — A frame that costs what it should (user-requested: "lagging and freezing")

**Status: the price of a frame is now measured by tests; the fixes are landing behind those tests.** There is no local profiling on this machine (the dev PC cannot build an APK, let alone run a timeline), so the work is driven by counting what a frame *builds* rather than by measured frame times, and the numbers have to be confirmed on the phone with the next artifact.

What the audit found, with the file to blame named:

- `lib/` contains **zero `RepaintBoundary`**, so the sixty-per-second repaint of the dog drags the translucent HUD and the speech layer through the same blend pass.
- `FlatDogStage`'s paint delegate answers `shouldRepaint => true` unconditionally, and the home screen runs a 60-second `AnimationController..repeat()` that never stops — not on an idle dog, not when the app is backgrounded.
- Three `MaskFilter.blur` calls (the contact shadow, the body rim, the head rim) and a `canvas.drawShadow` in the bubble are paid every frame. A blur makes the raster thread build an offscreen mask; on the low-end Mali/Adreno parts this app has to survive, that is the single most expensive thing on the canvas.
- `bodyPaint` compiles the *same* `LinearGradient` over the *same* fixed rectangle once per body part — eight shaders per frame, thrown away at the end of it.
- The 10 Hz behaviour tick runs `jsonDecode` on the learning profile every time, and the audio controller pushes a volume command down the platform channel ten times a second while the dog moves.
- `main.dart` awaits the native LLM engine's `initialize` **before `runApp`**, which is the freeze people feel when opening the app rather than lag while using it.

**Plan:** wrap the pet layer in its own repaint scope and make `shouldRepaint` compare poses; hoist the gradient and the flat overlays into paints built once per painter; ground the pet with a soft-edged radial oval instead of a blurred mask and give the bubble a filled silhouette instead of a shadow pass; parse the learning profile once and reuse it until it is written; start the UI first and let the engine arrive when it is ready; stop the animation clock and the behaviour timer on lifecycle pause (the needs tick keeps running on purpose — a companion that stops being hungry in a pocket is not a companion). The user approved trading the soft blur for speed and asked to keep 60 fps while visible.

**What has landed against that plan:**

- The pet now paints inside its own `RepaintBoundary`, and a frame that changes nothing is not repainted: `FlatDogPainter.shouldRepaint` compares `pose` and `layout`, and `DogPose` has had value equality for it since `9ad88ba`. The layer delegate inside `FlatDogStage` still answers `true` — the breathing pose really does change every frame, so a gate there would save nothing, and no test asked for one.
- All three `MaskFilter.blur` calls are gone. The body rim is a plain stroked path, the contact shadow is a `RadialGradient` compiled once and stretched by the canvas transform, and the bubble's `drawShadow` is a filled silhouette offset by two and a half points. `test/pet_2d_paint_budget_test.dart` counts the paints handed to a probe canvas, and `test/pet_2d_hot_path_test.dart` refuses the words `MaskFilter` and `drawShadow` in the three hot files.
- `bodyPaint` compiles its gradient once per palette and shares it; the budget test proves the second frame reuses the shader the first one built.
- The 10 Hz tick no longer decodes the learning profile: `LearningProfileReader` keeps the text it last parsed and hands out a **copy** of the values, so an unwritten lesson cannot silently become the pet's memory. `fromPet` stays for the interaction path, which reads once per tap.
- `PauseInBackground` (`lib/core/utils/background_pause.dart`) stops the paint ticker, the behaviour timer and the remark ticker on `paused`/`hidden`/`detached`, and restarts them on `resumed`. `inactive` deliberately does nothing: a pet under a notification shade is still a pet the user can see. The observer detaches with the screen, which is what the "a screen that is gone is not told anything" test guards.
- **The position pollers are off; the flood the phone log showed is gone.** That log had the platform channel carrying roughly 2,000 messages a second — re-triggered one-shots stacked their callers until the main thread's message queue backed up — while the engine answered with `Skipped 12885 frames!`. The source was audioplayers' default `FramePositionUpdater`: it asks the platform for a playback position once per frame, and nothing in Rafiq listens to positions. `AudioService` now sets `player.positionUpdater = null` on its three static players (`rafiq-oneshot`, `rafiq-body`, `rafiq-steps`), and `test/audio_service_position_polling_test.dart` counts the polls against a fake platform and refuses any: red run `37043866297` failed exactly there (twenty polls in twenty pumps), green run `37044563779` reports **320 tests passed**.

**The cold-start reorder has landed, and the phone says it bought nothing — but it named the real cost.** `main.dart` now opens the database, starts the UI and only then lets the engine register; the awaited `FlutterGemma.initialize` before `runApp` is gone, and `test/startup_order_test.dart` reads the source itself to keep it that way — red run `37054288158` (commit `3447de5`) failed exactly there (`initialize` at index 842 before `runApp` at 1428), green run `37054724921` (commit `e754555`) reports **321 tests passed**. Then `am start -W` measured the two builds on the same phone: `Displayed +9s926ms` before the change against `+10s110ms` after it. The phase order moved exactly as designed (the model manager's line now lands after `runApp` and after both `ISAR CONNECT STARTED` banners), and the ten-second splash did not — because the load is not on our ordering: `flutter_overlay_window` 0.5.0's `FlutterOverlayWindowPlugin.onAttachedToActivity()` creates a `FlutterEngineGroup` engine running the `overlayMain` entry point **at every activity attach** — not on `showOverlay` — and `overlayMain()` opens Isar eagerly (`if (!Database.isReady) await Database.init()`), so every launch builds a second engine and opens a second database connection even when the floating stamp is never shown. Both logs carry the identical fingerprint that proves it pre-existing: two `ISAR CONNECT STARTED` banners under one shared VM-service line (FlutterEngineGroup engines share a Dart VM), two Impeller backends, two sets of `FlutterJNI.init`/`loadLibrary`/`prefetchDefaultFontManager` warnings.

Also still open in this batch: the audio controller's ten volume commands a second, the overlay isolate that `PauseInBackground` cannot reach, and a real frame-time trace — tests can count paints and the phone can show a clean log, but neither is a profiler. The frame-cost fixes and the reordered start have both been seen running on the phone in the 2026-10-02 passes recorded below.

### Batch 16 — More companions (user-requested)

The cat and the bunny are still drawn by the legacy `PetPainter`, while the dog owns the flat pipeline (`floating_pet_view.dart` says so out loud). Adding an animal must stop meaning "write another renderer".

**Plan, following the route the dog took:** a written design note first (parts, physics, what the animal does that the dog does not), then a species description that carries the numbers the current painter hard-codes — palette, ear shape and length, tail segment count and curl, leg length and gait cadence, body proportions — feeding the *same* pose channels (`earDroop`, `earFlick`, `tailAngle`/`tailMid`/`tailTip`, `stride`, `eyeOpenness`, the expression set). Each species then gets its own motion module only where its behaviour genuinely differs (a cat lands on its feet and its tail counterbalances; a bunny thumps and its ears swivel independently), and its own silhouette parts. One `FlatCompanionPainter` driven by a spec, so a new animal is a palette, a shape and a gait, not a second drawing codebase. Tests pin each species the way the dog is pinned: pose channels, and where the ink lands.

### Batch 17 — A voice for every feeling, for every animal (user-requested)

The dog ships eight sounds and `AudioService.feel` maps one vocalization per emotion for it; the cat has `meow.mp3`, `purr.mp3` and `happy.mp3` with no emotion map at all, and the bunny has none. Every animal needs its own set for the feelings the app already draws: joy, sadness, anger, playfulness, hunger, tiredness, loneliness, plus the movement sounds (steps, breathing, panting) that make the body read as weighted.

**Plan:** a registry keyed by `(species, emotion)` with a silent-but-documented fallback when a species has no file yet, so a missing sound is a known gap and never a crash; asset names and loudness normalised the way `dog_bark.mp3` is now; and a license row in `assets/sounds/SOURCES.md` for every file added — that table is not decoration, `meow.mp3` is CC-BY-SA and has to ship with attribution in the store listing. A test asserts every species resolves an emotion voice (or names the fallback) so a new animal cannot quietly arrive mute.

### Can the pet tell jokes on its own, in Arabic or English, when the AI is connected? (user question, 2026-09-29)

**Yes, and the hole it plugs into is already shaped for it.** `RemarkTicker` takes a `nextLine(double roll)` function, and `pickRemark` already answers in the language the app is showing — including four canned jokes in both ARB catalogues — while `AIService.generateReaction` receives the `AppLocalizations` it should speak in. Replacing that one function with an AI-backed source is the whole integration; nothing about the bubble, the schedule or the locale has to change.

Three guards are part of the feature, not follow-ups: a length cap (a model that writes a paragraph does not fit over a dog), a language check (`reaction_localization_test.dart` already rejects a Latin letter inside an Arabic line, and the same rule applies to generated text), and a rate limit. The honest cost: local generation runs on the CPU and starves the frame loop — that is exactly the "it freezes while it answers" complaint — so AI-initiated jokes have to be gated to the screen being on, and if they still hurt on low-end devices, to charging or to premium. The canned set stays as the fallback for every case where no model is ready.

## Known remaining gaps

| Gap | Why it matters | Planned batch |
|---|---|---|
| No bundled LocalLLM binary | Models are large and license-specific; the deterministic offline fallback remains available | 9 |
| Model install UI exists but is unproven on devices | The dialog is wired end to end, yet no physical-device run has confirmed install, link or vault paths | 9 |
| Generated APK is a debug artifact | Suitable for development smoke tests only, not store distribution | 11 |
| Real-device smoke test for touch and audio pending | Build success does not prove visual, audio or GPU behavior on Android hardware | Beta / 8–10 |
| APK size optimization pending | Current debug artifact is large because native and model-related dependencies are included | Beta / 9–11 |
| Test ad and purchase identifiers | Must be replaced before release | 11 |
| Release signing and Play Console metadata | Required for publication | 11–12 |
| Privacy, consent and terms review | Required for responsible distribution | 11 |
| Arabic copy is authored, not reviewed | A native speaker has not read the 114 strings, and legal text stays English only | 13 |
| Broader automated test coverage | Needed for migration and regression safety | 10 |
| Some tests still wait on wall-clock time | `pet_notifier_test` sleeps 1.6 s to observe the 1 Hz tick; the premium test had the same shape and was made deterministic via `PetNotifier.persistedToDisk`, but a fake clock would remove the class of flake | 10 |
| No raster icon for the store listing | The launcher icon is vector-only, which is right on-device but leaves Play Console without the 512x512 PNG it asks for; it has to be rendered from `ic_launcher_foreground.xml` before the listing is filled | 11–12 |
| The floating stamp still claims its whole 140x200 rectangle | `OverlayFlag.defaultFlag` is touch-modal, so the headroom a speech bubble needs is screen the user cannot tap; shrinking the bubble, or resizing the window only while the pet speaks, is the way out | 14 |
| The overlay reads the pet once at startup | A stamp that lives for hours speaks about the needs it was created with; it needs a refresh, or a line of its own from the main isolate | 14 |
| Flat 2D dog has been seen on the phone, but its irregularity has not | The animal roams, changes pose and answers touches on a real screen, and that is what the stills prove; a ~120 ms blink and two ears on different springs cannot be judged from photographs, so the organic motion still needs a human watching the screen rather than a capture of it | 14 |
| Feet still slide | One hip rotation drives a whole leg, so a paw can move sideways against its own step even though the gait and the landing now read correctly | 14 |
| The floating stamp runs a second Flutter engine at 60 fps | `flutter_overlay_window` hosts its own isolate and `FloatingPetView` repeats its own clock, so with the overlay on the phone rasterises two gradient animals at once; the stamp could drop to a slower cadence or pause while off-screen | 15 |
| The overlay engine is built and opens its own Isar at every launch | `flutter_overlay_window` spawns the `overlayMain` engine in `onAttachedToActivity` and that isolate calls `Database.init()` eagerly, so a cold start pays for a second engine and a second database connection even when the stamp is never shown; `overlayMain` should take a lazy loader instead | 15 |
| A local answer starves the frame loop | Generation is native but CPU-backend by design, so it competes with the UI and raster threads while it writes; capping tokens helps, and a real fix means lowering the model's thread priority or suspending animation while a reply is in flight | 15 |
| The cost of a frame has never been measured | Everything about performance here is counted from tests and code, because the dev machine cannot build or profile an APK; the next debug artifact needs a real frame-time read on the phone before any of it is called solved | 15 |
| The account's artifact allowance is oversubscribed 17× | Ten private repositories hold 8.8 GB of artifacts against the Free plan's 500 MB cap, so the `Upload debug APK` artifact step fails every run; the device-testable APK is fetched from the `ci-debug-latest` release instead, and trimming the account is the owner's decision rather than Rafiki's | — |

## Latest verification

The latest GitHub Actions verification of the localization branch is PR #9 (`ai/rafiq-l10n-rtl`, commit `53c5715`, run `36431702988`): Isar source generation, `flutter analyze` with zero issues, the automated suite at 66 passing tests, and `flutter build apk --debug` all succeeded, with the debug APK uploaded as an artifact. The release APK job still fails on purpose until production identifiers and release signing are configured. That run was repeated twice more (attempts 2 and 3) to confirm the premium-entitlement test is no longer timing-dependent; all three attempts were green. The localization slice itself first went green on run `36428994867` after two CI-caught defects: an unused local plus a redundant `dart:ui` import, and a widget-test probe that omitted `GlobalCupertinoLocalizations` and so made Flutter treat Arabic as unsupported. Earlier, commit `7ab6aec` on the consolidation branch passed the same gates (run `36053146407`).

The floating-bubble slice (`a712de2`) passed the same gates on run `36513262694` with 271 tests, and the localized-reactions slice (`ec5e7de`) on run `36514706338` with 274 tests and a debug APK. The 3D-removal commit that follows them is verified locally only (`flutter analyze` clean, 269 tests green) until its own run reports.

On the physical device, run `36514706338`'s debug APK installed on a Realme RMX3910 over ADB ("Performing Streamed Install / Success"), `com.rafiq.app/.MainActivity` started and its process stayed alive. No pixels were seen: the phone's keyguard was up, ColorOS returned an all-black `screencap` behind it, and `appops set ... SYSTEM_ALERT_WINDOW` was refused for the shell user, so the floating stamp could not be enabled either. A human has to unlock the phone before any visual claim is possible.

**The store identity and the brand were then seen on that screen (2026-09-29).** Commit `b5aa68b` passed run `36614316934`: `flutter analyze` with zero issues, **298 tests green**, debug APK built, and the release job red on purpose. `aapt dump badging` on that artifact reports `package: name='com.animai.rafiq'` with `application-label:'AnimAi'`. Installed over ADB on the Realme RMX3910, the ColorOS install sheet showed the companion's face as the launcher icon, the cold start painted the indigo field with that same mark centred in it (held roughly ten seconds on this device before Flutter's first frame — a debug build, so not a release number), and the app reached onboarding and then the home screen as `com.animai.rafiq/com.animai.rafiq.MainActivity`: the dog stood on the ground line, roamed across the viewport, changed pose between captures 350 ms apart, and the HUD chip followed it through `Motion: Walking` → `Celebrating` → `Playing`. What stills cannot prove is the *irregularity* of the blink and the independence of the two ears — a ~120 ms blink can fall entirely between two captures, so those two claims rest on the pose tests, not on this screenshot set. The old `com.rafiq.app` install is still on the phone beside the new one; Android treats them as unrelated apps, so nothing migrated.

**The frame-cost batch was pushed red-first and two of the reds were CI catching defects in its own fixes.** Run `36650049855` (commit `81a1ea3`, "stop the clocks when the phone puts the app away") failed the resume test because the observer's `switch` let `AppLifecycleState.resumed` fall through with `inactive`, so the clocks never came back — fixed in `e681e41`. Run `36656496359` (commit `0d2470a`, the learning-profile cache) failed the **Analyze** step on a `curly_braces_in_flow_control_structures` info that `dart format` itself introduced by wrapping a single-line `if` — fixed in `f5f296a`, and the lesson is written into the batch notes: format first, analyze after. The batch is green at run `36657823178` (commit `f5f296a`): Analyze reports "No issues found! (ran in 11.9s)", Test reports "319 tests passed.", and the debug APK artifact `rafiq-debug-apk` is 135,985,223 bytes; the release job stays red until signing and production identifiers exist. The paint-budget slice's green before it was run `36639692792` (commit `0887b42`, 310 tests). What the batch was missing — a screen to look at it on — arrived on 2026-10-02 (the two entries below): both builds ran on the Realme with a clean log, the companion and its bubble were seen mid-roam, and the reordered cold start was timed; what remains counted rather than measured is the real cost of a frame.

**The repository went private on 2026-10-01, which changed what a debug APK costs to keep.** Seventeen of the owner's public repositories were made private at his request; the three that publish GitHub Pages (`toufikben.github.io`, `privacy-policies`, `AI-Super-Cleaner-Privacy-Policy`) were deliberately left public, because Pages on a Free plan requires a public repository and two of those URLs are the privacy-policy links a Play Console submission must keep reachable. A private repository's artifact and cache storage counts against the Free plan's 500 MB allowance instead of being unmetered, and this repo had accumulated **56 `rafiq-debug-apk` artifacts totalling 7.42 GB** under `retention-days: 14` plus **1.78 GB of cache**. Commit `2e686fc` cuts both upload steps to `retention-days: 2`, and 55 of the 56 artifacts were deleted, leaving 130 MB. Run `36888770418` then verified the private repository still builds: Analyze "No issues found! (ran in 10.7s)", Test "319 tests passed.", and the debug APK uploaded as artifact `11176323094` at 135,985,227 bytes with the new two-day expiry. **The storage cap did not block that upload**, so the feared break did not happen — but the cache was left in place at its owner's choice and the 3 caches are hit by every run, so they will not age out on GitHub's 7-days-unused rule; the account's real allowance could not be read because the `gh` token lacks the `user` scope. If a future run fails at `Upload debug APK` or the `Post` cache step with a storage error, clearing those 1.78 GB is the fix.

**The audio-position flood is closed, red-first.** `test/audio_service_position_polling_test.dart` (commit `8f5f818`) drives the real `AudioService` against fake platform channels and counts `getCurrentPosition` calls; red run `37043866297` failed exactly on its expectation — twenty polls across twenty pumped frames, the `FramePositionUpdater` heartbeat behind the device log's ~2,000-messages-a-second flood. Commit `7c779f6` clears the updater on the service's three static players (`rafiq-oneshot`, `rafiq-body`, `rafiq-steps`), and run `37044563779` is green: Analyze clean, **320 tests passed**, debug APK built. That run is also where the predicted storage failure arrived — at `Upload debug APK`.

**The account, not the repository, ran out of artifact room — so the debug APK now ships as a release asset.** A cross-repository scan through `gh api --paginate` on 2026-10-01 measured roughly **38.3 GB** of artifacts across ten private repositories, nabd-rebuild alone holding about 29.8 GB: about 76× the Free plan's 500 MB allowance, far beyond anything this repository could have freed (GitHub's usage counters, on top of that, refresh on a multi-hour delay). Commit `a0decd9` routes around the quota instead: the `build-debug` job gains `contents: write` and a **Publish debug APK as a release asset** step that creates — or clobbers — the `ci-debug-latest` release with the freshly built `app-debug.apk`; release assets are billed outside the artifact allowance. The failing `Upload debug APK` step is left in place, so the run stays red at exactly that step while the cap holds. A fresh scan on 2026-10-02 puts the account at **8,762 MB** (nabd-rebuild fell to 220 MB) — still 17.5× over the cap; the cause of that drop is not recorded here. Run `37049784609` (commit `a0decd9`) is the first to carry the new step end to end: Analyze clean and **320 tests passed** in 2m27s, the debug build succeeded, **`Publish debug APK as a release asset` succeeded**, and `ci-debug-latest` — a published prerelease, not a draft — now carries `app-debug.apk` at 287,584,193 bytes for the next device check.

**The sound build was then seen running on the Realme, and the audio flood is gone from its log (2026-10-02).** The `ci-debug-latest` asset was fetched with `gh release download`, so the release-asset route has now carried a device check end to end. Installing over the previous build needs an `adb uninstall` first: every CI run signs with a freshly generated debug keystore, so `adb install -r` fails `INSTALL_FAILED_UPDATE_INCOMPATIBLE`. Onboarding selected the dog and took the name "Rafiq"; the home screen then drew the flat 2D companion across the viewport — three stills taken seconds apart show it walking right-to-left with its facing flipped and its size growing as it comes forward — while the HUD chip tracked `Playing` → `Walking` → `Resting`. An action tap raised the speech bubble above the dog's head ("Rafiq bounces forward, ready to play!") with its pointer tracking the animal, and `adb logcat -d` after several minutes of use contains **zero** `Skipped frames` messages and no ANR for `com.animai.rafiq` — where the pre-fix log read `Skipped 12885 frames!`. Home-then-resume brought the same companion back to the screen, walking again. No floating-stamp check was made in this pass.

**The cold-start reorder was pushed red-first and then measured against the build it replaced (2026-10-02).** `test/startup_order_test.dart` reads `lib/main.dart` itself — comments stripped — and asserts the first frame does not wait for the AI engine: red run `37054288158` (commit `3447de5`) failed on `FlutterGemma.initialize` at index 842 before `runApp` at 1428; green run `37054724921` (commit `e754555`) reports Analyze clean, **321 tests passed**, and `build-debug` publishing `ci-debug-latest` as usual (that job still ends red at `Upload debug APK` while the account is over the artifact cap). Installed on the Realme after the customary `adb uninstall` (fresh debug keystore per CI run), that asset (287,584,313 bytes) re-ran the companion on the screen — dog named "Rafiq", roaming, facing flip, joke bubble — with `adb logcat -d` free of `Skipped frames` and ANR. The number the slice existed for did not move: `am start -W` gives `Displayed +10s110ms` on the reordered build against `+9s926ms` before it. The log shows the reorder itself landed (the model manager's line is now after `runApp` and after both `ISAR CONNECT STARTED` banners), and the plateau's cause is the overlay plugin: at every launch `FlutterOverlayWindowPlugin.onAttachedToActivity()` builds a `FlutterEngineGroup` engine for `overlayMain`, whose eager `Database.init()` (main.dart:86) opens Isar a second time — the same two-ISAR-banner fingerprint appears in both logs, so it predates this change. Lazy-`overlayMain` is the queued follow-up.

## Release gates

A production release should not be tagged until the following gates are all green:

1. Clean checkout builds with documented Flutter, Java and Android SDK versions.
2. `flutter analyze`, `flutter test`, and a release APK/AAB build pass.
3. The flat 2D companion, its sounds and any remaining bundled art are licensed, optimized and reviewed on a real device.
4. Local chat works with and without an installed model, with a clear privacy boundary.
5. Test ad IDs, test purchase IDs and debug signing are absent from the release flavor.
6. Data deletion, consent, notification and model-storage behavior are documented and tested.
7. Play Console internal testing passes on representative Android devices.

## Shipped in v3.1 (2026-10-13)

- Cat and bunny on the procedural rig; nearby play-dates (Nearby Connections) with cat–dog chase and swats.
- Voice: whistle/clap/voice detector feeding the recogniser through a pipe; free-form commands understood by the on-device model.
- Authored jump, spin and roll-over; sleeping beds; AnimAi+ paywall with try-before-you-buy.

## Performance and battery: a standing rule for every feature

The app must stay light on every Android phone from 3 GB RAM up. Every AI feature below ships only with:

1. **A device tier.** RAM and CPU class decide the default model (230M on 2–3 GB, 1.2B on 4–6 GB, Gemma 4 E2B only on 6 GB+) and which features run at all. Low tier gets rule-based fallbacks, never a frozen screen.
2. **Work on demand, never on a loop.** The model runs on a user action or a rare scheduled moment (minutes apart), never per frame. No background inference while the screen is off.
3. **Short and cached.** Small token budgets, closed-label classification where possible, results cached (same question, same day = no second run).
4. **Battery and heat guards.** Below 20 % battery, in battery-saver, or when the phone reports thermal throttling, AI extras pause and the pet uses its built-in behaviours.
5. **Measured each release.** Cold start, frame time on the home screen, idle drain per hour and model latency are measured on the Realme (and a low-end phone) before merging; a regression blocks the merge.

## AI roadmap

1. **"Show it something" (camera, Gemma 4 vision, AnimAi+).** Point the camera at a ball, food, a real cat: the pet names it and reacts (wants to play, pretends to eat, gets jealous). One photo per tap, processed on the phone.
2. **An inner life.** Every few minutes (and on events) the model picks what the pet is thinking from a closed set, shown as a thought bubble ("still thinking about yesterday's ball…"), and the pet acts on it.
3. **A relationship memory.** It remembers the owner's name, events and habits from chat and returns to them ("how did the exam go?"); a short weekly letter in its own voice.
4. **Smart games.** 20 Questions (it guesses what you think of), riddles that adapt to the player, interactive stories where the pet is the hero and the owner chooses (story mode in AnimAi+).
5. **Hands-free conversation.** Call it, talk, it answers aloud, back and forth, through the existing ear and HearWindow.
6. **Empathy with the owner's mood.** Tone of messages and replies (never audio recording) informs a gentler pet and an offer to breathe together; the crisis-safety layer stays first.
7. **Pets talking in play-dates.** The two pets exchange short generated lines during a nearby play-date.
8. **A unique personality at adoption.** Likes, dislikes and quirks generated once, stored, and actually steering behaviour weights.

### Helper features (the pet as a clever friend)

9. **Idea partner.** "Help me find an idea for…" (a gift, a project, a post, a name): the pet brainstorms a short list in its own voice and can expand one.
10. **Maths helper.** Calculations and equations are solved by an exact on-device solver (arithmetic, fractions, percentages, linear and quadratic equations, unit conversion), so the answer is always correct; the model only explains the steps. A photo of an exercise is read with the vision model (step 1) on capable phones. Kids mode explains instead of just answering.
11. **Real-life problem solving.** Practical, step-by-step suggestions for everyday problems (organising a day, a budget, a conflict with a friend, studying), always framed as suggestions; health, legal and money questions get general information plus "see a professional", and the crisis layer always wins.
12. **Daily planner coach.** Turns a messy message ("exam Thursday, gym, call mum") into a plan with reminders, using the existing reminder parser.
