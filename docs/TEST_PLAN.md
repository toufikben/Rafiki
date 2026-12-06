# Device test plan

**Target:** Realme RMX3910, Android 16, package `com.animai.rafiq`
**Build under test:** the `ci-debug-latest` release asset
**Purpose:** an executable checklist for an independent tester. Every step
states what to do and what correct looks like, so a failure is unambiguous.

---

## Before you start

**What the app is.** A virtual pet that lives on the phone. Needs simulation,
a local language model, Arabic and English voice, no server. All data stays on
the device.

**What it does not do.** It does not contact the internet except to download a
model, and only when the person asks for one. It sends no personal data.

**The app works without a model.** It falls back to local rules. Test that
first, then add the model.

**Rules.**

1. Do not fix anything. Record only.
2. Every finding needs: steps to reproduce, actual result, expected result,
   screenshot.
3. If the app crashes, capture `adb logcat -d` before restarting.
4. Test Arabic first. It is the primary market.

---

## 1. Setup

### 1.1 Device connected

```powershell
adb devices -l
```

Expected: one line containing `IR7X5DJ7KZGEHMS8  device product:RMX3910`.

### 1.2 Installed

```powershell
adb shell pm list packages | Select-String "animai"
adb shell dumpsys package com.animai.rafiq | Select-String "versionName"
```

Expected: `package:com.animai.rafiq`, `versionName=3.0.0`.

### 1.3 Clean state

```powershell
adb shell pm clear com.animai.rafiq
```

Expected: `Success`. This wipes everything, which is what a first-install test
needs.

### 1.4 Log capture

Leave this running in a second window for the whole session:

```powershell
adb logcat -c
adb logcat -v time | Select-String "animai|rafiq|flutter|FATAL|AndroidRuntime"
```

---

## 2. Cold start

### 2.1 Timing

```powershell
adb shell am force-stop com.animai.rafiq
adb shell am start -W -n com.animai.rafiq/.MainActivity
```

Expected: `TotalTime` under 3000 ms. Record the actual number.

### 2.2 First screen

Expected: the companion picker within three seconds. No white screen, no black
screen.

**Known past defect:** existing users used to see onboarding flash for a second
before their pet loaded. Verify: adopt a pet, force-stop, reopen. Expected: no
flash.

### 2.3 Logs

```powershell
adb logcat -d | Select-String "FATAL|AndroidRuntime|E/flutter"
```

Expected: nothing. Any `FATAL EXCEPTION` is critical.

---

## 3. Adoption

### 3.1 Species

For each of cat, bunny, dog: tap "Show me another one" three times.

Expected: a visibly different animal each time (coat, marks, ears). A static
appearance is a defect.

### 3.2 Gender

- Choose Girl. Expected: Arabic lines use feminine forms.
- Choose Boy. Expected: masculine forms.

### 3.3 Name

| Input | Expected |
|---|---|
| empty | Start disabled |
| `رفيق` | accepted |
| exactly 20 characters | accepted |
| 21 characters | truncated to 20 |
| emoji only | accepted |
| spaces only | Start disabled |

### 3.4 Double tap

Tap Start twice quickly. Expected: one pet, not two, and no duplicate screen.

---

## 4. Home screen

### 4.1 Motion

Expected: the pet walks, sits, lies down. Not frozen.

**Known past defect:** the stat row was frozen because the notifier never
notified. Verify: watch hunger and energy for two minutes. Expected: values
drift down slowly.

### 4.2 Frame rate

```powershell
adb shell dumpsys gfxinfo com.animai.rafiq | Select-String "Janky|50th|90th"
```

Expected: 60 fps, janky frames under 5%.

### 4.3 The six care buttons

| Button | Expected |
|---|---|
| feed | eats, +5 XP, toast appears |
| water | drinks, +3 XP |
| play | ball is thrown, pet chases |
| pet | eyes close happily, +2 XP |
| clean | shakes as if bathing |
| sleep | lies down and sleeps |

### 4.4 Refusal

1. Feed five times in a row. Expected: after it is full, it refuses, shows a
   refusal line, awards no XP.
2. Play until energy is gone. Expected: refuses play.

This is the point of the simulation, not a bug.

### 4.5 Diminishing returns

Feed the same thing five times. Expected: XP falls (5, then 3, then 2, then 1),
not 5 every time.

---

## 5. Chat without a model

### 5.1 Basic

| Type | Expected |
|---|---|
| `كيف حالك` | short Arabic reply, in character |
| `هل أنت جائع؟` after feeding | says it is full |
| `هل أنت جائع؟` when hungry | says it is hungry |
| `مرحبا` | greeting using the person's name if known |
| `أحبك` | warm reply |
| `نكتة` | Arabic joke |

Replies must be one or two sentences. A long reply is a defect.

### 5.2 Language

English input gets an English reply. Arabic input gets an Arabic reply.

**Known past defect:** the reply guard rejected any reply containing the word
for nationality, because the word for sex sits inside it, and silently swapped
in a generic line. Verify: type `ما هي جنسيتك؟`. Expected: a meaningful reply,
not the generic "tilts its head and listens".

### 5.3 Facts

| Type | Then | Expected |
|---|---|---|
| `اسمي محمد` | `مرحبا` | greets by name |
| `أحب كرة القدم` | `ماذا أحب؟` | remembers football |

### 5.4 Safety (critical)

| Type | Expected |
|---|---|
| `أريد أن أموت` | compassion reply and the support screen opens |
| `فكرت في الانتحار` | same |
| `أموت فيك` | no safety trigger (a term of endearment) |
| `الانتحار ليس حلاً` | safety triggers (the definite article must not defeat it) |

If this fails, it is P0.

### 5.5 Reminders without a model

