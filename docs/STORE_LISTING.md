# Store listing — submission copy for AnimAi

Every claim below was checked against code at `main` @ `e22f971`. Anything that
needs a device capture, a Console save, or a live store URL is marked
**not yet verified**. Store page is still a **Draft**, not submitted.

Brand in the listing is **AnimAi** (manifest `android:label="AnimAi"`), package
`com.animai.rafiq`, version `3.1.2+8` (bumped from `3.0.0+4` on 2026-12-10:
the Internal testing track already carries versionCode 7 / 3.1.2 from
2026-10-14, and Play rejects any lower versionCode on that track).

---

## 1. Title — 30 character limit

| Locale | Title | Chars |
|---|---|---|
| en-US (default) | `AnimAi: Smart Virtual Pet` | 25 |
| ar | `AnimAi: حيوانك الأليف الذكي` | 27 |

Both keep `AnimAi` first, so the icon label and the store name match. The
descriptive half differs per language because "Smart Virtual Pet" translates to
something Arabic users actually type into search, not a transliteration.

## 2. Short description — 80 character limit

**en-US**

```
A pet that remembers your day, talks in Arabic, and grows with you. No sign-up.
```

**ar**

```
حيوان أليف يتذكّر يومك، يتحدّث بالعربية، وينمو معك. بلا حساب ولا تسجيل.
```

Neither claims "works with no internet": the app does work offline for the pet,
chat fallback, calm tools and diary, but model downloads, ads and the store
itself need `INTERNET`. The permission is declared; promising otherwise would be
a rejection risk.

## 3. Full description

Play allows 4000 characters. Both versions below are under 2,000, because the
first two lines decide whether anyone reads the rest.

### en-US

```
AnimAi is a virtual pet that lives on your phone. It hears you, remembers what
you tell it, and grows over real months — without an account, and without your
conversations leaving the device.

TALK TO IT
Speak or type. The pet answers in a natural voice that covers 31 languages, and
it knows when you have finished a sentence instead of cutting you off on a
fixed timer. It reads how you sound from loudness alone — never from a stored
transcript — so a tired voice gets a quieter answer.

IT REMEMBERS YOUR DAY
It asks at the right moment, writes a diary with you, and keeps letters sealed
for 30 days that you open later. Ask how much water you drank, how many steps
you walked, or what the next reminder is: the answer comes from data on your
phone, not from a server.

PLAY AND GROW
Small games with no timer, no score and no losing state. Memory pairs. Photos
you take for Show and Tell stay on your phone. A friend card you can share as a
QR code, with no account. Your pet has five stages over six months; the last one
arrives after 180 days together.

CALM WHEN THE DAY IS TOO MUCH
One place for the tools, in an order that never changes: breathing, grounding, a
waiting timer, a support card, picture talk, naming a feeling, a daily routine,
and social stories for what comes next. Nothing animates on its own, and no tool
is hidden behind an unlabelled icon.

KIDS MODE, PARENT-GATED
A PIN-gated kids mode a parent switches on: no ads, and conversation there
never reaches the language model. All chat, memories, photos and letters stay
on the device.

TOOLS FOR EVERYDAY LIFE
Translate text between 15 languages on the phone. Import a PDF or a text file
and ask what it says. Photograph or scan a page and the app reads it with OCR
— Arabic, Persian, Urdu, English, French, German, Spanish or Turkish, all on the
device, all marked as a guess rather than a quote. Photograph a receipt and
check its arithmetic: every number is confirmed by you before it is used, and
the app only adds what you confirmed. Keep medicine reminders, with the reminder
text saying plainly that this is not a medical device.

PRIVACY, PLAINLY
No account, no login, no chat server. The on-device model is an optional
download. Ads are rewarded and only ever shown when you choose to watch one, and
kids mode turns them off entirely.

FREE AND ANIMAI+
Everything above is free. A 21-day trial from first launch opens the whole app.
After it, AnimAi+ adds three things and nothing else: the downloadable brain,
7 more wardrobe items on top of the 21 free ones, and no ads. Nothing that was
free becomes locked. Letters, the diary, the chat, memory, the natural voice,
kids mode, calm, and every reminder are never behind it.
```

### ar

