import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/local_model_manager.dart';

/// `listInstalled` used to be a straight pass-through to the plugin registry,
/// which is metadata and not a filesystem. These tests pin the boundary the app
/// actually needs: a model is "installed" only when its bytes are on the phone.
void main() {
  late Directory tmp;
  late List<String> uninstalled;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('rafiq_models_');
    uninstalled = <String>[];
  });

  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  /// Builds a manager whose registry claims [ids] and whose paths resolve under
  /// [tmp], with only [present] actually written to disk.
  LocalModelManager managerWith({
    required List<String> ids,
    required Set<String> present,
    Map<String, String>? pathOverrides,
  }) {
    for (final id in present) {
      File('${tmp.path}${Platform.pathSeparator}$id').writeAsStringSync('x');
    }
    return LocalModelManager(
      resolvePath: (fileName) async {
        final override = pathOverrides?[fileName];
        if (override != null) return override;
        return '${tmp.path}${Platform.pathSeparator}$fileName';
      },
      listInstalledFn: () async => List<String>.from(ids),
      uninstallFn: (id) async => uninstalled.add(id),
    );
  }

  group('the registry is not the filesystem', () {
    test('a model whose bytes are gone is not installed', () async {
      final m = managerWith(
        ids: ['gone.litertlm', 'here.litertlm'],
        present: {'here.litertlm'},
      );

      expect(await m.listInstalled(), ['here.litertlm'],
          reason: 'the file behind "gone" does not exist');
    });

    test('every model present is reported, in registry order', () async {
      final m = managerWith(
        ids: ['a.litertlm', 'b.litertlm', 'c.litertlm'],
        present: {'a.litertlm', 'b.litertlm', 'c.litertlm'},
      );

      expect(
          await m.listInstalled(), ['a.litertlm', 'b.litertlm', 'c.litertlm']);
    });

    test('an empty registry is an empty list, not an error', () async {
      final m = managerWith(ids: <String>[], present: <String>{});
      expect(await m.listInstalled(), isEmpty);
    });

    test('a path that cannot be resolved counts as absent', () async {
      // The plugin throws for a namespaced companion that was never installed;
      // a throw must not be read as "present".
      final m = managerWith(
        ids: ['broken.litertlm'],
        present: <String>{},
        pathOverrides: <String, String>{},
      );
      final throwing = LocalModelManager(
        resolvePath: (fileName) async => throw StateError('no such model'),
        listInstalledFn: () async => ['broken.litertlm'],
        uninstallFn: (id) async {},
      );

      expect(await throwing.listInstalled(), isEmpty);
      expect(await m.isPresent('broken.litertlm'), isFalse);
    });
  });

  group('stale entries', () {
    test('staleEntries names exactly the entries with no bytes', () async {
      final m = managerWith(
        ids: ['ok.litertlm', 'gone.litertlm'],
        present: {'ok.litertlm'},
      );

      expect(await m.staleEntries(), ['gone.litertlm']);
    });

    test('pruneStale removes metadata only for the missing ones', () async {
      final m = managerWith(
        ids: ['ok.litertlm', 'gone.litertlm', 'also_gone.litertlm'],
        present: {'ok.litertlm'},
      );

      final pruned = await m.pruneStale();

      expect(pruned, ['gone.litertlm', 'also_gone.litertlm']);
      expect(uninstalled, ['gone.litertlm', 'also_gone.litertlm'],
          reason: 'the present model must never be uninstalled by a prune');
    });

    test('a prune that throws does not stop the rest', () async {
      // A stuck registry entry is exactly the case that must not take the
      // screen down with it.
      var calls = 0;
      final m = LocalModelManager(
        resolvePath: (f) async => '${tmp.path}${Platform.pathSeparator}$f',
        listInstalledFn: () async => ['a.litertlm', 'b.litertlm'],
        uninstallFn: (id) async {
          calls++;
          throw StateError('stuck');
        },
      );

      final pruned = await m.pruneStale();

      expect(pruned, ['a.litertlm', 'b.litertlm']);
      expect(calls, 2,
          reason: 'both were attempted despite the first throwing');
    });

    test('pruning a clean registry changes nothing', () async {
      final m = managerWith(
        ids: ['ok.litertlm'],
        present: {'ok.litertlm'},
      );

      expect(await m.pruneStale(), isEmpty);
      expect(uninstalled, isEmpty);
    });
  });
}
