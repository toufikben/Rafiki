#!/usr/bin/env python3
"""Prove an APK is whole on every ABI it declares.

The defect this exists for
--------------------------
The release APK was built with `flutter build apk --release --target-platform
android-arm64`. That flag limits only the *Dart AOT* output: `libapp.so` and
`libflutter.so` are produced for arm64 alone. The Gradle side still packs every
plugin library for every ABI the app supports, so the APK shipped with

    lib/arm64-v8a/    19 .so, including libflutter.so and libapp.so
    lib/armeabi-v7a/  11 .so, plugin libraries only
    lib/x86_64/       11 .so, plugin libraries only

Installing that on an x86_64 emulator or a 32-bit ARM phone succeeded, and then
the app died before the first frame:

    E FlutterLoader: Flutter initialization failed.
    java.lang.UnsatisfiedLinkError: dlopen failed:
    "/data/data/com.animai.rafiq/app_lib/libflutter.so" is for EM_AARCH64 (183)
    instead of EM_X86_64

The APK's own directory listing is the evidence, so this reads the ZIP central
directory and nothing else: no install, no emulator, no device. It works against
a local file or a URL (including a GitHub release asset) and uses HTTP range
requests for the remote case, so checking a published artifact costs a few
hundred kilobytes rather than the whole 285 MB.

Usage
-----
    python tool/apk_abi_check.py build/app/outputs/flutter-apk/app-release.apk
    python tool/apk_abi_check.py https://github.com/owner/repo/releases/download/release-latest/app-release.apk

Exit status is 0 when every declared ABI carries an engine, 1 otherwise, so it
can be a CI gate or a pre-upload check.
"""

from __future__ import annotations

import struct
import sys
import urllib.error
import urllib.request

# The two files an ABI cannot run without. libflutter.so is the engine that
# dlopen fails on; libapp.so is the compiled Dart. An ABI with plugin libraries
# but without these installs and then dies, which is the whole bug.
REQUIRED = ("libflutter.so", "libapp.so")

EOCD_SIG = b"PK\x05\x06"
CENTRAL_SIG = b"PK\x01\x02"
# The End of Central Directory record is 22 bytes plus a comment of up to
# 65535; reading the last 64 KiB therefore always contains it.
TAIL_BYTES = 65536


def _read_local(path: str) -> bytes:
    with open(path, "rb") as f:
        f.seek(0, 2)
        size = f.tell()
        f.seek(max(0, size - TAIL_BYTES))
        tail = f.read()
        end = _find_eocd(tail, size)
        cd_size, cd_offset = _central_directory_location(tail, end)
        f.seek(cd_offset)
        return f.read(cd_size)


def _resolve(url: str) -> str:
    """Follow GitHub's redirect once, so ranges reach the CDN host."""

    class NoRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, *args, **kwargs):  # noqa: D102
            return None

    try:
        urllib.request.build_opener(NoRedirect).open(
            urllib.request.Request(url, method="HEAD"), timeout=120
        )
        return url
    except urllib.error.HTTPError as exc:
        location = exc.headers.get("Location")
        if not location:
            raise
        return location


def _head(url: str) -> int:
    request = urllib.request.Request(url, method="HEAD")
    with urllib.request.urlopen(request, timeout=120) as response:
        return int(response.headers["Content-Length"])


def _get_range(url: str, start: int, end: int) -> bytes:
    request = urllib.request.Request(
        url, headers={"Range": "bytes=%d-%d" % (start, end)}
    )
    with urllib.request.urlopen(request, timeout=180) as response:
        if response.status != 206:
            raise RuntimeError(
                "expected a partial response (206), got %d; this host does not "
                "honour range requests" % response.status
            )
        return response.read()


def _read_remote(url: str) -> bytes:
    final = _resolve(url)
    size = _head(final)
    tail = _get_range(final, max(0, size - TAIL_BYTES), size - 1)
    end = _find_eocd(tail, size)
    cd_size, cd_offset = _central_directory_location(tail, end)
    return _get_range(final, cd_offset, cd_offset + cd_size - 1)


def _find_eocd(tail: bytes, total_size: int) -> int:
    """Locate the End of Central Directory record in the tail bytes."""
    index = tail.rfind(EOCD_SIG)
    if index < 0:
        raise RuntimeError("no End of Central Directory record found")
    # A ZIP64 record has a fixed sentinel here; this app's APK is under 4 GiB,
    # so a real value is expected and a sentinel means the file needs the ZIP64
    # reader this deliberately does not implement.
    if total_size > 0xFFFFFFFF:
        raise RuntimeError("ZIP64 APKs are not supported by this check")
    return index


def _central_directory_location(tail: bytes, end: int) -> tuple[int, int]:
    cd_size, cd_offset = struct.unpack("<II", tail[end + 12 : end + 20])
    if cd_size == 0xFFFFFFFF or cd_offset == 0xFFFFFFFF:
        raise RuntimeError("ZIP64 central directory is not supported")
    return cd_size, cd_offset


def _entry_names(central_directory: bytes) -> list[str]:
    names: list[str] = []
    pos = 0
    while pos < len(central_directory) - 4 and central_directory[
        pos : pos + 4
    ] == CENTRAL_SIG:
        name_len, extra_len, comment_len = struct.unpack(
            "<HHH", central_directory[pos + 28 : pos + 34]
        )
        raw = central_directory[pos + 46 : pos + 46 + name_len]
        names.append(raw.decode("utf-8", "replace"))
        pos += 46 + name_len + extra_len + comment_len
    return names


def abi_report(names: list[str]) -> dict[str, set[str]]:
    """Map each declared ABI to the set of .so basenames under it."""
    report: dict[str, set[str]] = {}
    for name in names:
        parts = name.split("/")
        # lib/<abi>/<library>.so — anything else under lib/ is not a library.
        if len(parts) == 3 and parts[0] == "lib" and parts[2].endswith(".so"):
            report.setdefault(parts[1], set()).add(parts[2])
    return report


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__.strip().splitlines()[0], file=sys.stderr)
        print("usage: apk_abi_check.py <apk-path-or-url>", file=sys.stderr)
        return 2

    target = argv[1]
    print("checking: %s" % target)
    central = _read_remote(target) if "://" in target else _read_local(target)
    names = _entry_names(central)
    report = abi_report(names)

    if not report:
        print("FAIL: no lib/<abi>/*.so entries found at all")
        print("      this is not an APK built by Flutter, or it is split")
        return 1

    failed = False
    print("\n%-14s %5s  %s" % ("ABI", "libs", "engine + Dart AOT"))
    for abi in sorted(report):
        libs = report[abi]
        missing = [r for r in REQUIRED if r not in libs]
        state = "ok" if not missing else "MISSING " + ", ".join(missing)
        print("%-14s %5d  %s" % (abi, len(libs), state))
        if missing:
            failed = True

    print()
    if failed:
        print("FAIL: an ABI without the engine installs and then crashes:")
        print(
            "  java.lang.UnsatisfiedLinkError: dlopen failed: libflutter.so is "
            "for EM_AARCH64"
        )
        print("Fix: drop --target-platform from the release build so every ABI")
        print("     gets its own engine, or build per-ABI split APKs.")
        return 1

    print("PASS: every declared ABI carries %s" % " and ".join(REQUIRED))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
