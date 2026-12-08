import 'dart:convert';
import 'dart:io';

/// Compares the two ARB files key by key and prints only the problems.
void main() {
  final en = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
      as Map<String, dynamic>;
  final ar = jsonDecode(File('lib/l10n/app_ar.arb').readAsStringSync())
      as Map<String, dynamic>;

  final enKeys = en.keys.where((k) => !k.startsWith('@')).toSet();
  final arKeys = ar.keys.where((k) => !k.startsWith('@')).toSet();

  final missingInAr = enKeys.difference(arKeys).toList()..sort();
  final missingInEn = arKeys.difference(enKeys).toList()..sort();

  final identical = <String>[];
  final emptyAr = <String>[];
  final arabicInEn = <String>[];

  final arabic = RegExp(r'[\u0600-\u06FF]');
  for (final k in enKeys.intersection(arKeys)) {
    final e = (en[k] as String?) ?? '';
    final a = (ar[k] as String?) ?? '';
    if (a.trim().isEmpty) {
      emptyAr.add(k);
    } else if (a == e && RegExp(r'[A-Za-z]').hasMatch(e)) {
      identical.add(k);
    }
    if (arabic.hasMatch(e)) arabicInEn.add(k);
  }

  stdout.writeln('en keys: ${enKeys.length}');
  stdout.writeln('ar keys: ${arKeys.length}');
  stdout.writeln('missing in ar: ${missingInAr.length} $missingInAr');
  stdout.writeln('missing in en: ${missingInEn.length} $missingInEn');
  stdout.writeln('empty ar values: ${emptyAr.length} $emptyAr');
  stdout.writeln('ar identical to en: ${identical.length}');
  for (final k in identical.take(40)) {
    stdout.writeln('  $k = "${en[k]}"');
  }
  stdout.writeln('arabic text in en: ${arabicInEn.length} $arabicInEn');
}
