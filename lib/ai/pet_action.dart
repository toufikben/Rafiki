import 'dart:convert';

/// What the pet decided to *do*, as opposed to what it says.
///
/// The model is asked for one of these instead of being asked to answer in
/// prose, so a sentence like "remind me after my meeting" becomes a typed
/// action the app can execute rather than a paragraph the user has to
/// interpret. The set is deliberately closed and small: a small on-device
/// model picks reliably from a short menu and unreliably from a long one, and
/// every action here is something the app can actually carry out.
///
/// Parsing is strict and total. Anything the model returns that is not one of
/// these — a hallucinated action name, a missing argument, a time in the past
/// — parses to null, and the caller falls back to the rule-based parser. A
/// wrong action is worse than no action.
sealed class PetAction {
  const PetAction();

  /// The action name the model is told to emit.
  String get name;

  /// Arguments as the model should send them, for the tool schema.
  static const Map<String, Map<String, dynamic>> schemas = {
    'add_reminder': {
      'type': 'object',
      'properties': {
        'minutes_from_now': {
          'type': 'integer',
          'description': 'How many minutes from now the reminder should ring.',
        },
        'what': {
          'type': 'string',
          'description': 'What to remind the person about, in their language.',
        },
      },
      'required': ['minutes_from_now', 'what'],
    },
    'add_task': {
      'type': 'object',
      'properties': {
        'what': {
          'type': 'string',
          'description': 'The task, in the person\'s own words.',
        },
      },
      'required': ['what'],
    },
    'log_mood': {
      'type': 'object',
      'properties': {
        'level': {
          'type': 'integer',
          'description': 'Mood from 0 (very low) to 4 (great).',
        },
      },
      'required': ['level'],
    },
    'start_breathing': {
      'type': 'object',
      'properties': {
        'minutes': {
          'type': 'integer',
          'description': 'How long to breathe for, 1 to 10 minutes.',
        },
      },
      'required': ['minutes'],
    },
    'remember_fact': {
      'type': 'object',
      'properties': {
        'kind': {
          'type': 'string',
          'description': 'One of: name, likes, dislikes, event, birthday.',
        },
        'value': {
          'type': 'string',
          'description': 'The fact itself, short.',
        },
      },
      'required': ['kind', 'value'],
    },
    'change_behavior': {
      'type': 'object',
      'properties': {
        'behavior': {
          'type': 'string',
          'description':
              'One of: idle, walking, running, eating, playing, celebrating, '
                  'followingCursor, begging, hiding, sleeping.',
        },
      },
      'required': ['behavior'],
    },
    'search_files': {
      'type': 'object',
      'properties': {
        'query': {
          'type': 'string',
          'description':
              'What to look for in their own files: a word from the file '
                  'name, or a word it probably contains. Must not be empty.',
        },
      },
      'required': ['query'],
    },
  };

  /// The instruction block that teaches the model the menu. Kept next to the
  /// schemas so the two cannot drift apart.
  static String get instruction => instructionFor(english: true);

  /// The menu instruction in the language the pet is speaking.
  ///
  /// The tool *names* and arguments stay in English in both versions: they are
  /// function identifiers the parser matches exactly, and translating them
  /// would produce calls that never validate. Only the prose around them is
  /// translated, which matters because this block is appended to the system
  /// instruction — an Arabic persona followed by English paragraphs measurably
  /// pulls a small model's reply into English.
  static String instructionFor({required bool english}) {
    final buffer = StringBuffer();
    if (!english) {
      buffer
        ..writeln('يمكنك أيضاً أن تفعل أشياء لصاحبك، لا أن تتكلم فقط.')
        ..writeln(
            'إذا طلب منك واحدة مما يلي فاردّ باستدعاء أداة فقط، بلا كلام:')
        ..writeln(
            '- add_reminder(minutes_from_now, what): طلب منك تذكيره لاحقاً.')
        ..writeln('- add_task(what): طلب منك أن تتذكر له شيئاً يفعله.')
        ..writeln('- log_mood(level): أخبرك بشعوره، من 0 إلى 4.')
        ..writeln('- start_breathing(minutes): يشعر بتوتر ويريد أن يهدأ.')
        ..writeln('- remember_fact(kind, value): أخبرك بحقيقة ثابتة عنه.')
        ..writeln('- change_behavior(behavior): طلب منك أن تفعل شيئاً جسدياً '
            'الآن. behavior واحدة من: ${knownBehaviors.join(', ')}.')
        ..writeln('- search_files(query): سأل عن ملف في هاتفه، مثل "أين '
            'فاتورة الماء". ضع في query الكلمة التي سيبحث عنها.')
        ..writeln('أما إذا كانت الرسالة مجرد حديث عادي فلا تستدعِ أي أداة: '
            'أجب بشكل طبيعي وبنفس شخصيتك في جملة أو جملتين قصيرتين.');
      return buffer.toString();
    }
    buffer
      ..writeln('You can also DO things for your person, not only talk.')
      ..writeln('If their message asks for one of these, reply with a tool '
          'call and nothing else:')
      ..writeln('- add_reminder(minutes_from_now, what) — they asked to be '
          'reminded later.')
      ..writeln('- add_task(what) — they asked to remember to do something.')
      ..writeln('- log_mood(level) — they told you how they feel, 0..4.')
      ..writeln('- start_breathing(minutes) — they are stressed and want to '
          'calm down.')
      ..writeln('- remember_fact(kind, value) — they told you a lasting fact '
          'about themselves.')
      ..writeln('- change_behavior(behavior) — they told you to do something '
          'physical right now. behavior is one of: '
          '${knownBehaviors.join(', ')}.')
      ..writeln('- search_files(query) — they asked where a file of theirs is, '
          'such as "where is the water bill". Put the words to look for in '
          'query.')
      ..writeln('If the message is just conversation, do NOT call a tool: '
          'answer normally, in character, in one or two short sentences.');
    return buffer.toString();
  }

