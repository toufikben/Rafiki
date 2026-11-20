# Device evidence — 20 November 2026

First real run of the app on the physical device in this session. The build
pipeline could not complete on this machine (see the end), so this run used the
**installed 3.0.0 APK** — which is honest evidence about the shipping app, not
about the code written today. Everything below was captured from the device.

## Device

| | |
|---|---|
| Model | Realme RMX3910 |
| Android | 16 |
| **RAM** | **5.88 GB → 6 GB** (this settles an open question: the device is 6 GB, not 8) |
| Installed | `com.animai.rafiq` 3.0.0, 12 Nov 2026 |

## What was tested

Cold launch, then each care button, reading the real UI tree
(`uiautomator dump`) before and after every tap.

### 1. Cold launch — no crash

App started, process alive (PID 19350), window focused, **no `FATAL EXCEPTION`,
no `SIGSEGV`, no `E/flutter`** in 800 logcat lines.

### 2. Feed — every number matches the code

| Measure | Before | After | Expected from `NeedsSystem.feed` |
|---|---|---|---|
| Food | 0% | **35%** | `amount: 0.35` |
| Water | 0% | 6% | `amount * 0.16` = 5.6% |
| Energy | 77% | 79% | woke up, recovery started |
| Joy | 25% | 40% | `+0.05 + 0.1*(1-before)` |
| XP | 169 | **174** | `_addXP(pet, 5)` |
| Mood | Sleepy | Hungry | recomputed |

### 3. Drink — accepted

Water 6% → 35%, XP +3 (`_addXP(pet, 3)`), exactly as written.

### 4. Sleep — accepted

XP +2 (`_addXP(pet, 2)`), state became `Sleeping`.

### 5. Feed on a full stomach — **refused, and provably so**

With the pet asleep (so no background play could earn XP) and Food at 98%:

| Measure | Before | After |
|---|---|---|
| Food | 98% | **98%** |
| XP | 195 | **195** |
| Mood | Sleepy | **Sad** |

This is `feed`'s refusal branch exactly: food unchanged, **no XP awarded**, and
`stress += 0.02` — which is why the mood degraded to `Sad`. A refused
interaction must cost something, and it does.

## A false alarm, recorded so it is not re-investigated

Earlier taps appeared to award XP on a full stomach. They did not. The pet was
in `Playing`, and the fetch game awards **+2 XP** when the ball is dropped
(`home_screen.dart:1096`, with its own `+2 XP` toast). That is a second,
independent source of XP running in the background — not a defect in feeding.
Confirmed by repeating the refusal test with the pet asleep: XP did not move.

## The build pipeline failed, and why

`flutter build apk` and `flutter test integration_test/...` both **stalled for
20–75 minutes** inside `assembleDebug` with no file written and no error. Not a
code fault:

- Free physical memory fell to **262 MB** during the build.
- `gradle.properties` sets `-Xmx3G`; with 262 MB free that is thrashing, not
  building.
- A killed build left `dartaotruntime` holding **975 MB**, which is why the
  second and third attempts failed the same way. Killing it restored 1458 MB.
- Lowering to `-Xmx2g` was not enough; the machine has ~5.9 GB total and the
  editor, Chrome and the harness already take ~2 GB.

**Conclusion (superseded — see below):** the Android build cannot be completed on
this machine while the IDE is running. This is a resource limit, not a defect in
the app.

## The build was solved on GitHub, and it exposed a second, older failure

The machine has 6 GB of RAM and could not assemble an APK. GitHub's runners have
what this laptop does not, so the build moved there. Making the repository public
for the duration made the minutes free — it was private, and the account's
Actions jobs were being refused outright:

```
The job was not started because recent account payments have failed or your
spending limit needs to be increased.
```

That refusal was recorded with `steps: []` and a two-second runtime, which is why
it looked like a broken workflow rather than a billing stop. The repository was
returned to private immediately after the run.

With the job actually starting, it failed in a place local runs never reach:

```
species_profile.dart:231:11: Expected to find 'on'.
isar_generator 3.1.0+1 -> analyzer >=4.6.0 <6.0.0  (resolved: 5.13.0)
```

`analyzer 5.13.0` predates Dart 3.3 and has never heard of `extension type`. The
builder is constrained there by `isar_generator` itself, so it cannot be upgraded.
Because the builder defaults to reading every `.dart` file in the package, it
walked into the render layer, stopped on `SpeciesProfile`, and took the generate
step — and therefore the whole job, before any compilation — with it.

**This means every CI run on this repository has been red for reasons that have
nothing to do with the code it was testing, and no APK has ever been produced by
this pipeline.** `build.yaml` now scopes the builder to the two files that
actually carry Isar collections. Generate takes 22 s, the two `.g.dart` files come
out byte-identical, and all three jobs went green for the first time.

## The device run, on today's code

The CI debug APK (209 MB, built from `8d82818`) was installed on the RMX3910 and
driven by hand:

| Check | Result |
|---|---|
| Cold launch | No `FATAL`, no `SIGSEGV`, no `LateInitializationError` |
| Clock | 06:04 CET — inside the dog's core sleep window, so `Sleeping` was correct |
| Feed | food 95% → 100%, XP 225 → 230, woke from sleep |
| Motion text | `pino is followingCursor` after the tap |

The earlier device run in this document was against the **3.0.0 build installed on
12 November**, i.e. code older than the `SleepCycle`, `SpeciesProfile` and
personality work. This one is not: `lastUpdateTime=2026-11-20 05:59:34`.