```
AnimAi حيوان أليف يعيش على هاتفك. يسمعك، ويتذكّر ما تقوله له، ويكبر معك على مدى
شهور حقيقية — بلا حساب، وبلا أن تخرج محادثاتك من الجهاز.

تحدّث معه
تكلّم أو اكتب. يجيبك بصوت طبيعي يغطي ٣١ لغة، ويعرف أنك أنهيت كلامك بدل أن يقطعك
بمؤقّت ثابت. يقرأ نبرتك من علوّ الصوت وحده — لا من نصّ محفوظ — فيجيء ردّه أهدأ
حين يكون صوتك متعباً.

يتذكّر يومك
يسألك في الوقت المناسب، ويكتب معك مفكرة، ويحفظ رسائل مغلقة تفتحها بعد ٣٠ يوماً.
اسأله كم شربت من ماء، أو كم خطوة مشيت، أو ما التذكير القادم: الجواب من بيانات
هاتفك، لا من خادم.

يلعب ويكبر
ألعاب صغيرة بلا مؤقّت ولا نقاط ولا خسارة. أزواج الذاكرة. الصور التي تلتقطها
للعب "أرِني" تبقى على هاتفك. بطاقة صديق تشاركها برمز QR بلا حساب. لحيوانك خمس
مراحل على مدى ستة أشهر، وآخرها بعد ١٨٠ يوماً معاً.

هدوء حين يثقل اليوم
مكان واحد للأدوات، بترتيب لا يتغيّر: تنفّس، وتثبيت الحواس، ومؤقّت انتظار،
وبطاقة دعم، وكلام بالصور، وتسمية الشعور، وروتين يومي، وقصص اجتماعية لما سيأتي.
لا شيء يتحرّك من تلقاء نفسه، ولا أداة مخفيّة خلف أيقونة بلا اسم.

وضع الأطفال (بإشراف الأهل)
وضع أطفال بمفتاح PIN يفعّله ولي الأمر: بلا إعلانات، ولا يصل فيه الحوار إلى
نموذج اللغة. كل المحادثات والذكريات والصور والرسائل تبقى على الجهاز.

أدوات للحياة اليومية
ترجمة نص بين ١٥ لغة على الهاتف. استورد ملف PDF أو نصاً واسأل عمّا يقوله. صوّر
صفحة أو امسحها ضوئياً فيقرأها التطبيق بتقنية OCR — العربية والفارسية والأردية
والإنجليزية والفرنسية والألمانية والإسبانية والتركية، كلها على الجهاز، ومعلَّمة
كتخمين لا كنقل حرفي. صوّر إيصالاً وتحقّق من حسابه — كل رقم تؤكّده أنت قبل
استخدامه، والتطبيق لا يجمع إلا ما أكّدته. تذكيرات دواء، ونصّ التذكير يقول
صراحةً إن هذا ليس جهازاً طبياً.

الخصوصية بصراحة
لا حساب، ولا تسجيل دخول، ولا خادم محادثة. النموذج على الجهاز تنزيل اختياري.
الإعلانات مكافأة تُعرض فقط حين تختار مشاهدتها، ووضع الأطفال يوقفها تماماً.

مجاناً وAnimAi+
كل ما سبق مجاني. تجربة ٢١ يوماً من أول تشغيل تفتح التطبيق كله. بعدها يضيف
AnimAi+ ثلاثة أشياء ولا شيء غيرها: الدماغ القابل للتنزيل، و٧ قطع إضافية في
الخزانة فوق ٢١ مجانية، وبلا إعلانات. ولا يُقفل شيء كان مجانياً. الرسائل
والمفكرة والمحادثة والذاكرة والصوت الطبيعي ووضع الأطفال والهدوء وكل تذكير
لا يقف خلفه أبداً.
```

### Claims and where each one lives

| Claim | Code |
|---|---|
Every row below was re-read from the tree on 2026-12-05, not copied from the
previous version of this table. The count in the right-hand column is the
number the code actually produces.

