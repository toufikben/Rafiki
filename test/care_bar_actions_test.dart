import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/home/care_bar.dart';

/// The grown-up row is the same widget with a different list, so what matters
/// is that the two lists stay honest: every id must be one the home screen's
/// `_perform` switch handles, and neither row may lose the animal's real needs.
void main() {
  Set<String> idsOf(List<CareAction> actions) =>
      actions.map((a) => a.id).toSet();

  test('the kids row still has all six care actions', () {
    expect(idsOf(kCareActions), {
      'feed',
      'drink',
      'play',
      'pet',
      'clean',
      'sleep',
    });
  });

  test('the adult row keeps food, water and sleep', () {
    final ids = idsOf(kAdultActions);
    expect(ids.contains('feed'), isTrue);
    expect(ids.contains('drink'), isTrue);
    expect(ids.contains('sleep'), isTrue);
  });

  test('the adult row opens the grown-up destinations', () {
    final ids = idsOf(kAdultActions);
    expect(ids.contains('documents'), isTrue);
    expect(ids.contains('diary'), isTrue);
    expect(ids.contains('focus'), isTrue);
  });

  test('the adult row does not silently keep the child-only buttons', () {
    final ids = idsOf(kAdultActions);
    expect(ids.contains('play'), isFalse);
    expect(ids.contains('pet'), isFalse);
    expect(ids.contains('clean'), isFalse);
  });

  test('both rows are six buttons, so the bar keeps its spacing', () {
    // Six fits a 360 dp phone at 46 dp per bubble plus labels. A seventh would
    // truncate the labels instead of failing loudly.
    expect(kCareActions.length, 6);
    expect(kAdultActions.length, 6);
  });

  test('no row repeats an id', () {
    for (final row in [kCareActions, kAdultActions]) {
      expect(idsOf(row).length, row.length);
    }
  });

  test('every adult id has a label branch', () {
    // The bar's `_label` falls through to sleep for unknown ids, which would
    // name a documents button "Sleep" rather than crash — much harder to spot.
    final known = {
      'feed',
      'drink',
      'play',
      'pet',
      'clean',
      'sleep',
      'documents',
      'diary',
      'focus',
    };
    for (final action in kAdultActions) {
      expect(known.contains(action.id), isTrue, reason: action.id);
    }
  });
}
