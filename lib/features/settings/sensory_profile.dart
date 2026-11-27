import 'dart:convert';

import '../../core/models/app_settings.dart';

/// `AT-16`: the parent's sensory settings, as one file they can keep.
///
/// ## Why a named profile and not a backup of the settings row
///
/// The settings the parent settled on **are** the accessibility configuration.
/// A child who needs motion at 0, sounds off and a pinned room does not need
/// them "again" after a reinstall — they need them *back*, and finding them
/// again by trial is a process the child pays for in incidents.
///
/// ## Why an explicit field list and not `toJson()` on the whole row
///
/// The row contains `parentPinHash` and `kidsMinutes`. A profile file is
/// something a parent will put in cloud storage, send to a grandparent, or
/// paste into a support email. A `toJson` over the whole collection would carry
/// a PIN hash into all three. The list below is a deliberate allow-list: adding
/// a field to [AppSettings] does not silently add it to an exportable file.
///
/// `parentPinHash` is excluded for a second reason too: it is a *salt hash of a
/// secret*, and a profile restored onto a different device would either fail to
/// match (so the PIN would appear to be wrong) or match a PIN the parent no
/// longer remembers setting. Neither is a thing to ship silently.
class SensoryProfile {
  const SensoryProfile({
    required this.version,
    required this.motionScale,
    required this.stillBody,
    required this.spontaneousSounds,
    required this.cuesEnabled,
    required this.bodyLoopEnabled,
    required this.roomHour,
    required this.dimFlashing,
    required this.haptics,
    required this.touchDelayMs,
    required this.soundEnabled,
  });

  /// Format version. A file with a version this build does not know is
  /// rejected rather than partially applied: half a sensory profile is worse
  /// than none, because the parent cannot tell which half took.
  static const int currentVersion = 1;

  final int version;
  final double motionScale;
  final bool stillBody;
  final bool spontaneousSounds;
  final bool cuesEnabled;
  final bool bodyLoopEnabled;
  final int roomHour;
  final bool dimFlashing;
  final bool haptics;
  final int touchDelayMs;
  final bool soundEnabled;

  /// The fields, in the order they appear in the file.
  ///
  /// Written out rather than reflected so the format is readable in a text
  /// editor and diffable between two exports — a parent comparing "what I had
  /// before" with "what I have now" should be able to see the difference.
  Map<String, Object?> toJson() => <String, Object?>{
        'app': 'rafiq',
        'kind': 'sensory-profile',
        'version': version,
        'motionScale': motionScale,
        'stillBody': stillBody,
        'spontaneousSounds': spontaneousSounds,
        'cuesEnabled': cuesEnabled,
        'bodyLoopEnabled': bodyLoopEnabled,
        'roomHour': roomHour,
        'dimFlashing': dimFlashing,
        'haptics': haptics,
        'touchDelayMs': touchDelayMs,
        'soundEnabled': soundEnabled,
      };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// Reads a profile from [settings], for export.
  static SensoryProfile fromSettings(AppSettings s) => SensoryProfile(
        version: currentVersion,
        motionScale: s.motionScale,
        stillBody: s.reduceMotion,
        spontaneousSounds: s.spontaneousSounds,
        cuesEnabled: s.cuesEnabled,
        bodyLoopEnabled: s.bodyLoopEnabled,
        roomHour: s.roomHour,
        dimFlashing: s.dimFlashing,
        haptics: s.haptics,
        touchDelayMs: s.touchDelayMs,
        soundEnabled: s.soundEnabled,
      );

  /// Applies a profile to [settings], returning the row.
  ///
  /// Deliberately does **not** touch anything outside the sensory list: the
  /// pet, the chat history, the PIN and the kids usage are not in the file and
  /// must not be reset by importing one.
  AppSettings applyTo(AppSettings settings) {
    settings
      ..motionScale = motionScale
      // Both written, for the same reason the home screen reads both: a build
      // that still looks at the old field must agree with the new one.
      ..reduceMotion = stillBody || motionScale <= 0.0
      ..spontaneousSounds = spontaneousSounds
      ..cuesEnabled = cuesEnabled
      ..bodyLoopEnabled = bodyLoopEnabled
      ..roomHour = roomHour
      ..dimFlashing = dimFlashing
      ..haptics = haptics
      ..touchDelayMs = touchDelayMs
      ..soundEnabled = soundEnabled;
    return settings;
  }
}

