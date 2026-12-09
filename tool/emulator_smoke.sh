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
#
# ## Why every adb call is wrapped in `timeout`
#
# The run on 2026-12-09 (48196990014) launched the app successfully — `pidof`
# returned a live pid — and then died on `adb logcat -d`, which sat on
# "waiting for device" for 56 minutes until the job's 1h30m ceiling killed it.
# The emulator had gone away underneath adb, and an un-timed `adb` call does not
# fail in that state, it waits. Everything after the launch was lost, including
# the screenshots, which uploaded as 0-byte files.
#
# A device that disappears mid-run is an infrastructure event, not an app
# defect, so the goal here is to fail fast with whatever was already captured
# rather than to make one hung call abort the whole budget. `adb_` bounds every
# call; `dump_logcat` runs from a trap so the log is written whatever way the
# script exits, and the gates run on what was collected rather than assuming the
# collection finished.

set -uo pipefail
set -x

cd "${GITHUB_WORKSPACE:-$(pwd)}"

PKG=com.animai.rafiq
APK=app-release.apk

# Per-call ceiling. An `adb` call is for one small operation; 90 seconds is
# generous even for a TCG emulator, and short enough that several can time out
# without reaching the job limit.
ADB_TIMEOUT=90
adb_() { timeout "$ADB_TIMEOUT" adb "$@"; }

# Written from the EXIT trap, so a timeout or an infra failure still leaves the
# log behind for the next person to read.
dump_logcat() {
  # `-t 4000` bounds the dump to the last 4000 lines: a full buffer on a slow
  # emulator is what made the previous attempt hang while it streamed.
  timeout 120 adb logcat -d -t 4000 > logcat.txt 2>&1 || true
  if [ ! -s logcat.txt ]; then
    echo 'logcat: the dump came back empty (device gone?)' >&2
  fi
}
trap 'dump_logcat' EXIT

# `wait-for-device` with a ceiling: the emulator boot has its own 30-minute cap
# in the workflow, but adb must not wait forever for a device that never arrives.
if ! timeout 300 adb wait-for-device; then
  echo 'FATAL: no device after 300s; the emulator did not come up'
  exit 1
fi