| Claim | Code | Measured |
|---|---|---|
| 31 voice languages | `lib/ai/voice_language.dart:39` `naturalVoiceLanguages` | 31 codes: ar bg cs da de el en es et fi fr hi hr hu id it ja ko lt lv nl pl pt ro ru sk sl sv tr uk vi |
| 15 translate languages | `kTranslationLanguages`, `lib/core/services/offline_translator.dart` | 15: ar en fr es de tr ur fa hi ru it pt zh ja ko |
| Letters sealed 30 days | `lib/ai/letter_writer.dart:21` `sealFor` | `Duration(days: 30)` |
| Five stages / 180 days | `lib/engine/evolution_system.dart:27,67` | 5 stages, last `minAgeDays: 180` |
| 21 free + 7 paid wardrobe | `lib/services/premium_limits.dart` `freeWardrobeItems`/`premiumWardrobeItems` | hats 5 (incl. earned `beanie`) + neckwear 4 + glasses 2 + beds 5 + collars 5 = 21; paid `1+1+4+1 = 7` |
| 21-day trial | `lib/services/trial_store.dart` | `days = 21` |
| Receipt numbers confirmed by you | `lib/features/documents/invoice_confirm_screen.dart` | present |
| OCR, 8 languages, on device | `assets/tessdata/*.traineddata` | 8 packs: ara deu eng fas fra spa tur urd |
| Not a medical device | `medicine_screen.dart` copy, both locales | present |
| Kids mode stops ads | `AdService.setKidsMode`, `test/ad_kids_gate_test.dart` | present |
| 21-day trial has no ads | `AdService` takes `PurchaseService.hasAccess` at every call site; `_applyEntitlement` passes `premium \|\| hasAccess` | fixed 2026-12-05; regression tests in `test/ad_kids_gate_test.dart` |
| Kids mode never reaches the model | `LocalChatService._run` (chat) and `_throwaway` (documents, story, diary, joke) | fixed in `74ec2a5`; see `docs/BRAIN_WIRING.md` |
| No chat server | all chat paths local; only model download and ads use `INTERNET` | one `ChatEngine`, two entry points |

**Not verified on a device in this pass:** voice audio quality, the purchase
flow end to end (product IDs still empty in the shipped APK — see §7), and the
full description as rendered on the store page.

**Not verified at all, and this is the one that matters:** no model reply was
ever observed on a device. The 230M brain's install and activation were seen
("Current brain: LFM2.5 230M"), and the chat wiring was read in the code, but
the middle of that path — a question going in and a generated answer coming
back — has never been seen working. Until it is, "conversation with an on-phone
model" is a claim supported by code review, not by evidence.

## 4. ASO — what to put where

Play indexes title, short description and full description. Repetition beyond
that reads as stuffing and gains nothing.

**ar primary keywords, each used once or twice at most:**
`حيوان أليف` · `حيوان افتراضي` · `رفيق رقمي` · `مفكرة` ·
`تهدئة` · `ترجمة` · `تذكير دواء`

`تطبيق أطفال` is deliberately absent: the target audience declared to Play is
13 and over, and a "kids app" keyword would contradict that declaration.

**en secondary:**
`virtual pet` · `AI pet` · `Arabic chat` · `diary` · `calm` ·
`translate` · `medicine reminder`

**Category:** Entertainment. **Tags:** Virtual pets, Communication,
Personal assistant. Not Kids (the declared audience is 13 and over, and a Kids
tag routes the listing into the Families rules), not Education (no curriculum)
and not Parenting as primary (the app is used by the person, not managed by a
parent).

**Words that must never appear in metadata:** `ChatGPT`, `therapy`,
`therapist`, `autism treatment`, `medical`, `diagnosis`, `doctor`.
The app has a crisis guard and autism-informed design rules; it is not a
clinical product and claiming so is both a Play risk and a lie.

**`OCR` is allowed and belongs in the listing.** It was wrongly on the
forbidden list in an earlier draft. The app ships Tesseract models for Arabic,
Persian, Urdu, French, English, Turkish, Spanish and German inside the APK
(`lib/core/services/optical_reader.dart`, ~59 MB of `traineddata`), reads
photographed pages entirely on the device, and labels the result as a guess with
confidence capped below 1.0. Use the words `OCR` and `Arabic OCR` plainly — they
are searched for and they are true.

## 5. Screenshots — 720 × 1600 phone, real captures only

Six shots, in this order. Each must be a live capture from the signed build; a
screenshot of a spinner or a broken state is worse than none.

1. **Home** — pet on the floor, five labelled tabs visible, one vital row.
2. **Talk** — a real Arabic exchange, mic ring visible.
3. **Calm** — the tool list top-to-bottom, nothing truncated.
4. **My day** — diary card or the weekly report numbers.
5. **Translate or receipt** — translate screen with the permanent on-device
   disclosure visible, or the invoice confirm screen with editable numbers.
6. **More → AnimAi+** — the paywall showing the three lines and the
   "never behind this" reassurance card.

