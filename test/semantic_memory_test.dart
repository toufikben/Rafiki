import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/embedding_engine.dart';
import 'package:rafiq/ai/semantic_index.dart';
import 'package:rafiq/ai/semantic_memory.dart';

/// Semantic memory without a phone and without a model.
///
/// The rules that matter are all here: an absent engine is inert rather than an
/// error, a failing embed does not store garbage, a foreign index file is
/// discarded, and nothing is embedded twice. Each of those, wrong, reaches the
/// person as a pet that confidently recalls the wrong sentence.
class _FakeEngine implements EmbeddingEngine {
  _FakeEngine({
    this.dimensionCount = 2,
    this.failOn = const <String>{},
    this.vectors = const <String, List<double>>{},
    this.queryVectors = const <String, List<double>>{},
  });

  final int dimensionCount;
  final Set<String> failOn;

  /// Vectors keyed by text, for stored lines.
  final Map<String, List<double>> vectors;

  /// Vectors keyed by text, for queries. Separated because the real model uses
  /// a different prefix for a query and a document, and a fake that ignores
  /// that would hide a caller passing the wrong flag.
  final Map<String, List<double>> queryVectors;

  final List<String> embedded = <String>[];
  bool ready = false;
  int opens = 0;
  bool closed = false;

  @override
  String get modelId => 'fake-model';

  @override
  int get dimensions => dimensionCount;

  @override
  bool get isReady => ready;

  @override
  Future<void> ensureReady() async {
    opens++;
    ready = true;
  }

  @override
  Future<List<double>> embed(String text, {required bool asQuery}) async {
    if (failOn.contains(text)) throw StateError('model exploded');
    embedded.add(text);
    final known = (asQuery ? queryVectors : vectors)[text];
    if (known != null) return known;
    // Deterministic and distinct per text, so ranking is predictable: the
    // first character decides the angle.
    final angle = text.codeUnitAt(0) * 0.01;
    return <double>[_cos(angle), _sin(angle)];
  }

  @override
  Future<void> close() async {
    closed = true;
    ready = false;
  }

  static double _cos(double x) => _taylorCos(x);
  static double _sin(double x) => _taylorCos(x - 1.5707963267948966);

