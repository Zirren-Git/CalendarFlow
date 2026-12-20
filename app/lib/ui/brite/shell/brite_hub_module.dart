import 'package:flutter/material.dart';

import '../theme/brite_theme.dart';

/// The modules the day hub is built from.
///
/// The enum is the identity of a module, so a screen names a module once here
/// and the customization stores its identifier. A module added later is one
/// value here and one `case` in [BriteHubModuleInfo].
enum BriteHubModule {
  /// Date, greeting and the ring of done work.
  overview,

  /// The tasks due today or still open.
  tasks,

  /// Today's events, one pastel block each.
  timeline,

  /// A place to type a note without leaving the hub.
  notes,

  /// What is coming, and who and where it is with.
  connections,
}

/// What a module is called and how it is drawn.
///
/// A screen reads the label and the accent through this record, so a module's
/// appearance is decided in one place and the day hub only decides which
/// modules it shows and in what order.
class BriteHubModuleInfo {
  const BriteHubModuleInfo({
    required this.title,
    required this.icon,
    required this.accent,
  });

  /// The module name the user reads.
  final String title;

  final IconData icon;

  /// The pastel wash behind the module's header.
  final Color accent;
}

/// The title and accent of every module.
///
/// A caller supplies the titles from its own localisation, so the hub needs no
/// translation of its own and a language added to the app covers the hub too.
Map<BriteHubModule, BriteHubModuleInfo> briteHubModuleInfo(
  Map<BriteHubModule, String> titles,
) => <BriteHubModule, BriteHubModuleInfo>{
  BriteHubModule.overview: BriteHubModuleInfo(
    title: titles[BriteHubModule.overview] ?? '',
    icon: Icons.today_outlined,
    accent: briteLavender,
  ),
  BriteHubModule.tasks: BriteHubModuleInfo(
    title: titles[BriteHubModule.tasks] ?? '',
    icon: Icons.check_box_outlined,
    accent: briteMint,
  ),
  BriteHubModule.timeline: BriteHubModuleInfo(
    title: titles[BriteHubModule.timeline] ?? '',
    icon: Icons.schedule_outlined,
    accent: briteSky,
  ),
  BriteHubModule.notes: BriteHubModuleInfo(
    title: titles[BriteHubModule.notes] ?? '',
    icon: Icons.sticky_note_2_outlined,
    accent: briteSand,
  ),
  BriteHubModule.connections: BriteHubModuleInfo(
    title: titles[BriteHubModule.connections] ?? '',
    icon: Icons.people_outline,
    accent: britePeach,
  ),
};

/// Which modules the hub shows, and in what order.
///
/// The customization stores an ordered list of visible modules and an ordered
/// list of hidden ones, which is enough for both the "Customize Hub" dialog and
/// for restoring the hub. A module that is neither visible nor hidden is not in
/// this customization at all and falls back to the default order.
class BriteHubCustomization {
  const BriteHubCustomization({
    this.visible = BriteHubCustomization.defaultVisible,
    this.hidden = const <BriteHubModule>[],
  });

  /// The modules the hub shows before the user changes anything.
  static const List<BriteHubModule> defaultVisible = <BriteHubModule>[
    BriteHubModule.overview,
    BriteHubModule.tasks,
    BriteHubModule.timeline,
    BriteHubModule.notes,
    BriteHubModule.connections,
  ];

  /// The modules the hub shows, in the order it shows them.
  ///
  /// Every module in [BriteHubModule] appears exactly once, so a saved list
  /// from an older build that did not know a newer module is still complete.
  final List<BriteHubModule> visible;

  /// The modules the user hid, in the order they were hidden.
  final List<BriteHubModule> hidden;

  /// Every module the hub knows, visible first and then hidden.
  List<BriteHubModule> get all => <BriteHubModule>[...visible, ...hidden];

  /// Whether the module is shown.
  bool isVisible(BriteHubModule module) => visible.contains(module);

