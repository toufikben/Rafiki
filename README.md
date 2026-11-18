# AnimAi — Rafiq / رفيق

رفيق تطبيق حيوان أليف افتراضي لأندرويد مبني بـ Flutter: كلب كرتوني لطيف يعيش في هاتفك، يجوع ويتعب وينام ويفرح، يتذكرك ويتحدث معك بالصوت بالعربية والإنجليزية، كل ذلك على جهازك دون خوادم.

AnimAi (Rafiq) is an Android virtual pet built with Flutter: a cute cartoon puppy that lives on your phone, gets hungry, tired, sleepy and happy, remembers you, and talks with you by voice in Arabic and English — entirely on-device.

## ما الجديد في الإصدار 2 / What's in v2

| المجال | الوصف |
|---|---|
| المحاكاة | احتياجات تتغير بالزمن الحقيقي، دورة نوم تعيد الطاقة وتتبع الليل، تعويض الغياب حتى 48 ساعة، رفض منطقي (شبعان، متعب)، خبرة متناقصة عند التكرار |
| الكلب | هيكل إجرائي بأرجل مفصلية (IK) وأقدام ثابتة على الأرض، مشي وهرولة وعدو، جلوس واستلقاء ونوم ملتف وانحناءة لعب وتوسل، عادات تلقائية، أكل وشرب من وعاء، لعبة جلب الكرة |
| اللمس | نقر، مداعبة (عيون ^ ^)، نقر مزدوج لحركة، ضغط مطوّل لحمله وإسقاطه |
| الأصوات | نباح وعواء ولهاث حقيقي (CC0) مع أصوات مركّبة للخطوات والأكل والشرب والشخير، متزامنة مع المشي ومتموضعة صوتياً |
| الذكاء | دردشة متدفقة بذاكرة طويلة المدى، إدخال صوتي وردود منطوقة، نكات يؤلفها النموذج، نماذج محلية موقّعة ببصمة SHA-256 |
| العافية | الماء مع الرفيق، المزاج اليومي، جلسات التركيز، وقت النوم، نزهات من خطواتك الحقيقية، وضع رمضان (بالعربية فقط) |
| خارج التطبيق | رفيق عائم يمشي على الشاشة ويختبئ عند الحواف، ودجت للشاشة الرئيسية، تذكيرات رعاية ذكية لا تزعج ليلاً |
| الإصدار 3 / v3 | كلب فريد لكل هاتف وخزانة ملابس، يحس بالهاتف (هز، إمالة، ظلام، شحن، موسيقى)، حركات بالصوت، يوميات قابلة للمشاركة، منبه وقصص نوم، رفيق وقت الشاشة، مواعيد لعب عبر QR، تعلم الكلمات، وضع الأطفال |
| الربح | AnimAi+ مع استعادة المشتريات، موافقة الخصوصية (UMP)، إعلانات مكافأة اختيارية فقط |

## Architecture

- `lib/engine/` — needs simulation (`NeedsSystem`), behaviour selection (`BehaviorEngine`), evolution.
- `lib/render/dog/` — the procedural dog: `DogBrain` (postures, gaits, habits, touch), `DogSkeleton` + two-bone IK (`dog_rig.dart`), `DogPainter`, `DogStage` (frame-clock ticker, gestures, sound cues).
- `lib/ai/` — `LocalChatService` (streaming LiteRT-LM chat), `ChatMemory`, `ReplyGuard`, model catalog and manager.
- `lib/wellbeing/` — habits store (water, mood, focus, bedtime, steps).
- `lib/features/` — screens: home, chat, pet brain, my day, focus, premium, settings, onboarding.
- `android/` — model vault (MediaStore, background thread), home-screen widget, permissions.

## Building

Builds and tests run on GitHub Actions (`.github/workflows/flutter-build.yml`):

1. `flutter gen-l10n` and `dart run build_runner build` (Isar schemas).
2. `flutter analyze` and `flutter test --exclude-tags preview`.
3. Dog preview renders → release `ci-dog-preview`.
4. Debug APK (arm64) → release `ci-debug-latest`.

Release signing: put `storeFile`, `storePassword`, `keyAlias`, `keyPassword` in `android/key.properties` (never committed) or the `RAFIQ_KEYSTORE_*` environment variables. Production ad and product ids come from `--dart-define` and `RAFIQ_ADMOB_APP_ID`; see `docs/RELEASE_BUILD.md`.

## Assets and licenses

- Dog recordings: CC0 (BigSoundBank, Joseph Sardin); synthesized foley from `tool/gen_sounds.js`. See `assets/sounds/DOG_SOUNDS.md` and `assets/sounds/SOURCES.md`.
- Local models are downloaded only on request; each shows its license before download.

See [CHANGELOG.md](CHANGELOG.md), [docs/ROADMAP.md](docs/ROADMAP.md) and [docs/STATUS.md](docs/STATUS.md).
