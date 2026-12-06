/// A cheap answer held ready while the pet's reply is still being generated.
///
/// ## Why speculative generation fits here
///
/// `O-05` is usually read as "generate two futures with the model and pick one",
/// which on a phone would double an already expensive inference. That is not
/// what the feature needs to do. The app already has a deterministic fallback
/// for every message — `ChatFallbackPolicy` writes it with the pet's real
/// state, in the right language, without a model. It is the thing shown when
/// generation fails, and until now it was thrown away whenever generation
/// succeeded.
///
/// The hedge is to compute that answer *once*, before the model is asked, and
/// keep it ready. If the model is slow, the app can show the hedge after a
/// short patience window instead of leaving a blank bubble. If the model
/// succeeds, the hedge is discarded and never seen. If it fails, the same
/// answer is used, so there is no second computation and no extra work.
///
/// ## Why it never predicts the model's words
///
/// A speculative continuation that guesses what the model will say and then
/// replaces it is visibly wrong: the child sees a sentence start, then change.
/// Every guess here is a complete answer the app would have been willing to
/// give on its own, and showing it is a decision, not a correction.
///
/// ## What it does not do
///
/// It does not call a model, hold two model sessions, tokenise anything, or
/// decide the wording. Those stay in `ChatFallbackPolicy`, where the language
/// and the pet's state already produce the answer.
library;

/// One prepared answer and the time it became available.
class Hedge {
  const Hedge(this.text, this.preparedAt);

  final String text;
  final DateTime preparedAt;
}

/// Prepares and holds the local answer for one turn.
///
/// Not a cache across turns: a greeting to a fed pet and the same words to a
/// hungry pet have different answers, so a hedge that survives the turn would
/// be about the wrong animal.
class SpeculativeReply {
  SpeculativeReply({
    this.patience = const Duration(milliseconds: 900),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// How long to let the model try before showing the prepared answer.
  ///
  /// This is the default for a phone with no model (the fallback is already
  /// synchronous there, so it is rarely reached). A real brain overrides it
  /// per turn through [begin]: the 900 ms window was shorter than the first
  /// model load on the device it was measured on, so the hedge cancelled
  /// generations the model was still writing and every answer looked like the
  /// canned line. Waiting is visible as the typing bubble; cancelling a real
  /// answer is not.
  final Duration patience;

  /// The clock, injectable so a test can advance time without sleeping.
  final DateTime Function() _now;

  Hedge? _hedge;
  DateTime? _turnStarted;
  bool _shown = false;
  Duration? _turnPatience;

  /// The window in force for the current turn.
  Duration get effectivePatience => _turnPatience ?? patience;

  /// The prepared answer, if any. Null when no hedge was requested.
  String? get text => _hedge?.text;

  /// True once [maybeShow] has released the hedge for this turn.
  bool get wasShown => _shown;

  /// Starts a new turn and computes its hedge from [produce].
  ///
  /// [produce] is called at most once per turn and never again when the model
  /// succeeds, which is the whole saving. It is a function rather than a string
  /// so the caller does not pay for the fallback on messages the fast path or
  /// the intent gate already answered.
  ///
  /// [patience] overrides the constructor default for this turn only. A real
  /// brain passes a window long enough to cover its first load; the default
  /// stays short for the no-model case.
  void begin(String Function() produce, {Duration? patience}) {
    final started = _now();
    _turnStarted = started;
    _turnPatience = patience;
    _shown = false;
    _hedge = Hedge(produce(), started);
  }

  /// Clears the hedge for a new turn without recomputing it.
  void clear() {
    _hedge = null;
    _turnStarted = null;
    _turnPatience = null;
    _shown = false;
  }

  /// Returns the prepared answer when the model has been quiet too long.
  ///
  /// The returned string is the complete fallback, not the beginning of a
  /// generated sentence, so there is nothing to replace later: the caller must
  /// stop the model turn before showing it. Returns null once per turn, because
  /// showing the same hedge twice would look like a stuck UI.
  String? maybeShow(DateTime now) {
    if (_hedge == null || _shown || _turnStarted == null) return null;
    if (now.difference(_turnStarted!) < effectivePatience) return null;
    _shown = true;
    return _hedge!.text;
  }

  /// The prepared answer for a failed turn, even when the patience window has
  /// not elapsed. This is the failure path the fallback always had; the hedge
  /// just makes it free.
  String? takeForFailure() {
    // If the hedge was already shown after the patience window, reusing it on
    // a later failure would repeat the same sentence on screen.
    if (_shown) {
      _hedge = null;
      return null;
    }
    final hedge = _hedge;
    _hedge = null;
    _shown = true;
    return hedge?.text;
  }
}
