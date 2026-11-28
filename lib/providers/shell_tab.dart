import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which destination of the app shell is on screen.
///
/// The shell keeps a tab alive after its first visit, which is what saves a
/// half-written message when the person walks to another tab. The cost is that
/// the app-lifecycle hooks never fire on a tab switch, so a screen that runs a
/// clock needs its own signal. The home screen is the only one that does: the
/// animal walks, asks to play and speaks its mind on a timer.
///
/// Kept in `providers/` rather than beside the shell so a feature can watch it
/// without importing the shell that builds it.
final shellTabProvider = StateProvider<int>((ref) => 0);