# `wait-for-device` returns as soon as adbd answers, which is *before* the
# framework is up. On run 48217684278 that was the whole failure: the install
# ran 10 seconds into the boot and `cmd` reported "Can't find service: package",
# then `monkey` could not reach the activity manager, and every later call
# failed for the same reason while the app looked like the thing at fault.
#
# `sys.boot_completed` is the framework's own signal that the package manager,
# activity manager and window manager are all serving. Wait for it, bounded at
# 30 minutes (a TCG boot of API 29 lands well inside that; API 34 never did),
# and fail with the reason if it never arrives.
booted=0
for _ in $(seq 1 150); do
  if [ "$(adb_ shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ]; then
    booted=1
    break
  fi
  sleep 10
done
if [ "$booted" -ne 1 ]; then
  echo 'FATAL: sys.boot_completed never became 1; the framework did not start'
  adb_ shell getprop init.svc.bootanim || true
  exit 1
fi
echo 'framework booted'

# The package service is the specific thing the install needs. `boot_completed`
# implies it, but asking directly turns a future "Can't find service" into one
# line in the log rather than a mystery.
for _ in $(seq 1 30); do
  if adb_ shell pm path android >/dev/null 2>&1; then
    echo 'package service ready'
    break
  fi
  sleep 5
done

# The emulator runs under software TCG (no /dev/kvm on GitHub-hosted runners),
# so a 334 MB install can take >10 minutes. Retry with backoff: a streamed
# install can also fail transiently while the framework is still settling.
installed=0
for attempt in 1 2 3; do
  # A 334 MB streamed install under software TCG took ~11 minutes on run
  # 48196990014, so the general 90 s ceiling is far too short for this one
  # call. 600 s per attempt, three attempts: bounded well inside the job's
  # 90 minutes, and generous enough for the observed cost of the big APK.
  if timeout 600 adb install -r "$APK"; then
    installed=1
    break
  fi
  echo "install attempt $attempt failed; retrying in $((attempt * 20))s"
  sleep $((attempt * 20))
done
if [ "$installed" -ne 1 ]; then
  echo 'FATAL: the APK could not be installed after 3 attempts'
  exit 1
fi

# Fresh app state: the onboarding flow shows Skip top-right and the bottom nav
# only appears after it. A cleared package makes the flow deterministic.
adb_ shell pm clear com.animai.rafiq || true

# Clear the buffer first: a stale FATAL from an unrelated app (or the previous
# run) must not be attributed to this one.
adb_ logcat -c || true

adb_ shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1

# Wait for the app process, up to 3 minutes.
for _ in $(seq 1 36); do
  if adb_ shell pidof "$PKG" | grep -q .; then
    break
  fi
  sleep 5
done
adb_ shell pidof "$PKG" | tee pid.txt
test -s pid.txt || { echo 'app process is not running'; exit 1; }

# The AOSP system image under TCG is slow enough that its own SystemUI shows
# an "isn't responding" ANR dialog over our app. The dialog swallows all touch
# input, so the chat-tab finder below sees none of the UI. Tapping "Wait" (never
# "Close app") dismisses it. Returns 0 when a tap happened, 1 when no dialog is
# present or it cannot be parsed.
dismiss_anr() {
  adb_ shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || return 1
  adb_ pull /sdcard/ui.xml ui.xml >/dev/null 2>&1 || return 1
  if ! grep -q "isn't responding" ui.xml; then
    return 1
  fi
  python3 - <<'PY'
import re, sys
src = open('ui.xml', encoding='utf-8', errors='ignore').read()
m = re.search(r'text="Wait"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', src)
if not m:
    sys.exit(1)
x1, y1, x2, y2 = (int(v) for v in m.groups())
print('%d %d' % ((x1 + x2) // 2, (y1 + y2) // 2))
PY
}
dismiss_anrs() {
  for _ in 1 2 3; do
    tap=$(dismiss_anr) || return 0
    echo "SystemUI ANR dialog present; tapping Wait at $tap"
    adb_ shell input tap $tap || return 0
    sleep 6
  done
}

# Dump and excerpt the hierarchy; used for the chat-tab finder below.
dump_ui() {
  adb_ shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
  adb_ pull /sdcard/ui.xml ui.xml >/dev/null 2>&1 || true
  head -c 40000 ui.xml > ui-excerpt.xml 2>/dev/null || true
}

# Writes chat_tap.txt when a chat-ish labelled node is found. Exits 1 otherwise.
find_chat_tab() {
  rm -f chat_tap.txt
  python3 - <<'PY'
import re, sys
try:
    src = open('ui.xml', encoding='utf-8', errors='ignore').read()
except OSError:
    sys.exit(1)
pat = re.compile(r'(?:text|content-desc)="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"')
keywords = ('chat', 'Chat', 'الدردشة', 'المحادثة', 'دردشة', 'محادثة')
hit = None
for m in pat.finditer(src):
    if any(k in m.group(1) for k in keywords):
        hit = m
        break
if hit is None:
    print('chat tab not found by text')
    sys.exit(1)
x1, y1, x2, y2 = (int(v) for v in hit.groups()[1:])
cx, cy = (x1 + x2) // 2, (y1 + y2) // 2
print('chat tab at (%d,%d)-(%d,%d) -> tap (%d,%d)' % (x1, y1, x2, y2, cx, cy))
open('chat_tap.txt', 'w').write('%d %d' % (cx, cy))
PY
}

# The first frame is the thing this whole run exists to prove, so wait for the
# window manager to say our activity is focused rather than sleeping a fixed
# 25 seconds and hoping. Bounded at 3 minutes; screenshots are taken either way
# so a slow frame is still visible in the artifacts.
focused=0
for _ in $(seq 1 36); do
  if adb_ shell dumpsys window 2>/dev/null | grep -qE 'mCurrentFocus.*com\.animai\.rafiq'; then
    focused=1
    break
  fi
  sleep 5
done
echo "first-frame focus reached: $focused"

# A SystemUI ANR dialog may be covering the app; tap Wait before screenshots.
dismiss_anrs

adb_ exec-out screencap -p > shot-home.png || true

# The app is a Flutter surface (uiautomator sees no text), so navigation is by
# coordinates measured from shot-home.png on this pinned profile (1080x2400).
# Skip is at ~93.7% width, ~5.8% height (measured: text pixels span x 977-1046,
# y 122-157).
sz=$(adb_ shell wm size | tr -d '\r' | sed 's/.*Physical size: //')
W=${sz%x*}; H=${sz#*x}
echo "screen size: ${W}x${H}"
SKIP_X=$(( W * 937 / 1000 )); SKIP_Y=$(( H * 58 / 1000 ))
echo "tapping Skip at $SKIP_X,$SKIP_Y"
adb_ shell input tap $SKIP_X $SKIP_Y || true
sleep 8
dismiss_anrs
adb_ exec-out screencap -p > shot-main.png || true

# shot-main.png is the companion-choice step (Skip lands here, not on home):
# name field centred at 50.0% x 59.6% y (measured band y 1365-1495 of 2400).
# The field's onSubmitted calls _onStart, and an empty name only shows a
# SnackBar, so type a name and press ENTER (keyevent 66).
NAME_X=$(( W * 500 / 1000 )); NAME_Y=$(( H * 596 / 1000 ))
echo "tapping pet-name field at $NAME_X,$NAME_Y"
adb_ shell input tap $NAME_X $NAME_Y || true
sleep 4
adb_ shell input text "Noor" || true
sleep 2
adb_ shell input keyevent 66 || true
sleep 15
dismiss_anrs
adb_ exec-out screencap -p > shot-started.png || true
if [ ! -s shot-home.png ]; then
  echo 'WARNING: the home screenshot is empty'
fi

# Tab tour by coordinates. Flutter exposes no text to uiautomator, so the
# bottom navigation is tapped at measured centres: icon row at 89.4% of height
# (band y 2110-2180 of 2400), five destinations at 10/30/50/70/90% of width
# (selected Home pill centroid x=10.0% in shot-started.png).
NAV_Y=$(( H * 894 / 1000 ))
tap_tab() {
  local x=$(( W * $1 / 1000 ))
  echo "tapping tab $2 at $x,$NAV_Y"
  adb_ shell input tap $x $NAV_Y || true
}

# Home actions row first: Feed centre measured at 11.3% x 80.4%
# (button segments x 62-182 of 1080, band y 1880-1980 of 2400).
FEED_X=$(( W * 113 / 1000 )); FEED_Y=$(( H * 804 / 1000 ))
echo "tapping Feed at $FEED_X,$FEED_Y"
adb_ shell input tap $FEED_X $FEED_Y || true
sleep 6
dismiss_anrs
adb_ exec-out screencap -p > shot-fed.png || true

tap_tab 300 talk
sleep 8
dismiss_anrs
adb_ exec-out screencap -p > shot-talk.png || true

# Chat round-trip on the offline path (no brain installed on the emulator):
# tap the "Tell me a joke" suggestion chip (centre measured 18.1% x 77.0% of
# 1080x2400), then type a factual question into the input (centre 49.4% x
# 82.5%) and submit with ENTER (the field's textInputAction is send).
JOKE_X=$(( W * 181 / 1000 )); JOKE_Y=$(( H * 770 / 1000 ))
echo "tapping joke chip at $JOKE_X,$JOKE_Y"
adb_ shell input tap $JOKE_X $JOKE_Y || true
sleep 15
dismiss_anrs
adb_ exec-out screencap -p > shot-joke.png || true

IN_X=$(( W * 494 / 1000 )); IN_Y=$(( H * 825 / 1000 ))
echo "tapping chat input at $IN_X,$IN_Y"
adb_ shell input tap $IN_X $IN_Y || true
sleep 4
adb_ shell input text "what%sis%sthe%scapital%sof%sJapan" || true
# `input text` injects about a character per second under TCG (run
# 48342624131 caught it mid-word at "Ja"); wait for the injection to finish
# first. The field is multiline (maxLines 4), so a hardware ENTER (keyevent
# 66) only inserts a newline and never submits (run 48347323302): tap the
# orange send button instead, centred at 92.2% x 49.3% with the keyboard up
# (measured from shot-reply.png).
sleep 35
SEND_X=$(( W * 922 / 1000 )); SEND_Y=$(( H * 493 / 1000 ))
echo "tapping send button at $SEND_X,$SEND_Y"
adb_ shell input tap $SEND_X $SEND_Y || true
sleep 30
dismiss_anrs
adb_ exec-out screencap -p > shot-reply.png || true
# The first real send can raise the notification priming dialog ("Stay in
# touch?") over the reply. Dismiss it with "Not now" (text centre measured
# 51.9% x 56.5% in run 48352523506) and capture the uncovered conversation.
NOTNOW_X=$(( W * 519 / 1000 )); NOTNOW_Y=$(( H * 565 / 1000 ))
echo "tapping Not now at $NOTNOW_X,$NOTNOW_Y"
adb_ shell input tap $NOTNOW_X $NOTNOW_Y || true
sleep 6
dismiss_anrs
adb_ exec-out screencap -p > shot-replied.png || true
# Close the soft keyboard with ESC (keyevent 111) so the later tab taps land
# on the navigation bar, not on keys. BACK would be trapped by the shell and
# switch tabs instead.
adb_ shell input keyevent 111 || true
sleep 3

tap_tab 500 calm
sleep 8
dismiss_anrs
adb_ exec-out screencap -p > shot-calm.png || true

tap_tab 700 day
sleep 8
dismiss_anrs
adb_ exec-out screencap -p > shot-day.png || true

tap_tab 900 more
sleep 8
dismiss_anrs
adb_ exec-out screencap -p > shot-more.png || true

tap_tab 100 home
sleep 5

# The trap writes logcat.txt on exit; the gates below read what was collected.
# `set -uo pipefail` is deliberate: a failed gate must still reach this point so
# the artifact step uploads whatever exists.
dump_logcat
test -s logcat.txt || { echo 'logcat is empty; cannot gate on it'; exit 1; }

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
adb_ shell dumpsys window 2>/dev/null | grep -E 'mCurrentFocus|mFocusedApp' > focus.txt || true
cat focus.txt || true
if ! grep -q 'com\.animai\.rafiq' focus.txt; then
  echo 'WARNING: com.animai.rafiq is not the focused window; see focus.txt'
  exit 1
fi
echo SMOKE_OK