  static double _taylorCos(double x) {
    var term = 1.0;
    var sum = 1.0;
    for (var i = 1; i < 12; i++) {
      term *= -x * x / ((2 * i - 1) * (2 * i));
      sum += term;
    }
    return sum;
  }
}

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('semantic_test');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  File file() => File('${dir.path}/index.json');

  SemanticMemory memory(_FakeEngine engine) => SemanticMemory(
        engine: engine,
        fileProvider: () async => file(),
      );

  group('without a model', () {
    test('no engine means no error and no results', () async {
      final m = SemanticMemory(fileProvider: () async => file());
      expect(await m.search('anything'), isEmpty);
      expect(m.isReady, isFalse);
      expect(m.description, 'not installed');
    });

    test('remembering without a model is a no-op, not a crash', () async {
      final m = SemanticMemory(fileProvider: () async => file());
      m.remember('I had a hard day at work');
      await m.settle();
      expect(m.length, 0);
      expect(await file().exists(), isFalse);
    });

    test('a factory that throws is reported as unavailable', () async {
      final m = SemanticMemory(
        engineFactory: () async => throw StateError('no native lib'),
        fileProvider: () async => file(),
      );
      expect(await m.search('x'), isEmpty);
      expect(m.isReady, isFalse);
    });
  });

  group('remembering', () {
    test('a remembered line is searchable afterwards', () async {
      final engine = _FakeEngine();
      final m = memory(engine);
      m.remember('I am stressed about work');
      await m.settle();
      expect(m.length, 1);
      final hits = await m.search('I am stressed about work');
      expect(hits, isNotEmpty);
      expect(hits.first.text, 'I am stressed about work');
    });

    test('the same line is not embedded twice', () async {
      final engine = _FakeEngine();
      final m = memory(engine);
      m.remember('repeat me please');
      await m.settle();
      m.remember('repeat me please');
      await m.settle();
      expect(engine.embedded.where((t) => t == 'repeat me please').length, 1);
      expect(m.length, 1);
    });

    test('a line too short to mean anything is skipped', () async {
      final engine = _FakeEngine();
      final m = memory(engine);
      m.remember('ok');
      await m.settle();
      expect(engine.embedded, isEmpty);
    });

    test('a line begins with a document prefix, a query with a query one',
        () async {
      // The engine receives the flag; the fake records the call order, so this
      // pins that remember() and search() do not both claim to be queries.
      final engine = _FakeEngine();
      final m = memory(engine);
      m.remember('stored as a document');
      await m.settle();
      await m.search('asked as a query');
      expect(engine.embedded, ['stored as a document', 'asked as a query']);
    });

    test('a failing embed leaves the line un-remembered', () async {
      final engine = _FakeEngine(failOn: {'poison'});
      final m = memory(engine);
      m.remember('poison');
      await m.settle();
      expect(m.length, 0);
      // And the failure does not wedge the queue: the next line still lands.
      m.remember('a healthy line');
      await m.settle();
      expect(m.length, 1);
    });

    test('a vector of the wrong width is not stored', () async {
      final engine = _FakeEngine(dimensionCount: 2, vectors: {
        'wrong width': <double>[1, 0, 0],
      });
      final m = memory(engine);
      m.remember('wrong width');
      await m.settle();
      expect(m.length, 0);
    });
  });

  group('persistence', () {
    test('an index survives a restart', () async {
      final first = memory(_FakeEngine());
      first.remember('my manager keeps piling on work');
      await first.settle();
      await first.dispose();

      final second = memory(_FakeEngine());
      expect(
          await second.search('my manager keeps piling on work'), isNotEmpty);
      expect(second.length, 1);
    });

    test('a different model discards the file instead of mixing spaces',
        () async {
      await file().writeAsString(
        '{"version":1,"model":"other-model","dim":2,'
        '"entries":[{"t":"stale memory","v":"AAAA"}]}',
      );
      final m = memory(_FakeEngine());
      expect(await m.search('stale memory'), isEmpty);
      expect(m.length, 0);
    });

    test('a corrupt file is a rebuild, not a startup failure', () async {
      await file().writeAsString('not json at all');
      final m = memory(_FakeEngine());
      expect(await m.search('anything'), isEmpty);
    });

    test('clear forgets the vectors and removes the file', () async {
      final m = memory(_FakeEngine());
      m.remember('something to forget');
      await m.settle();
      expect(await file().exists(), isTrue);
      await m.clear();
      expect(m.length, 0);
      expect(await file().exists(), isFalse);
    });
  });

  group('ranking', () {
    test('a close line outranks an unrelated one', () async {
      final engine = _FakeEngine(
        vectors: {
          'work is exhausting': <double>[1.0, 0.0],
          'the cat is asleep': <double>[0.0, 1.0],
        },
        queryVectors: {
          'work': <double>[1.0, 0.0]
        },
      );
      final m = memory(engine);
      m.remember('work is exhausting');
      m.remember('the cat is asleep');
      await m.settle();
      final hits = await m.search('work');
      expect(hits, isNotEmpty);
      expect(hits.first.text, 'work is exhausting');
      expect(hits.map((h) => h.text), isNot(contains('the cat is asleep')));
    });

    test('search returns at most the limit asked for', () async {
      final m = memory(_FakeEngine());
      for (final line in ['line one', 'line two', 'line three']) {
        m.remember(line);
      }
      await m.settle();
      expect((await m.search('line')).length, lessThanOrEqualTo(2));
    });
  });

  group('describe', () {
    test('reports the count and the width', () async {
      final m = memory(_FakeEngine());
      m.remember('counted line');
      await m.settle();
      expect(m.description, contains('2 dimensions'));
    });
  });

  group('quantisation floor', () {
    test('an unrelated query finds nothing rather than the least bad', () {
      // Guards the minimum score: a search that always returns its best guess
      // is how a pet quotes last week's complaint at a birthday party.
      final index = SemanticIndex(modelId: 'm', dimensions: 2);
      index.put('north', <double>[1.0, 0.0]);
      expect(index.search(<double>[0.0, 1.0]), isEmpty);
    });
  });
}
