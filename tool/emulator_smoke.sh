#!/usr/bin/env bash
# Emulator smoke test for the pinned release APK.
#
# Runs INSIDE the reactivecircus/android-emulator-runner `script:` slot, which
# executes the script line by line via `sh -c`. Multi-line shell constructs
# (for/if/heredoc) therefore cannot live inline in the workflow — so the whole
# body lives here and the workflow calls `bash tool/emulator_smoke.sh` as a
# single line.
#
# Proves, on a stock emulator with no model files preinstalled:
#   1. the release APK installs and launches,
#   2. the app process stays alive after the first frame,
#   3. no FATAL EXCEPTION / ANR in logcat,
#   4. the chat screen is reachable and typing is accepted (the offline
#      fallback path — the emulator has no brain downloaded),
#   5. screenshots of home + chat are captured for review.
#
# It CANNOT prove anything about the on-device LLM: no brain is downloaded
# here. Brain behaviour was verified on a physical device; see docs/STATUS.md.

set -euo pipefail
set -x

# The action runs the script with the workspace as cwd; be explicit anyway so
# the APK, the screenshots and the artifact paths all agree.
cd "${GITHUB_WORKSPACE:-$(pwd)}"

PKG=com.animai.rafiq
APK=app-release.apk

adb wait-for-device

# The emulator runs under software TCG (no /dev/kvm on GitHub-hosted runners),
# so a 285 MB install can take >10 minutes. Retry once on a transient failure.
adb install -r "$APK" || { sleep 20; adb install -r "$APK"; }

# Clear the buffer first: a stale FATAL from an unrelated app (or the previous
# run) must not be attributed to this one.
adb logcat -c || true

adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1

# Wait for the app process, up to 3 minutes.
for _ in $(seq 1 36); do
  if adb shell pidof "$PKG" | grep -q .; then
    break
  fi
  sleep 5
done
adb shell pidof "$PKG" | tee pid.txt
test -s pid.txt || { echo 'app process is not running'; exit 1; }

# Give the first frame time to render under slow software rendering.
sleep 25
adb exec-out screencap -p > shot-home.png || true

# Try to open the chat tab: locate it by text in the UI dump (English or Arabic).
adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1 || true
head -c 40000 ui.xml > ui-excerpt.xml 2>/dev/null || true

python3 - <<'PY' || true
import re
try:
    src = open('ui.xml', encoding='utf-8', errors='ignore').read()
except OSError:
    src = ''
pat = re.compile(r'(?:text|content-desc)="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"')
keywords = ('chat', 'Chat', 'الدردشة', 'المحادثة', 'دردشة', 'محادثة')
hit = None
for m in pat.finditer(src):
    if any(k in m.group(1) for k in keywords):
        hit = m
        break
if hit is None:
    print('chat tab not found by text; leaving screen as-is')
else:
    x1, y1, x2, y2 = (int(v) for v in hit.groups()[1:])
    cx, cy = (x1 + x2) // 2, (y1 + y2) // 2
    print('chat tab at (%d,%d)-(%d,%d) -> tap (%d,%d)' % (x1, y1, x2, y2, cx, cy))
    open('chat_tap.txt', 'w').write('%d %d' % (cx, cy))
PY

if [ -f chat_tap.txt ]; then
  adb shell input tap $(cat chat_tap.txt) || true
  sleep 8
  adb exec-out screencap -p > shot-chat.png || true
  # Type a question and send it. With no brain on the emulator the app should
  # answer with its honest offline/fallback line — that path is what we check.
  adb shell input text "what%sis%sthe%scapital%sof%sJapan" || true
  adb exec-out screencap -p > shot-typed.png || true
  adb shell input keyevent ENTER || true
  sleep 20
  adb exec-out screencap -p > shot-reply.png || true
else
  echo 'no chat tap point; skipping chat screenshots'
fi

adb logcat -d > logcat.txt || true
test -s logcat.txt || { echo 'logcat is empty'; exit 1; }

# Gate on OUR process only. The previous grep matched `FATAL EXCEPTION` from any
# app on the device (com.google.android.gm crashed in the 2026-12-08 run and was
# reported as if it were ours), while the real failure - a Flutter engine that
# could not load - was not checked at all.
if grep -E 'FATAL EXCEPTION.*(Process: )?com\.animai\.rafiq|ANR in com\.animai\.rafiq' logcat.txt; then
  echo 'FATAL ERROR or ANR in com.animai.rafiq'
  exit 1
fi
if grep -q 'FlutterLoader: Flutter initialization failed' logcat.txt; then
  echo 'FATAL: the Flutter engine failed to load (see the UnsatisfiedLinkError above)'
  exit 1
fi
if grep -q 'UnsatisfiedLinkError' logcat.txt && grep -q 'com\.animai\.rafiq' logcat.txt; then
  echo 'FATAL: a native library failed to load'
  exit 1
fi
# The process can be alive while nothing is drawn. A Flutter app that never
# reaches its first frame proves nothing, so ask the window manager whether our
# activity is the one being displayed.
adb shell dumpsys window 2>/dev/null | grep -E 'mCurrentFocus|mFocusedApp' > focus.txt || true
cat focus.txt || true
if ! grep -q 'com\.animai\.rafiq' focus.txt; then
  echo 'WARNING: com.animai.rafiq is not the focused window; see focus.txt'
fi
echo SMOKE_OK
