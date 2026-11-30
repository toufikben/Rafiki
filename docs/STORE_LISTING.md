# Store listing — grounded draft, NOT submitted

This is the text and field plan for Google Play. Every claim below is tied to
code in this repository. Anything that needs a device screenshot or a live
store check is marked **not yet verified** and must not be published as fact.

Last read of the code: `main` at `28e4ef6`.

---

## 1. Titles (30-character Play limit)

| Locale | Title | Chars |
|---|---|---|
| Arabic (primary) | `رفيق: حيوانك الأليف الذكي` | 25 |
| English | `Rafiq: Smart Virtual Pet` | 24 |

`Rafiq` is kept in both titles: it is the app's name in the package
(`com.animai.rafiq`) and the name the pet uses for itself in the chat.

## 2. Short description (80-character limit)

**Arabic**
`حيوان أليف يتذكر يومك، يحدثك بالعربية وينمو معك. بلا حساب أو إنترنت.`

**English**
`A pet that remembers your day, talks in Arabic and grows with you. No sign-up.`

Both state the three things the app genuinely does and the one thing it
genuinely does not need: an account. "No internet" is **not** claimed in the
short description because model downloads and ads do use `INTERNET`.

## 3. Full description

### Arabic

```
رفيق حيوان أليف يعيش على هاتفك. يراك، يسمعك، ويتذكر ما تقوله له.

تحدث معه
تحدث بالعربية أو بالإنجليزية. رفيق يرد عليك بصوت طبيعي بـ٣١ لغة، ويفهم
أنك توقفت عن الكلام بدل أن يقطعك مؤقتاً. يعرف متى تضحك ومتى تكون هادئاً
من نبرة الصوت فقط، دون أن يحفظ كلامك أو يرسله لأي جهة.

يتذكر يومك
يسألك في الوقت المناسب، ويكتب معك مفكرة يومية، ويحتفظ برسائل مغلقة تفتحها
بعد ثلاثين يوماً. يسألك عن الماء والخطوات والمهام ويعرف ردّه من بياناتك
المحفوظة على الجهاز، لا من خادم.

يلعب ويتطور
ثلاث ألعاب صغيرة بلا مؤقت ولا نقاط ولا خسارة. صور تلتقطها للعرض عليه تبقى
على هاتفك، وبطاقة تعارف بم رمز QR تشاركها مع أصدقائك بلا خادم. يكبر رفيق
عمره ويتغير شكله على مدى شهور، وله خمس مراحل آخرها "شيخ" بعد ١٨٠ يوماً.

تهدئة وتركيز
مساحة للهدوء، وتذكيرات للشرب والراحة، ومشية تحسب خطواتك معاً، وتقرير أسبوعي
يرى فيه ولي الأمر أرقاماً فقط.

خصوصية الطفل
وضع الأطفال بمفتاح PIN، بلا إعلانات، ولا يصل فيه الحوار إلى النموذج.
كل الحوار والذكريات والصور والرسائل محفوظة على الجهاز. لا حساب، لا رفع،
لا خادم محادثة.

تنزيل النموذج اختياري؛ التطبيق يعمل بدونه بردود جاهزة من جهازك.
```

### English

```
Rafiq is a virtual pet that lives on your phone. It sees you, hears you, and
remembers what you tell it.

Talk to it
Speak Arabic or English. Rafiq replies in a natural voice in 31 languages,
and knows when you have stopped talking instead of cutting you off on a timer.
It hears how you sound from loudness alone — never from a stored transcript.

It knows your day
The pet speaks up at the right moment, writes a diary with you, and seals
letters you can open thirty days later. Ask how much water you drank, how
many steps you walked, or what your next reminder is: the answer comes from
data stored on your device, not from a server.

Play and grow
Three small games with no timer, no score and no losing state. Photos you
take for Show and Tell stay on your phone. A QR friend card can be shared
without an account or a server. Rafiq grows over real months, with a fifth
Elder stage after 180 days.

Calm and focus
A dedicated Calm space, care reminders, a shared walk that counts your steps,
and a weekly report that shows a parent numbers only.

Built for children
Kids mode is PIN-gated, ad-free, and keeps conversation away from the model.
All chat, memories, photos and letters stay on the device. No account, no
upload, no chat server.

Downloading the on-device model is optional; without it the pet answers from
the phone itself.
```

**Verified against code:** voice picker and VAD (`55243ed`), tone (`cda6470`),
intent gate (`bacd287`), five tabs, Calm space, More > Play screens, letters,
diary, habits, kids mode, QR cards, Elder stage. **Not verified on a device in
this session:** voice audio quality, on-screen reading of the full description,
and the purchase flow.

## 4. ASO — keyword strategy

Play indexes the title, short description and full description; keyword stuff
is not accepted. The repeated, meaningful terms are:

