# Flat 2D pet renderer — design

**Date:** 2026-09-28
**Status:** approved by the user for implementation (dog first; 3D kept until an on-device comparison decides its fate)
**Scope:** a professional, high-fidelity flat-shaded 2D pet drawn with `Canvas`, driven by physics-based secondary motion. Dog is the first species; the module is built so cat and bunny reuse the same language.

## Art direction (and the line we do not cross)

The user's reference is *Ori and the Blind Forest* (Microsoft). **We do not copy its characters, artwork, environments or assets.** What we take is the set of general, public, well-known craft principles that make a 2D creature feel alive — the same techniques taught in every game-animation course:

- **Spring-based secondary motion with a little overshoot.** Body parts lag behind the torso, then overshoot slightly past their target, then settle. This is what makes a tail or an ear read as "alive" instead of "rotating at a fixed rate".
- **Deliberate offsets between parts.** Ears and tail react a beat *after* the body, so the animal has perceived weight and mass.
- **Warm key light plus a cool rim light.** A soft top-light gradient and a thin edge highlight give flat shapes depth and mood without any 3D.
- **Squash and stretch on impact/land.** A small deformation on landing or a jump sells physical contact.
- **Breathing, blinking, look-at-pointer.** The three cheapest, highest-value "alive" cues. Idle creatures without them read as static images.

These are techniques, not intellectual property. The final character is original.

Concrete rendering definition for the shading, so "soft gradient" and "rim light" are not open to interpretation:

- **Body fill:** a vertical `LinearGradient` on the body/torso `Rect` from `bodyLight` (top, ~15% lighter) to `bodyBase`, plus a subtle `RadialGradient` highlight ellipse on the upper chest.
- **Rim light:** a 2px stroke arc along the top-outer edge of the head and back, in a `rimColor` (warm-tinted lighter shade), drawn as a clipped `Path` over the body fill — not a full outline, only the lit edge.
- **Shading tone:** all shading is done by drawing translucent `Paint`s (black at 6-10% for form shadow, white at 8-12% for highlight) over a flat base colour — no bitmap textures, no per-pixel work.

## Problem this solves

- The pet is the product's identity, and today it is the weakest layer.
- The 3D dog path is a **static prototype GLB** (the shipped manifest says the authored clips are a Batch-8 contract, not present in the asset), so the 3D "promise" is not a delivered animation today.
- The 2D fallback (`pet_painter.dart`) runs for all species but draws geometric primitives — light and crash-proof, yet plain. The user describes it correctly as "the limited, simple look".
- The dog mounts `DogSceneView` *on top of* the 2D fallback (`home_screen.dart:248-256`), so both render paths are live simultaneously — that is the device cost, not the 111 KB GLB.
- Species are visually inconsistent: cat and bunny are flat shapes, dog is 3D. They are not one family.

## Goals

1. One attractive, light, on-device cartoon language for every species, drawn with `Canvas` (no GPU, no sprite atlas, no downloaded art).
2. Physics-based secondary motion (breathing, blinking, spring tail/ears, look-at-pointer, squash/stretch) so the pet reads as alive at idle.
3. Drive visuals from the **existing** engine unchanged: same `PetState`, same `BehaviorType`, same interaction actions, same audio, same `AnimatedBuilder` ticker.
4. **Delete nothing until the user has seen it on their own phone.** The 3D dog stays reachable in the same build behind a toggle, so the two can be compared side by side.

## Non-goals

- No change to the behaviour, AI, notification, database or commerce systems.
- No 3D authoring pipeline (the Batch-8 rigged-GLB contract stays a separate track; this design does not depend on it).
- No sprite-sheet or external art pipeline in this batch — everything is drawn in code.

## Architecture

```
lib/render/pet_2d/
  springs.dart          // pure maths: spring-damper, oscillator, squash/stretch helpers
  flat_pet_pose.dart    // the pose data classes (DogPose etc.) — plain numbers
  flat_pet_parts.dart   // reusable drawing primitives: eye, ear, tail, leg, soft shading, rim light
  flat_dog_motion.dart  // (behavior, time, impulses) -> DogPose   [pure, testable, no drawing]
  flat_dog_painter.dart // DogPose -> pixels                       [consumes numbers only]
```