  /// Reads one action out of a model tool call, or null when it is not a
  /// usable action. [now] anchors relative times so a "10 minutes" reminder
  /// is ten minutes from the moment the message arrived, not from the epoch.
  static PetAction? parse(
    String name,
    Map<String, dynamic> args, {
    required DateTime now,
  }) {
    switch (name) {
      case 'add_reminder':
        final minutes = _int(args['minutes_from_now']);
        final what = _text(args['what']);
        if (minutes == null || what == null) return null;
        // A reminder in the past, or one absurdly far out, is a misread.
        if (minutes < 1 || minutes > 60 * 24 * 30) return null;
        return AddReminder(
          at: now.add(Duration(minutes: minutes)),
          what: what,
        );
      case 'add_task':
        final what = _text(args['what']);
        if (what == null) return null;
        return AddTask(what);
      case 'log_mood':
        final level = _int(args['level']);
        if (level == null || level < 0 || level > 4) return null;
        return LogMood(level);
      case 'start_breathing':
        final minutes = _int(args['minutes']);
        if (minutes == null || minutes < 1 || minutes > 10) return null;
        return StartBreathing(minutes);
      case 'remember_fact':
        final kind = _text(args['kind']);
        final value = _text(args['value']);
        if (kind == null || value == null) return null;
        if (!const {'name', 'likes', 'dislikes', 'event', 'birthday'}
            .contains(kind)) {
          return null;
        }
        return RememberFact(kind: kind, value: value);
      case 'change_behavior':
        final behavior = _text(args['behavior']);
        if (behavior == null) return null;
        if (!knownBehaviors.contains(behavior)) return null;
        return ChangeBehavior(behavior);
      case 'search_files':
        final query = _text(args['query']);
        if (query == null) return null;
        return SearchFiles(query);
    }
    return null;
  }

  /// The behaviour names the engine understands, as the model is told them.
  /// Kept in step with [BehaviorType] by a test.
  static const Set<String> knownBehaviors = {
    'idle',
    'walking',
    'running',
    'sleeping',
    'eating',
    'playing',
    'followingCursor',
    'hiding',
    'begging',
    'celebrating',
  };

  static int? _int(Object? raw) {
    if (raw is int) return raw;
    if (raw is double) return raw.round();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  static String? _text(Object? raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.length > 200) return null;
    return trimmed;
  }

  /// A one-line description for the chat bubble, when the app wants to
  /// confirm what it just did.
  String describe({required bool english});
}

class AddReminder extends PetAction {
  const AddReminder({required this.at, required this.what});
  final DateTime at;
  final String what;

  @override
  String get name => 'add_reminder';

  @override
  String describe({required bool english}) =>
      english ? 'Reminder set for $what.' : 'تم ضبط تذكير: $what.';
}

class AddTask extends PetAction {
  const AddTask(this.what);
  final String what;

  @override
  String get name => 'add_task';

  @override
  String describe({required bool english}) =>
      english ? 'Added to your tasks: $what.' : 'أضفت إلى مهامك: $what.';
}

class LogMood extends PetAction {
  const LogMood(this.level);
  final int level;

  @override
  String get name => 'log_mood';

  @override
  String describe({required bool english}) =>
      english ? 'Noted how you feel.' : 'سجّلت شعورك.';
}

class StartBreathing extends PetAction {
  const StartBreathing(this.minutes);
  final int minutes;

  @override
  String get name => 'start_breathing';

  @override
  String describe({required bool english}) => english
      ? 'Let us breathe together for $minutes minutes.'
      : 'لنتنفس معاً $minutes دقائق.';
}

class RememberFact extends PetAction {
  const RememberFact({required this.kind, required this.value});
  final String kind;
  final String value;

  @override
  String get name => 'remember_fact';

  @override
  String describe({required bool english}) =>
      english ? 'I will remember that.' : 'سأتذكر ذلك.';
}

class ChangeBehavior extends PetAction {
  const ChangeBehavior(this.behavior);
  final String behavior;

  @override
  String get name => 'change_behavior';

  @override
  String describe({required bool english}) =>
      english ? 'Doing it now!' : 'أفعلها الآن!';
}

/// "Where is my water bill": the app opens a search over the person's own
/// folders instead of guessing from conversation.
///
/// A *destination*, not an answer. The model does not know what is on the
/// phone, and letting it describe a file it has never seen is the exact
/// failure this action exists to prevent — the screen opens with the words and
/// the person sees what is actually there.
class SearchFiles extends PetAction {
  const SearchFiles(this.query);
  final String query;

  @override
  String get name => 'search_files';

  @override
  String describe({required bool english}) => english
      ? 'Looking in your files for "$query".'
      : 'أبحث في ملفاتك عن «$query».';
}

/// Serialises an action back to the shape a tool result expects, so a test
/// can round-trip what the model would have sent.
String encodeAction(PetAction action) {
  final args = switch (action) {
    AddReminder(:final at, :final what) => {
        'minutes_from_now': at.difference(DateTime.now()).inMinutes,
        'what': what,
      },
    AddTask(:final what) => {'what': what},
    LogMood(:final level) => {'level': level},
    StartBreathing(:final minutes) => {'minutes': minutes},
    RememberFact(:final kind, :final value) => {'kind': kind, 'value': value},
    ChangeBehavior(:final behavior) => {'behavior': behavior},
    SearchFiles(:final query) => {'query': query},
  };
  return jsonEncode({'name': action.name, 'args': args});
}