- Arabic primary: `حيوان أليف`, `حيوان افتراضي`, `رفيق`, `تطبيق أطفال`, `مفكرة`, `تهدئة`
- English secondary: `virtual pet`, `AI pet`, `arabic chat`, `kids`, `diary`, `calm`

Category: **Entertainment** primary. Secondary candidate: **Parenting** — only
if the parenting/kids framing survives review; the app is not an educational
curriculum, so **Education** would be a misleading tag.

Do **not** claim `AI chatGPT`, ` therapist`, `autism therapy` or ` OCR` in
metadata. The app has a crisis guard and autism-oriented design rules, but it
is not a medical or therapeutic product and has no OCR path.

## 5. Fields to fill in Play Console (not yet filled)

| Field | Value / decision |
|---|---|
| App name | as in section 1, per locale |
| Short description | as in section 2, per locale |
| Full description | as in section 3, per locale |
| Category | Entertainment; Parenting only if accepted |
| Tags | Virtual pets, Role playing, Kids |
| Content rating | IARC questionnaire — must be answered in Console, not inferable from code |
| Data safety | use `docs/PLAY_COMPLIANCE.md`; ads and billing collect identifiers, chat does not leave device |
| Target audience | Families / children; confirm in Console |
| Ads declaration | yes — AdMob present; kids mode suppresses ads |
| In-app purchases | yes — `rafiq_premium_lifetime`, `rafiq_monthly` |
| Restricted permissions | declaration forms for overlay, notifications, audio, camera, usage stats — see compliance pack |
| Privacy policy URL | **required, not yet created** — must be published before submission |
| Store listing video | none; no video asset exists |
| Promo graphic / feature graphic | **not yet created** |
| Screenshots | **not yet captured** — see section 6 |

## 6. Screenshot plan — capture from the device, not generated

Phone screenshots at 720×1600 on the Realme RMX3910, Android 16. No image
assets are shipped in the app, so every store image must be a real capture.

1. **Home** — pet on the floor with the five named tabs visible. Proves the
   navigation redesign.
2. **Talk** — a short exchange in Arabic, mic ring visible. Proves voice + chat.
3. **Settings → language row** — spoken-language dialog open, showing the
   native language names. Proves the 31-language offer.
4. **Calm** — the dedicated tab with its tools in the fixed order.
5. **More > Play** — the games grid, including Show and Tell and letters.
6. **My day** — diary or weekly report.

Never capture below y≈1500 (gesture bar overlap) and never capture a screen
still showing a loading spinner. Each capture must be checked on the device
before it is used — a screenshot of a broken state is worse than no screenshot.

## 7. Gate before submission

1. Full app inspection on the device — **not done**.
2. Purchase flow check after the app is uploaded for review — **not done**.
3. Screenshots captured from the device — **not done**.
4. Privacy policy published — **not done**.
5. IARC questionnaire answered — **not done**.

This document is a draft. It is not evidence that the store page exists.

---

## 7. What was actually entered in Play Console (2026-11-30)

App: `AnimAi` / `com.animai.rafiq`, app id `4972590184395313221`.

| Field | Value entered | State |
|---|---|---|
| Default (en-US) app name | `AnimAi: Smart Virtual Pet` (25 chars) | Saved as draft |
| Default (en-US) short description | `A pet that remembers your day, talks in Arabic and grows with you. No sign-up.` (78 chars) | Saved as draft |
| Default (en-US) full description | 1,342 chars, name replaced with AnimAi | Saved as draft |
| Arabic app name | `AnimAi: حيوانك الأليف الذكي` (27 chars) | Saved as draft |
| Arabic short description | `حيوان أليف يتذكر يومك، يتحدث بالعربية وينمو معك. بلا حساب.` (58 chars) | Saved as draft |
| Arabic full description | 1,040 chars | Saved as draft |
| App category | Entertainment (App) | Saved |
| Tags | Communication, Early childhood education, Entertainment, Humor, Personal assistant | Already set |
| Store contact website | privacy policy raw URL (GitHub gist) | Saved and published |
| Privacy policy | `https://gist.githubusercontent.com/toufikben/4c8ccf583a2297253c664d9a7d814ac0/raw/05c22fa4ce26c55e2445eac9342ac9c0dbd6c90d/privacy_policy.md` | Set (task checked) |
| Trader status | previously completed | Checked |
| Icon | `icon_512.png` already present | Present |
| Feature graphic | `feature_graphic_1024x500.png` already present | Present |
| Phone screenshots | **none** | **Blocking the store listing task** |
| Sign in details | answered Yes, reviewer note drafted, **Save never enabled** | **Incomplete — do manually** |
| Ads declaration | not filled | Open |
| Content rating (IARC) | not filled | Open |
| Target audience | not filled | Open |
| Data safety | not filled | Open |
| Government apps | not filled | Open |
| Financial features | not filled | Open |
| Health | not filled | Open |

