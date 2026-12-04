/// The one place the free/premium split is written down as numbers.
///
/// Every limit below is a *quantity* of something the free app already has, not
/// access to something new. That is deliberate: an app whose paid tier removes
/// a feature the user already had becomes worse the moment they pay, and people
/// notice. A limit on how many, how far back, or how many at once is a limit the
/// user can still feel the shape of the product through.
///
/// Nothing here gates:
///
/// - Kids mode, in any part. A pet that refuses to play because a parent did not
///   pay is not a product decision, it is a small cruelty.
/// - Crisis handling, calm space, health reminders, the weekly report, the legal
///   pages. Safety and disclosures are never a purchase.
/// - The chat itself, its memory, or its recall. That is the app.
/// - Voice. The natural voice is the product, not an upgrade.
/// - Letters or the diary: both are already unlimited and stay that way. Selling
///   the shelf a person keeps their own words on would be the worst version of
///   this tier, and the numbers below deliberately do not do it.
///
/// `PurchaseService.hasAccess` (premium **or** trial) is the only thing that
/// should be passed to any `unlockedFor` / `reached` call. Passing the
/// store-only `isPremium` would lock the trial out of what the trial promises.
class PremiumLimits {
  PremiumLimits._();

  /// P-01. Free keeps the species chosen at first launch; AnimAi+ may add more.
  ///
  /// One, not zero: the free app is a complete experience with one animal, and
  /// a second animal is a companion for the one you have, not a fix for a
  /// missing one.
  static const int freeCompanions = 1;

  /// P-02. The downloaded brain. On/off rather than counted: the free app answers
  /// from the phone, and the tier adds the model that answers better.
  static const bool brainIsPremium = true;

  /// P-03. The wardrobe counts *items*, not categories. Reading it from the real
  /// tables in `wardrobe_screen.dart` rather than restating a number here keeps
  /// the paywall and the closet from disagreeing after the next item is added.
  ///
  /// Free: hats `none`, `party`, `flower`, `cap`; neckwear all four; glasses
  /// `none` and `round`; beds `none`, `cushion`, `plaid`, `heart`, `donut`;
  /// collars the first five. Everything marked `premium: true` is AnimAi+.
  static const int freeWardrobeItems = 4 + 4 + 2 + 5 + 5;

  /// How many wardrobe items AnimAi+ adds, for the paywall line. Derived from
  /// the same tables: 1 crown, 1 sunglasses, 4 beds, 1 collar.
  static const int premiumWardrobeItems = 1 + 1 + 4 + 1;

  /// P-04 and P-05 are **not** shipped as limits. Letters and the diary are
  /// unlimited for everyone. They stay in this file as named zeroes so the next
  /// person reading it knows the absence was a decision, not an oversight.
  static const int? freeOpenLetters = null;
  static const int? freeHistoryDays = null;

  /// Whether [used] fits inside [free] for a non-paying user.
  ///
  /// Written as a function so a screen cannot get the comparison backwards, and
  /// so the test reads the same expression the app does.
  static bool fits(int used, int free, {required bool unlocked}) =>
      unlocked || used < free;
}

/// One gate, described once, so a screen cannot disagree with the paywall about
/// what a limit is.
class PremiumLimit {
  const PremiumLimit({
    required this.free,
    required this.label,
  });

  /// How much a free user gets. Zero means the thing is not in the free app at
  /// all, which is why nothing uses zero today.
  final int free;

  /// Short sentence naming the limit, used by the sheet and by tests.
  final String label;

  bool unlockedFor({required bool hasAccess}) => hasAccess;

  /// True when a free user at [used] has reached the limit.
  bool reached(int used, {required bool hasAccess}) =>
      !hasAccess && used >= free;
}