/// What went wrong reading a profile, in terms a parent can act on.
enum ProfileError {
  /// The text is not JSON at all.
  notJson,

  /// JSON, but not a Rafiq profile — a photo, a chat export, another app.
  notProfile,

  /// A version this build does not understand.
  wrongVersion,

  /// A field is missing or the wrong type.
  malformed,
}

class ProfileResult {
  const ProfileResult.ok(this.profile)
      : error = null,
        detail = '';
  const ProfileResult.failed(this.error, this.detail) : profile = null;

  final SensoryProfile? profile;
  final ProfileError? error;
  final String detail;

  bool get isOk => profile != null;
}

/// Parses a profile file.
///
/// Every failure is named rather than thrown: the caller shows the parent a
/// sentence, and "could not read the file" is not a sentence a parent can act
/// on when the alternative is "this is not a Rafiq settings file".
ProfileResult decodeProfile(String text) {
  Object? raw;
  try {
    raw = jsonDecode(text);
  } catch (_) {
    return const ProfileResult.failed(
      ProfileError.notJson,
      'The file is not readable as text-based settings.',
    );
  }
  if (raw is! Map) {
    return const ProfileResult.failed(
      ProfileError.notProfile,
      'The file does not contain a settings object.',
    );
  }
  final map = raw.cast<String, Object?>();
  if (map['app'] != 'rafiq' || map['kind'] != 'sensory-profile') {
    return const ProfileResult.failed(
      ProfileError.notProfile,
      'This is not a Rafiq sensory profile.',
    );
  }
  final version = map['version'];
  if (version is! int) {
    return const ProfileResult.failed(
      ProfileError.malformed,
      'The profile has no version number.',
    );
  }
  if (version > SensoryProfile.currentVersion) {
    return ProfileResult.failed(
      ProfileError.wrongVersion,
      'This profile was made by a newer version of the app '
      '(format $version, this build reads '
      '${SensoryProfile.currentVersion}).',
    );
  }

  // Typed reads, so a string where a number belongs is a named failure rather
  // than a crash halfway through applying it.
  final motionScale = _asDouble(map['motionScale']);
  final stillBody = _asBool(map['stillBody']);
  final spontaneousSounds = _asBool(map['spontaneousSounds']);
  final cuesEnabled = _asBool(map['cuesEnabled']);
  final bodyLoopEnabled = _asBool(map['bodyLoopEnabled']);
  final roomHour = _asInt(map['roomHour']);
  final dimFlashing = _asBool(map['dimFlashing']);
  final haptics = _asBool(map['haptics']);
  final touchDelayMs = _asInt(map['touchDelayMs']);
  final soundEnabled = _asBool(map['soundEnabled']);

  final missing = <String>[
    if (motionScale == null) 'motionScale',
    if (stillBody == null) 'stillBody',
    if (spontaneousSounds == null) 'spontaneousSounds',
    if (cuesEnabled == null) 'cuesEnabled',
    if (bodyLoopEnabled == null) 'bodyLoopEnabled',
    if (roomHour == null) 'roomHour',
    if (dimFlashing == null) 'dimFlashing',
    if (haptics == null) 'haptics',
    if (touchDelayMs == null) 'touchDelayMs',
    if (soundEnabled == null) 'soundEnabled',
  ];
  if (missing.isNotEmpty) {
    return ProfileResult.failed(
      ProfileError.malformed,
      'The profile is missing or has the wrong type for: '
      '${missing.join(', ')}.',
    );
  }

  return ProfileResult.ok(
    SensoryProfile(
      version: version,
      motionScale: motionScale!,
      stillBody: stillBody!,
      spontaneousSounds: spontaneousSounds!,
      cuesEnabled: cuesEnabled!,
      bodyLoopEnabled: bodyLoopEnabled!,
      roomHour: roomHour!,
      dimFlashing: dimFlashing!,
      haptics: haptics!,
      touchDelayMs: touchDelayMs!,
      soundEnabled: soundEnabled!,
    ),
  );
}

double? _asDouble(Object? v) {
  if (v is num) return v.toDouble();
  return null;
}

int? _asInt(Object? v) {
  if (v is int) return v;
  if (v is double && v == v.roundToDouble()) return v.toInt();
  return null;
}

bool? _asBool(Object? v) => v is bool ? v : null;
