import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Two facts that only reading the files can keep true.
///
/// 1. The APK carries every LiteRT accelerator Google ever built, because the
///    plugin's build hook copies the whole tarball into jniLibs. 94.4 MB of
///    that is unreachable from this app: the only backends it ever asks for
///    are `PreferredBackend.cpu` and `PreferredBackend.gpu`
///    (`lib/ai/flutter_gemma_chat_engine.dart`), never `.npu`, and the WebGPU
///    path is desktop-only. `android/app/build.gradle` excludes them.
///
///    If someone deletes those excludes, nothing fails to compile, no test
///    turns red, and the download grows by 94 MB. This test is the only thing
///    that notices.
///
/// 2. The exclusion list is only safe while nothing the app loads links
///    against the excluded libraries. Measured with `DT_NEEDED` on the arm64
///    set: `libLiteRtLm.so` needs the constraint provider, libdl, liblog,
///    libandroid, libGLESv3, libEGL, libm and libc — no QNN library. A future
///    plugin bump that adds such a link would make the exclusion a crash, so
///    the engine's backend choice is asserted here too.
void main() {
  final gradle = File('android/app/build.gradle').readAsStringSync();
  final engine =
      File('lib/ai/flutter_gemma_chat_engine.dart').readAsStringSync();

  // The comment block above the excludes names the libraries it removes; the
  // assertions below read the actual list, so a library mentioned only in
  // prose cannot satisfy them.
  //
  // The closing bracket is found as the first `]` that starts a line, not as
  // `])`: the list is written `excludes += [` ... `]` on the AGP 8.11 DSL
  // because `excludes` is a plain MutableSet there, not a Property. Tying the
  // search to one of those two spellings is how this test broke the first
  // time the syntax changed.
  String exclusions() {
    final start = gradle.indexOf('jniLibs {');
    expect(start, isNot(-1), reason: 'jniLibs block is gone from build.gradle');
    final open = gradle.indexOf('[', start);
    expect(open, isNot(-1), reason: 'the excludes list never opens');
    var close = -1;
    for (var i = open + 1; i < gradle.length; i++) {
      if (gradle[i] != ']') continue;
      // The closing bracket may be indented, so look back to the line start
      // and accept it only if everything between is whitespace. That still
      // rejects a `]` inside a quoted library name.
      var lineStart = i - 1;
      while (lineStart > open && gradle[lineStart] != '\n') {
        lineStart--;
      }
      final indent = gradle.substring(lineStart + 1, i);
      if (indent.trim().isEmpty) {
        close = i;
        break;
      }
    }
    expect(close, isNot(-1), reason: 'the excludes list is not closed');
    return gradle.substring(open, close);
  }

  test('the NPU stack stays out of the APK', () {
    final list = exclusions();
    for (final lib in [
      'libQnnHtp.so',
      'libQnnSystem.so',
      'libQnnHtpV73Stub.so',
      'libQnnHtpV73Skel.so',
      'libQnnHtpV75Stub.so',
      'libQnnHtpV75Skel.so',
      'libQnnHtpV79Stub.so',
      'libQnnHtpV79Skel.so',
      'libQnnHtpV81Stub.so',
      'libQnnHtpV81Skel.so',
      'libLiteRtDispatch_Qualcomm.so',
    ]) {
      expect(list, contains(lib),
          reason: '$lib is back in the APK — 65 MB of a backend the app never '
              'asks for');
    }
  });

  test('the desktop GPU path and the Vulkan debug layer stay out', () {
    final list = exclusions();
    for (final lib in [
      'libLiteRtWebGpuAccelerator.so',
      'libLiteRtTopKWebGpuSampler.so',
      'libVkLayer_khronos_validation.so',
    ]) {
      expect(list, contains(lib), reason: '$lib is back in the APK');
    }
  });

  test('the libraries the GPU toggle does reach stay in', () {
    // Excluding these would break the one accelerator the app can actually
    // use. They are asserted absent from the exclusion list, not present in
    // the APK, because presence is the default.
    final list = exclusions();
    for (final lib in [
      'libLiteRtOpenClAccelerator.so',
      'libLiteRtTopKOpenClSampler.so',
      'libLiteRtGpuAccelerator.so',
      'libLiteRtLm.so',
      'libGemmaModelConstraintProvider.so',
      'libStreamProxy.so',
    ]) {
      expect(list, isNot(contains(lib)),
          reason: '$lib must stay in the APK: the CPU path links against it, '
              'or the GPU toggle loads it');
    }
  });

  test('the engine never asks for the NPU backend', () {
    // The exclusion list's whole justification. If a future change requests
    // PreferredBackend.npu, the QNN libraries have to come back first.
    expect(engine, isNot(contains('PreferredBackend.npu')),
        reason: 'the app now requests the NPU backend, but its libraries are '
            'excluded from the APK');
    expect(engine, contains('PreferredBackend.gpu'));
    expect(engine, contains('PreferredBackend.cpu'));
  });
}