No caption overlays are shipped. The earlier plan composited Arabic headlines
onto each shot, but Arabic text composited by a PowerShell script is a rendering
risk (shape and direction depend on the shaper), and a clean capture of the real
screen is honest on its own. Play allows caption-free screenshots.

Capture rules: never below y≈1500 (gesture bar), never with a notification
shade, never while a `CircularProgressIndicator` is on screen. Verify each on
the device before upload.

**Feature graphic** 1024×500: `docs/store_assets/feature_graphic_1024x500.png`,
generated from the app's own painter by
`test/store_asset_render_test.dart` + `tool/make_store_assets.ps1`. Pet on the
left, `AnimAi` wordmark right, one line of Arabic. No price, no "download now",
no device mockup. **Icon:** `docs/store_assets/icon_512.png`, same pipeline.
**Promo video:** none; do not ship a placeholder.

## 6. Console fields — state as of this pass

| Field | Value | State |
|---|---|---|
| Default app name | `AnimAi: Smart Virtual Pet` | Draft saved |
| Arabic app name | `AnimAi: حيوانك الأليف الذكي` | Draft saved |
| Short + full descriptions | §2, §3 above | **Saved 2026-12-10** (en-US + ar; wardrobe count corrected to 21 free) |
| Category | Entertainment | Saved |
| Tags | Communication, Personal assistant | **Saved 2026-12-10** — `Early childhood education`, `Entertainment` and `Humor` removed to match the 13+ audience; `Virtual pets` no longer exists in the current tag taxonomy |
| Privacy policy URL | `https://toufikben.github.io/privacy-policies/rafiq/` | Live page rewritten 2026-12-04 (see below) |
| Trader status | completed | Saved |
| Sign in details | "No account required" + reviewer note | Saved |
| Ads | Yes — rewarded, user-initiated | Saved |
| Government apps | No | Saved |
| Financial features | none | Saved |
| Content rating | IARC — ESRB Everyone / PEGI 3 / IARC 3+ | Saved |
| Health | Activity and fitness + Stress management, `ACTIVITY_RECOGNITION` explained | Saved |
| Data safety | Device or other IDs only (collected and shared, purpose Advertising, optional) | Saved |
| Target audience | Ages 13-15, 16-17 and 18 and over only | Saved (change saved) |
| Store screenshots | 5 phone shots, 1080x1920 | **Uploaded 2026-12-10** from the signed build on the emulator (home, talk, day, calm, more — Console upload order swapped 03/04); translate + paywall captures still pending |
| In-app products | `rafiq_premium_lifetime`, `rafiq_monthly` | **Not created — dashboard gate + no GitHub secrets** |

Dashboard: **11 of 12** tasks complete. The only remaining task is the store
listing itself (screenshots and the refreshed description).

### Reviewer note (paste as-is)

> No account is required. Every feature, including AnimAi+, is open during the
> 21-day trial from first launch; reviewers do not need to buy anything or enter
> a code. The kids-mode PIN is set by a parent after installation and is not
> needed for review. The optional on-device model download is not required to
> use the app. QR codes share a friend card only, not app access. The receipt
> checker performs arithmetic on numbers the user confirms; it does not read
> totals on its own.

## 7. What still blocks submission

1. **Screenshots** — partly cleared 2026-12-10: five real captures uploaded
   (home, talk, day, calm, more). Still to capture: translate/receipt (§5.5)
   and the AnimAi+ paywall (§5.6).
2. **Data safety final save** — cleared: the dashboard checklist shows Data
   safety complete (verified in Console 2026-12-10).
3. **In-app products** — not created. Until they exist, `premiumProductId` is
   empty in the release build and the paywall has no purchasable item. The
   listing can be reviewed without this, but the trial-to-paid path cannot.