Rules that keep it maintainable and testable:

- **Pure functions everywhere.** Every helper takes numbers and returns numbers or draws and returns void. No widget state, no timers, no `DateTime.now()` inside painters. A widget test can pin a frame.
- **One pose type per species.** `DogPose` is a flat bag of numbers (leg spread, body squash, head tilt, tail angle, ear droop, eye openness, body lean…). `flat_dog_motion.dart` computes it; the painter only consumes it. Adding a behaviour = a line in `motion`, **zero** drawing changes.
- **Physics, not keyframes, for the living parts.** Tail, ears, and the body bob run on the spring/oscillator helpers in `springs.dart`, not on `sin()` sweeps. Overshoot is the point.
- **Deterministic input.** Pose is derived from the animation controller value and a small mutable `MotionState` of impulses, so tests are deterministic.

## Behaviour mapping (10 `BehaviorType` values -> 10 poses on the same parts)

| Behaviour | Pose |
|---|---|
| idle | neutral, breathing, slow tail sway, periodic blink, occasional ear twitch |
| walking | 4-beat leg alternation, small body bob, gentle head bob |
| running | wider leg spread, forward lean, faster tail, motion dust |
| sleeping | curled squash, eyes shut, ears down, slow deep breath, "z" |
| eating | head lowered, small chew bob |
| playing | bounce impulse (spring), fast tail, ears up |
| followingCursor | head + eyes track the pointer, body mostly still |
| hiding | body lowered behind the shadow, only eyes peeking |
| begging | front-up sit, ears up, fast tail |
| celebrating | two quick spring hops, ears perked, sparkle particles |

Interactions (`feed`, `play`, `pet`, `clean`, `drink`) keep firing the same audio (`DogAudioController` / `playHappy` / bark); the visual reacts through the same behaviour engine, so no audio logic changes.

## Audio-visual coupling (the Ori-style polish)

- **Anticipation + follow-through:** the pet presses down just before a hop, then the spring overshoots. Barks sync a small head + ear snap.
- **Reactions:** pat → spring ear flick + tail whip; feed → chew bob; play → double hop + sparkles.
- **Idle life:** occasional blink, ear twitch, tail sway, a slow breath — so it never looks frozen.

## Device review build (this batch's deliverable — the decision gate)

The dog is built as **2D on top of the existing 3D, toggled by a control in the home screen**, because the decision to remove 3D must be made **by eye, not by argument**:

- A single switch in the home app bar toggles `3D` / `2D` for the dog. Both paths already exist, so the switch is thin.
- Ship as a CI debug APK artifact; install on the Realme phone with `adb install`.
- Compare on the real device: animation quality, frame smoothness, battery/heat, memory.

**Decision gate after the device run (the user's call):**
- 2D clearly better → delete `DogSceneView`, the `flutter_scene` dependency and `dog.glb`; move cat/bunny onto the same 2D language next batch.
- 2D not convincing → keep 3D, iterate the 2D painter with the device feedback, delete nothing.

## Testing

- Unit tests for `springs.dart`: a spring settles, a spring overshoots once, an oscillator stays bounded, squash/stretch is reversible.
- Unit tests for `flat_dog_motion.dart`: blink closes the eyes inside a known window; tail angle bounded; sleeping squash < idle squash; each of the 10 behaviours returns a distinct, finite pose.
- Widget test: mounting the dog painter for all 10 behaviours must not throw and must emit drawing ops.
- Existing suite stays green (66 tests at time of writing).

## Risks

- **"2D still looks plain on device"** — a design risk, not a correctness risk; the device review build is the mitigation. Given the user's high bar, the painter is the part most likely to need device-driven iteration.
- **Scope discipline** — only the dog is rebuilt now. To avoid the app looking inconsistent, the spec requires cat/bunny reuse the same module and language next batch rather than inventing a second style.
- **Native `flutter_scene` removal** is deliberately *not* in this batch; it is the user's decision after the on-device comparison.