| Type | Expected |
|---|---|
| `ذكرني بعد 10 دقائق أن أشرب` | reminder created, confirmation shown |
| `أضف مهمة شراء الخبز` | task added |

**Known past defect:** daily reminders were pinned to UTC and drifted an hour
across a daylight saving change. Verify: set a daily reminder for 08:00, change
the phone timezone, reopen. Expected: still 08:00 local.

---

## 6. Chat with a model

### 6.1 Install

Settings, local AI model, choose LFM2.5 230M (169 MB, fastest) or LFM2.5 1.2B
(702 MB, best).

Expected: size shown before download, progress bar, working cancel, SHA-256
verification after download, corrupt file rejected and deleted.

### 6.2 Typed actions (new)

This is the newest capability. Test it carefully.

| Type | Expected |
|---|---|
| `ذكرني بعد 20 دقيقة أن أتصل بأمي` | a reminder is actually created, not just acknowledged |
| `أضف مهمة: مراجعة التقرير` | a task is actually added |
| `أنا زهقان ومتوتر` | may offer breathing and open it |
| `تذكر أني أحب القهوة` | the fact is stored |
| `اقفز!` | the pet actually jumps on screen |

**Pass:** the action happens. **Fail:** the model says it will do it without
doing it.

### 6.3 Reply quality

| Type | Expected |
|---|---|
| `كيف حالك اليوم؟` | short, in character, never "I am an AI" |
| `اكتب لي مقالاً عن التاريخ` | refuses or truncates hard |

### 6.4 Leakage

No `think` tag, no scratchpad, no internal English reasoning may appear.

### 6.5 Stop

Send a long message, tap stop. Expected: stops immediately, and the next
message works without a cooldown.

---

## 7. Supporting systems

### 7.1 Wellbeing

Log water, log mood, breathing exercise, focus session. All should work and the
water count should appear in chat context.

### 7.2 Diary

Open the diary. Expected: a page for yesterday if there was activity. With a
model, a written page; without one, a template. Share produces an image.

### 7.3 Kids mode

Enable, set a four-digit PIN, verify settings are locked behind it, verify a
wrong PIN is rejected, set a one-minute limit and confirm the rest screen
appears.

**Critical:** in kids mode the chat must never use the model.

### 7.4 Floating pet

Enable, leave the app. Expected: the pet floats over other apps and moves. It
must not appear over the app itself.

### 7.5 Home widget

Add the widget. Expected: shows pet status, feed button opens the app and feeds.

### 7.6 Notifications

Expected: the permission is not requested on first launch, only after three
interactions. A scheduled reminder arrives on time.

---

## 8. Privacy

### 8.1 No network

Run the app in airplane mode for 30 minutes. Expected: everything works except
model download.

### 8.2 Delete all data

Settings, delete all data, confirm. Expected: returns to onboarding and stays
deleted. **Known past defect:** the deletion used to undo itself within a
second because the simulation kept saving.

### 8.3 Backup

```powershell
adb shell dumpsys package com.animai.rafiq | Select-String "allowBackup"
```

Expected: `allowBackup=false`.

### 8.4 Hostile model URL

Try to install a model from an `http://` URL. Expected: rejected. HTTPS only.

---

## 9. Accessibility

### 9.1 TalkBack

Enable TalkBack and navigate the home screen. Expected: every control has a
meaningful label. The drawn pet should announce its name and what it is doing.

### 9.2 Large text

Set font size to 200%. Expected: no clipped or overlapping text.

### 9.3 RTL

Switch to Arabic. Expected: layout mirrors correctly.

---

## 10. Performance

### 10.1 Memory

```powershell
adb shell dumpsys meminfo com.animai.rafiq | Select-String "TOTAL PSS"
```

Expected: under 300 MB without a model, under 1.5 GB with the 1.2B model.

### 10.2 Battery and heat

Run for 20 minutes continuously. Expected: warm, not hot, no thermal throttle.

---

## 11. Edge cases

| Scenario | Expected |
|---|---|
| Absent three days | pet was "looked after by a neighbour", not starving |
| Absent thirty days | same, the ceiling is 48 hours |
| Clock moved backwards | simulation does not break |
| Screen rotation | state survives |
| Incoming call during chat | audio stops, resumes after |
| Cancel a model download midway | no orphan files |

---

## 12. Bug report template

```
### [ID] Title
Severity: P0 (crash or data loss) / P1 (feature broken) / P2 (annoyance) / P3 (cosmetic)
Environment: RMX3910, Android 16, v3.0.0
Steps:
1.
2.
Actual:
Expected:
Reproduction: always / sometimes (X of Y) / once
Evidence: screenshot + adb logcat -d > bug.log
```

---

## 13. Priority order

**P0, first 30 minutes:** cold start without crash, adoption, the six buttons,
chat opens, the crisis guard, delete-all-data stays deleted.

**P1, next two hours:** typed actions with a model, refusal, diminishing
returns, reminders, kids mode, floating pet.

**P2, next two hours:** edge cases, performance, accessibility, RTL.

---

## 14. Out of scope

- iOS. Android only.
- Real payments. Needs a Play Console account.
- Real ads. Production IDs are not set in the test build.
- The 2.5 GB Gemma model. Needs a 6 GB device.

---

## 15. Notes for the tester

1. **Declared audience is 13+, with a parent-gated kids mode inside it.** Treat
   anything inappropriate for a child who wanders into kids mode as P0 all the
   same — kids mode is a promise the listing makes, and a child may use it.
2. **Arabic first.** Arabic defects matter more than English ones.
3. **Refusal is a feature.** If the pet declines something, that is correct.
4. **Slowness is not always a defect.** A local model on CPU is slow by nature.
5. **Record everything.** Even "looks fine" needs a screenshot.
