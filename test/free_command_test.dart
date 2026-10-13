import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/engine/free_command.dart';
import 'package:rafiq/engine/trick_book.dart';
import 'package:rafiq/engine/voice_commands.dart';

void main() {
  test('the model answer maps onto a known action only', () {
    expect(FreeCommand.parse('play')?.intent, VoiceIntent.play);
    expect(FreeCommand.parse(' Jump.')?.trick, Trick.jump);
    expect(FreeCommand.parse('roll over')?.trick, Trick.rollOver);
    expect(FreeCommand.parse('lie_down')?.trick, Trick.lieDown);
    expect(FreeCommand.parse('Label: eat')?.intent, VoiceIntent.eat);
    expect(FreeCommand.parse('none'), isNull);
    expect(FreeCommand.parse('fly to the moon'), isNull);
    expect(FreeCommand.parse(null), isNull);
  });

  test('the prompt names the pet, the sentence and every label', () {
    final p = FreeCommand.prompt('روح جيب الكورة', 'Rafiq');
    expect(p, contains('Rafiq'));
    expect(p, contains('روح جيب الكورة'));
    for (final label in FreeCommand.labels.keys) {
      expect(p, contains(label));
    }
  });
}