  /// The default order, which is also the order the customization dialog
  /// starts from.
  factory BriteHubCustomization.defaultOrder() =>
      const BriteHubCustomization();

  /// Hides [module] and keeps the rest in place.
  BriteHubCustomization withHidden(BriteHubModule module) {
    if (!isVisible(module)) return this;
    return BriteHubCustomization(
      visible: visible.where((item) => item != module).toList(),
      hidden: <BriteHubModule>[...hidden, module],
    );
  }

  /// Shows [module] again, putting it at the end of the visible list.
  BriteHubCustomization withShown(BriteHubModule module) {
    if (isVisible(module)) return this;
    return BriteHubCustomization(
      visible: <BriteHubModule>[...visible, module],
      hidden: hidden.where((item) => item != module).toList(),
    );
  }

  /// Moves [module] to [index] among the visible modules.
  ///
  /// The index is clamped to the visible list, because a user cannot drag a
  /// module out of the hub they are looking at.
  BriteHubCustomization withReordered(BriteHubModule module, int index) {
    if (!isVisible(module)) return this;
    final moved = visible.where((item) => item != module).toList();
    final clamped = index.clamp(0, moved.length);
    moved.insert(clamped, module);
    return BriteHubCustomization(visible: moved, hidden: hidden);
  }

  /// Reads the customization from a stored list of identifiers.
  ///
  /// A stored list that names an unknown module is read as far as it goes and
  /// the rest is appended in the default order, so a saved customization never
  /// loses a module the app added later.
  factory BriteHubCustomization.fromNames(List<String> names) {
    final visibleParsed = <BriteHubModule>[];
    final hiddenParsed = <BriteHubModule>[];
    for (final name in names) {
      final hidden = name.startsWith(hiddenPrefix);
      final bare = hidden ? name.substring(hiddenPrefix.length) : name;
      final module = BriteHubModule.values.firstWhere(
        (item) => item.name == bare,
        orElse: () => BriteHubModule.overview,
      );
      if (module.name != bare) continue;
      final target = hidden ? hiddenParsed : visibleParsed;
      if (target.contains(module)) continue;
      target.add(module);
    }
    if (visibleParsed.isEmpty && hiddenParsed.isEmpty) {
      return const BriteHubCustomization();
    }
    // A module named both visible and hidden is read as hidden, because a
    // hidden mark is the stronger statement about a module.
    visibleParsed.removeWhere(hiddenParsed.contains);
    for (final module in BriteHubModule.values) {
      if (visibleParsed.contains(module) || hiddenParsed.contains(module)) {
        continue;
      }
      visibleParsed.add(module);
    }
    return BriteHubCustomization(
      visible: visibleParsed,
      hidden: hiddenParsed,
    );
  }

  /// The marker that marks a stored name as the name of a hidden module.
  ///
  /// The stored list is a plain `StringList`, so the mark travels inside the
  /// name. A name that does not start with it is the name of a visible
  /// module, which is what the lists older builds stored hold.
  static const String hiddenPrefix = '!';

  /// The stored form of the customization: the visible modules in order,
  /// then the hidden ones, each marked with [hiddenPrefix].
  ///
  /// The hidden modules travel in the same list because the store keeps one
  /// key, and an unmarked name would bring a hidden module back on the next
  /// read.
  List<String> get names => <String>[
    for (final module in visible) module.name,
    for (final module in hidden) '$hiddenPrefix${module.name}',
  ];

  @override
  bool operator ==(Object other) =>
      other is BriteHubCustomization &&
      _sameOrder(other.visible, visible) &&
      _sameOrder(other.hidden, hidden);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(visible),
    Object.hashAll(hidden),
  );

  static bool _sameOrder(List<BriteHubModule> left, List<BriteHubModule> right) {
    if (left.length != right.length) return false;
    for (var index = 0; index < left.length; index++) {
      if (left[index] != right[index]) return false;
    }
    return true;
  }
}