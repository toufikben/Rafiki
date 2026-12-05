# Play compliance pack — declarations grounded in the shipped code

This is not a claim that a store submission was reviewed. It is the evidence
pack for the declarations in Play Console, read from the manifest and the
call sites in this repository. Anything not verified on a device is marked.

## Permissions and where each one is earned

| Permission | Why it is declared | Requested when | Call site |
|---|---|---|---|
| `SYSTEM_ALERT_WINDOW` | The small pet window shown over other apps | Only after the person turns on the floating-pet setting | `lib/services/floating_service.dart` (`isPermissionGranted`, `requestPermission`) |
| `POST_NOTIFICATIONS` | Care reminders, the wake-up alarm | On the reminder/alarm screen, not at first launch | `lib/services/notification_service.dart` |
| `RECORD_AUDIO` | Voice chat and the spoken "Rafiq, jump" command | On the mic button tap | `lib/services/voice_service.dart:listen`, `lib/core/sensing/call_sense.dart` |
| `ACTIVITY_RECOGNITION` | Walks shared with the pet | On the Walk screen | `lib/wellbeing/steps_service.dart` |
| `CAMERA` | "Show and tell" photo | On the camera button tap | `lib/features/play/show_tell_screen.dart` |
| `PACKAGE_USAGE_STATS` | Optional today's screen-time card | Only if the person grants it in Settings; the app works without it | `lib/services/system_service.dart` |
| `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_SPECIAL_USE` | The pet's persistent presence window | With the floating-pet setting | `lib/services/floating_service.dart` |
| `RECEIVE_BOOT_COMPLETED`, `SCHEDULE_EXACT_ALARM`, `USE_FULL_SCREEN_INTENT` | Care reminders and wake-up alarm survive reboot and ring on time | With reminders/alarms | `lib/services/notification_service.dart` |
| `INTERNET` | Model downloads and ads | Not used to send chat, photos, letters or diary text | `lib/ai/local_model_manager.dart`, ad service |
| `com.android.vending.BILLING` | Premium purchase | Settings / Premium screen | `lib/services/purchase_service.dart` |
| `VIBRATE` | Haptics, behind the sensory setting | On care taps | `lib/services/haptics.dart` |

No permission is requested at first launch. The first-run cards are deliberately
not a permission wall.

## Data safety — what the app actually stores

All of the following are **device-local files or Isar rows**. There is no
account, no server and no chat transcript leaving the phone in this code.

- Chat messages and remembered facts: `ChatMemory`, a JSON file under the app
  documents directory (`lib/ai/chat_memory.dart`).
- Letters: `LetterStore`, a separate JSON file (`lib/ai/letter_store.dart`).
- Photos from Show and Tell: only the local file path is stored
  (`lib/features/play/show_tell_store.dart`); the image itself stays where the
  camera put it.
- Diary, habits, friends, wardrobe, settings: Isar, declared in
  `lib/data/database.dart`.
- `PetSnapshot` for the floating window: a local snapshot file.
- `EntitlementStore`: a local copy of the purchase answer.

"Delete all data" in `lib/features/settings/settings_screen.dart` wipes every
one of these, including letters and Show and Tell. That path has a test; the
wipe itself was not exercised on a device in this session.

## Third-party SDKs with data collection

- Google Mobile Ads (`google_mobile_ads` 5.1.0) — ad targeting identifiers.
- In-app purchases / Play Billing (`in_app_purchase` 3.3.0) — purchase token.
- Firebase is **not** in `pubspec.yaml`; there is no crash-report SDK in this
  tree despite the roadmap's crash-reporting item.
## Network: what is downloaded, and what never leaves

The `INTERNET` permission is used for three things and nothing else:

1. **Model files** — downloaded over HTTPS with a SHA-256 preflight
   (`lib/ai/model_install_preflight.dart`).
2. **Ad delivery** — Google Mobile Ads.
3. **Language packs** — `google_mlkit_translation`, about 30 MB per language,
   for the Translate screen (`lib/core/services/offline_translator.dart`).

For (3) the distinction that matters: the *text* is translated by a model on the
phone and is never uploaded, but the *model* is fetched from Google. The app does
not download a pack until the person presses the download button in a dialog that
names the languages and the size (`OfflineTranslator.translate` refuses with
`TranslationStatus.packMissing` when `allowDownload` is false, so the automatic
download inside Google's `translateText` is never the first thing that happens).
If that is unacceptable to a person, the screen is simply not used; no other
feature depends on it.

The Play Data Safety form should therefore say: **no user text is transmitted.**
The language pack is app content, not user data.

## Restricted-permission declaration forms

The app uses three permissions Google treats as restricted or sensitive:

1. ** SMS / call log:** none. `CallSense` listens to telephony *state* to pause
   the pet during a call; it does not read call logs or messages.
2. ** Accessibility service:** none. The floating pet uses the overlay
   permission, not an accessibility service.
3. ** Device admin / notification access:** none.
4. `PACKAGE_USAGE_STATS` requires the "Usage access" declaration form when the
   app asks for it. The declaration must say the data is used only for the
   on-device screen-time card, not shared, not sold, and not used for ads.

## Children and families

The app is not directed at children under 13 and has no account system. The
Play Data Safety form must still declare that user content (chat text, photos)
is collected **on the device only** — "collected" in Play's wording includes
on-device storage. No child's words are sent to a server, and no model API is
called: chat runs against local model files.

### Where the kids-mode promise is actually enforced

The listing says a PIN-gated kids mode exists "where conversation never reaches
the language model". That is a claim a reviewer can check, so here is the code
that makes it true:

- `LocalChatService._throwaway` returns `null` when `useModel` is false, and it
  is the single point every one-shot generation passes through. That covers
  document ask/summarise/translate, the bedtime story, the diary page and the
  prepared joke.
- `LocalChatService._run` short-circuits to `ChatFallbackPolicy.respond` for
  chat, which is the path `chat_screen.dart` drives.
- `app.dart` mirrors `kidsModeProvider.enabled` into
  `LocalChatService.useModel` from the same listener that calls
  `AdService.setKidsMode`, so the two gates cannot drift.

Before 2026-12-05 only the chat path was gated: the four side features reached
the model with kids mode on. That is recorded in the commit that fixed it rather
than quietly dropped, because the listing made the promise anyway.

## Not verified in this session

- No Play Console form was submitted or reviewed. Store work is blocked by
  store work; this document is the input for that step, not evidence of it.
- Ad SDK behaviour at runtime was not observed on a device.
- `SYSTEM_ALERT_WINDOW` grant and foreground-service notification were not
  exercised in this session.