Console progress: **3 of 12** tasks complete at the time of this record. The
listing itself remains a **Draft** and is not submitted for review.

### Sign in details note (paste this into Console)

> No account is required. All content, including AnimAi+ premium features, is
> open during the 21-day free trial from first launch; reviewers do not need to
> purchase or enter a code. The optional kids-mode PIN is only set by a parent
> after installation and is not needed for review. QR codes only share a friend
> card, not app access.

### Why the remaining declarations are not auto-filled

The Play Console declarations are legal answers about a shipped artifact. They
must be answered against the exact bundle that will be reviewed, and several
(IARC content rating, data safety) are auditable statements with penalty
exposure if wrong. They were left for a deliberate pass with the signed bundle
in hand rather than guessed from code.

### Second Console pass (2026-11-30, later)

Dashboard went from **3 of 12** to **8 of 12** complete. Confirmed saved:

| Task | Answer saved |
|---|---|
| Sign in details | Yes — name `No account required`, note: no login, 21-day trial opens everything, PIN is parent-only after install, QR shares a friend card only. Checkbox "sign in details provide full access" was required to clear a save error. |
| Ads | Yes — app contains ads (rewarded, user-initiated) |
| Government apps | No |
| Financial features | "My app doesn't provide any financial features" |
| Content rating (IARC) | Category All Other App Types. Downloaded App No; User Content Sharing No; Online Content Yes (downloadable models / generated text); Violence No; Sexuality No; Language No; Controlled substances No; age-restricted promotions No; precise location No; digital goods Yes; random items No; cash rewards No; browser No; news/education No. Result: ESRB Everyone, PEGI 3, USK All ages, IARC 3+. |
| Target audience | Ages 6-8, 9-12, 13-15 selected and Families certification checkbox ticked, **but the wizard did not advance past App details; not saved**. |
| Data safety | Yes, collects/shares; encrypted in transit; no account creation; no outside login; deletion URL = privacy gist. Data types: purchase history and device IDs, both with collected+shared purposes answered. Draft saved; **final submission blocked until target audience is saved**. |

Not saved yet: Target audience, Data safety final, Health (requires a detailed ACTIVITY_RECOGNITION declaration because walks use that permission), store listing screenshots/review.

The "Health" form was opened and inspected: it requires a per-permission use-case declaration for `ACTIVITY_RECOGNITION`. It was deliberately left unanswered rather than guessed; the evidence for the permission is `docs/PLAY_COMPLIANCE.md`.

### Third Console pass (2026-11-30)

- Health declaration **saved**: Activity and fitness + Stress management; the ACTIVITY_RECOGNITION description says steps come from the on-device sensor, stay on device, are used only to turn real walks into pet walks, are optional, and are not used for health diagnosis or ads. Dashboard went **8/12 → 9/12**.
- Monetize with Play refuses to open product/subscription pages until the dashboard setup is complete. Both product IDs are passed as GitHub secrets `RAFIQ_PREMIUM_PRODUCT_ID` / `RAFIQ_MONTHLY_PRODUCT_ID`, and `gh secret list` shows **neither secret is set**. The shipped APK therefore has empty product IDs; in-app purchase creation is blocked on finishing setup and on supplying these secrets.
- Target audience wizard still cannot advance from "App details" after the Families confirmation and compliance checkbox; no browser event (Playwright click, trusted CDP click, keyboard Space/Enter, Angular fill) advances it. Not saved.
- Data safety remains a saved draft; final submission is blocked on Target audience.
- Store screenshots still missing.

### On-device pass (latest installed APK, `abc95a6`)

Captured logcat-free UI evidence with `uiautomator dump` and screenshots on Realme RMX3910 / Android 16:

- Home tab reachable; pet `gatto`, Baby stage, 190/400 XP, six vitals, six care buttons, five-tab bar.
- More tab reachable: Settings, Pet brain (on-device model), wardrobe, AnimAi+, Memory pairs, Show and tell, Letters.
- Settings reachable: store link card with "Copy link" and "Open store page", kids mode, sensory settings, voice settings, Pet brain, privacy policy.
- **Defect found and fixed in source**: a row written before `zTouchDelayMs` existed reads back as Isar's minimum int, so Settings showed `Tap response delay … -9223372036854776.0s`. `settings_screen.dart` now clamps it to 0…2000 ms.
- Additional hardening: kids mode now actively suppresses ads (`AdService.setKidsMode`), matching the privacy policy and store claims, with `test/ad_kids_gate_test.dart` (2 tests).

Inspection was cut short because another inspector took the shared device (Facebook login became foreground). My app was closed; no foreign process was touched.