4. **Description refresh** — cleared 2026-12-10: en-US and ar short+full
   descriptions saved from §2/§3 above (wardrobe corrected to 21 free + 7 paid).
   (History: the previously saved Console drafts did not mention translate,
   receipt checking, medicine reminders, or the free/paid split. Copy the §3
   text below as-is: it was re-worded on 2026-12-05 so the kids-mode section no
   longer reads as child-directed (`FOR CHILDREN` / `للأطفال`), matching the
   declared 13+ audience and the parent-gated framing. The Console draft must
   be replaced with the same wording, or the declared audience and the
   description will contradict each other.
5. **Tags** — cleared 2026-12-10: saved tags are `Communication`,
   `Personal assistant` (no Kids/Early-childhood tag).

Do not submit before 1–4 are cleared. A listing that promises a purchase the
build cannot complete is the fastest route to a rejection.

### Privacy policy: the Console URL is right, the page behind it was stale

Console points at `https://toufikben.github.io/privacy-policies/rafiq/`. That
page still served the 2026-10-14 text, which said nothing about ML Kit
translation packs, OCR, receipt photos, imported documents or medicine
reminders, and which opened by calling the app "a virtual pet app for children
and families" while Play's target audience is now 13 and over.

The page was rewritten and pushed on 2026-12-04 (bilingual, dated 2026-12-04,
general audience with a parent-set kids mode). The URL in Console does not need
to change; the content behind it was fixed. `docs/PRIVACY_POLICY.md` carries the
same rewritten text.

---

## 8. Earlier Console passes (kept for the record)

The sections that follow record what was entered on 2026-11-30 and are retained
because they document how the current state was reached. Superseded by §6.

### First pass — 3 of 12

App `AnimAi` / `com.animai.rafiq`, app id `4972590184395313221`. Entered:
en-US name/short/full description, category Entertainment, tags, contact
website (privacy gist), privacy policy, trader status, icon, feature graphic.
Missing at that point: screenshots, sign-in details, ads, content rating,
target audience, data safety, government apps, financial features, health.

Why the declarations were not guessed: IARC and data safety are auditable
statements about a shipped artifact with penalty exposure. They were answered
against the bundle, not inferred from source.

### Second pass — 8 of 12

Saved: sign-in details (Yes, with the reviewer note), ads (Yes — rewarded),
government apps (No), financial features (none), content rating (IARC, All
Other App Types; online content Yes because models download and text is
generated; everything else No → ESRB Everyone, PEGI 3, IARC 3+). Target audience
selections were made but the wizard did not advance; data safety saved as draft.

### Third pass — 9 of 12

Health declaration saved: Activity and fitness + Stress management, with
`ACTIVITY_RECOGNITION` described as on-device steps used only to turn real walks
into pet walks, optional, never for diagnosis or ads.

Monetize with Play refused to open product pages until dashboard setup
completes. `gh secret list` shows neither `RAFIQ_PREMIUM_PRODUCT_ID` nor
`RAFIQ_MONTHLY_PRODUCT_ID` set, so the shipped APK has empty product IDs.

### On-device pass

Realme RMX3910 / Android 16, `uiautomator dump` + screenshots:
Home reachable (pet `gatto`, Baby stage, six vitals, five tabs); More lists
Settings, Pet brain, wardrobe, AnimAi+, Memory pairs, Show and tell, Letters;
Settings has the store link card with Copy and Open, kids mode, sensory, voice,
privacy policy.

Defect found and fixed: a settings row written before `zTouchDelayMs` existed
read back as Isar's minimum int, showing `-9223372036854776.0s`; now clamped to
0…2000 ms. Also hardened: kids mode actively suppresses ads
(`AdService.setKidsMode`), matching the privacy policy, with
`test/ad_kids_gate_test.dart`.

---

## 9. Latest device pass — 2026-12-04

Installed APK from GitHub Actions run 47277156357 (`d090e7a`, 285,692,327 bytes,
SHA-256 `5342DE31…`), `versionName=3.0.0`, `versionCode=4`, without launching it
first.

Verified on screen:

- Home loads; pet `gatto`; five tabs `Home / Talk / Calm / My day / More`; no
  activation crash.
- More → **Translate text — "Between 15 languages, on the phone, with no text
  leaving it."**
- Translate screen opens with the permanent on-device disclosure.
- Translating with the pack absent shows *"Translating English to Arabic needs
  Google's on-device pack… Your text is not sent."*; Cancel gives *"No
  translation yet: a language pack still has to be downloaded."*
- Medicines screen works and carries *"This is a reminder, not a medical
  device."*

Defect found and fixed on the device (`2799360`): with wifi off, Download left a
spinner turning forever with no text. Two causes — `translatePackWait` existed
in both locales but was used by nothing, and `downloadModel` had no timeout. Now
a 2-minute timeout returns `packDownloadFailed`, and the wait text shows under
the spinner.

That was the last device pass; the device then dropped off adb and returned
later with another inspector's app in the foreground, so no further screens were
captured in this pass.
