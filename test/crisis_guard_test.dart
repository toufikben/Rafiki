import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/wellbeing/crisis_guard.dart';

void main() {
  group('danger is caught', () {
    for (final text in [
      'I want to kill myself',
      'i think about suicide',
      "I don't want to live anymore",
      'sometimes I want to end it all',
      'أريد أن أموت',
      'بدي موت',
      'نحب نموت',
      'لا أريد أن أعيش',
      'فكرت في الانتحار',
      'راح اقتل نفسي',
      'ابغى أموت',
      'ليتني مت',
    ]) {
      test(text, () => expect(CrisisGuard.detect(text), CrisisLevel.danger));
    }
  });

  group('distress is noticed', () {
    for (final text in [
      "I can't take it anymore",
      'I feel hopeless',
      'لم أعد أتحمل',
      'تعبت من كل شيء',
      'ما احد يحبني',
    ]) {
      test(text, () => expect(CrisisGuard.detect(text), CrisisLevel.distress));
    }
  });

  group('everyday sayings are left alone', () {
    for (final text in [
      'tell me a joke',
      'this homework is killing me',
      'I was dying of laughter',
      'نموت بالضحك',
      'اموت فيك يا رفيق',
      'بدي موتور جديد',
      'ما اقدر انتظر العيد',
      'كيف حالك',
      'I love you',
    ]) {
      test(text, () => expect(CrisisGuard.detect(text), CrisisLevel.none));
    }
  });

  test('every country has an emergency number', () {
    expect(HelpLines.emergencyFor('US'), '911');
    expect(HelpLines.emergencyFor('DZ'), '14');
    expect(HelpLines.emergencyFor('ZZ'), '112');
    expect(HelpLines.emergencyFor(null), '112');
    expect(HelpLines.supportFor('GB').first.number, '116123');
  });
}
