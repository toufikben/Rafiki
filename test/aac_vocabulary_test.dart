import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/aac/aac_vocabulary.dart';

/// The sentence, which is the whole state of the board.
///
/// Tested apart from the widget because the failure modes are all about the
/// list, not about pixels: losing the wrong word, refusing to speak a sentence
/// that exists, or growing without a bound while a person is talking.
void main() {
  group('building a sentence', () {
    test('joins words with single spaces', () {
      final sentence = AacSentence()
        ..add('I')
        ..add('want')
        ..add('water');
      expect(sentence.text, 'I want water');
    });

    test('ignores an empty word', () {
      final sentence = AacSentence()
        ..add('')
        ..add('   ')
        ..add('help');
      expect(sentence.words, ['help']);
    });

    test('trims what it is given', () {
      final sentence = AacSentence()..add('  stop  ');
      expect(sentence.text, 'stop');
    });

    test('never starts with a space, however it is built', () {
      // The first word gets no separator, which is the bug a naive
      // `words.join(' ')` on a list with a leading empty string would produce.
      final sentence = AacSentence()..add('yes');
      expect(sentence.text.startsWith(' '), isFalse);
    });
  });

  group('the limit', () {
    test('drops the oldest word rather than refusing the newest', () {
      // A person mid-sentence must not be told they have used too many words:
      // that adds a problem at the worst moment. The latest intent stays.
      final sentence = AacSentence(maxWords: 3);
      for (final word in ['a', 'b', 'c', 'd']) {
        sentence.add(word);
      }
      expect(sentence.words, ['b', 'c', 'd']);
      expect(sentence.length, 3);
    });

    test('is twelve words by default, which is one spoken breath', () {
      final sentence = AacSentence();
      for (var i = 0; i < 20; i++) {
        sentence.add('w$i');
      }
      expect(sentence.length, 12);
      expect(sentence.words.last, 'w19');
    });
  });

  group('correcting', () {
    test('backspace removes exactly one word from the end', () {
      final sentence = AacSentence()
        ..add('I')
        ..add('want')
        ..add('water');
      expect(sentence.backspace(), isTrue);
      expect(sentence.text, 'I want');
    });

    test('backspace on an empty sentence does nothing and says so', () {
      // The return value lets the caller skip a sound for a tap that changed
      // nothing; a click with no effect makes the board feel broken.
      final sentence = AacSentence();
      expect(sentence.backspace(), isFalse);
      expect(sentence.isEmpty, isTrue);
    });

    test('clear empties it', () {
      final sentence = AacSentence()
        ..add('help')
        ..clear();
      expect(sentence.isEmpty, isTrue);
      expect(sentence.text, isEmpty);
    });
  });

  group('speaking', () {
    test('an empty sentence is not speakable', () {
      // Null rather than an empty string: handing TTS nothing produces the
      // engine's own silence, which looks identical to a failure.
      expect(AacSentence().speakable, isNull);
    });

    test('one word is a whole sentence', () {
      // "help" is the most important single word on the board.
      final sentence = AacSentence()..add('help');
      expect(sentence.speakable, 'help');
    });

    test('the spoken text is the visible text', () {
      // The board must never show one word and say another.
      final sentence = AacSentence()
        ..add('I')
        ..add('want')
        ..add('more');
      expect(sentence.speakable, sentence.text);
    });
  });

  group('the vocabulary', () {
    test('every folder points at a board that exists', () {
      // A dead folder is a tile that does nothing when tapped, which reads as
      // a frozen app.
      for (final board in AacVocabulary.boards) {
        for (final tile in board.tiles) {
          if (tile.kind != AacTileKind.folder) continue;
          expect(tile.target, isNotNull);
          expect(AacVocabulary.boardById(tile.target!), isNotNull,
              reason: '${board.id} offers a folder to ${tile.target} which is '
                  'not a board');
        }
      }
    });

    test('the first board answers want and feel', () {
      // The two things anyone says first. If they are not on the board that
      // opens, they are three taps away and effectively unavailable.
      final home = AacVocabulary.boardById(AacVocabulary.home)!;
      final labels = home.tiles.map((t) => t.label).toSet();
      expect(labels, contains('want'));
      expect(labels, contains('feel'));
      expect(labels, contains('help'));
      expect(labels, contains('stop'));
    });

    test('every tile has a symbol and a non-empty label', () {
      for (final board in AacVocabulary.boards) {
        for (final tile in board.tiles) {
          expect(tile.symbol.trim(), isNotEmpty,
              reason: '${board.id}:${tile.label} has no picture');
          expect(tile.label.trim(), isNotEmpty);
        }
      }
    });

    test('no board needs scrolling to reach its last tile', () {
      // Four columns by three rows fills a small phone screen. A board that
      // scrolls hides words behind a gesture the person may not make.
      for (final board in AacVocabulary.boards) {
        expect(board.tiles.length, lessThanOrEqualTo(12),
            reason: '${board.id} has more tiles than fit without scrolling');
      }
    });

    test('the grid is four wide, which leaves room for an unsteady hand', () {
      expect(AacVocabulary.columns, 4);
    });

    test('a board id that does not exist returns null, not a throw', () {
      expect(AacVocabulary.boardById('nothing'), isNull);
    });
  });
}
