import 'trick_book.dart';
import 'voice_commands.dart';

/// Understanding sentences the command lists do not cover ("رفيق روح جيب
/// الكورة", "Rafiq, show me you're happy") with the on-device model.
///
/// The model only picks one label from a closed list, so it can never make
/// the pet do something that does not exist; anything else is "none".
class FreeCommand {
  FreeCommand._();

  static const Map<String, VoiceCommand> labels = {
    'sit': VoiceCommand(VoiceIntent.trick, trick: Trick.sit),
    'lie_down': VoiceCommand(VoiceIntent.trick, trick: Trick.lieDown),
    'paw': VoiceCommand(VoiceIntent.trick, trick: Trick.paw),
    'spin': VoiceCommand(VoiceIntent.trick, trick: Trick.spin),
    'speak': VoiceCommand(VoiceIntent.trick, trick: Trick.speak),
    'jump': VoiceCommand(VoiceIntent.trick, trick: Trick.jump),
    'roll_over': VoiceCommand(VoiceIntent.trick, trick: Trick.rollOver),
    'love': VoiceCommand(VoiceIntent.love),
    'come': VoiceCommand(VoiceIntent.come),
    'dance': VoiceCommand(VoiceIntent.dance),
    'sleep': VoiceCommand(VoiceIntent.sleep),
    'joke': VoiceCommand(VoiceIntent.joke),
    'play': VoiceCommand(VoiceIntent.play),
    'praise': VoiceCommand(VoiceIntent.praise),
    'hello': VoiceCommand(VoiceIntent.hello),
    'eat': VoiceCommand(VoiceIntent.eat),
    'drink': VoiceCommand(VoiceIntent.drink),
    'bath': VoiceCommand(VoiceIntent.bath),
    'wake': VoiceCommand(VoiceIntent.wake),
    'stop': VoiceCommand(VoiceIntent.stop),
  };

  /// The instruction for the model: a closed-set classification, one word.
  static String prompt(String sentence, String petName) {
    final list = [...labels.keys, 'none'].join(', ');
    return 'You are the command understanding of a virtual pet named $petName. '
        'The owner said (Arabic, any dialect, or English): "$sentence"\n'
        'Which ONE action does the owner want? Choose exactly one label from: $list.\n'
        'Examples: "go get the ball" -> play; "show me you are happy" -> dance; '
        '"are you hungry" -> eat; "give me a hug" -> love; "time for bed" -> sleep; '
        '"what is the weather" -> none.\n'
        'Answer with the label only.';
  }

  /// Reads the model's answer: the first known label it contains.
  static VoiceCommand? parse(String? output) {
    if (output == null) return null;
    final text = output.toLowerCase().replaceAll(RegExp(r'[^a-z_ ]'), ' ');
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    for (final w in words) {
      if (w == 'none') return null;
      final hit = labels[w] ?? labels[w.replaceAll('-', '_')];
      if (hit != null) return hit;
    }
    // "lie down" / "roll over" written with a space.
    for (final entry in labels.entries) {
      if (text.contains(entry.key.replaceAll('_', ' '))) return entry.value;
    }
    return null;
  }
}
