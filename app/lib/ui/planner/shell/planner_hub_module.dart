import 'package:flutter/material.dart';

import '../theme/planner_theme.dart';

/// The modules the day hub is built from.
///
/// The enum is the identity of a module, so a screen names a module once here
/// and the customization stores its identifier. A module added later is one
/// value here and one `case` in [PlannerHubModuleInfo].
enum PlannerHubModule {
  /// Date, greeting and the ring of done work.
  overview,

  /// The tasks due today or still open.
  tasks,

  /// Today's events, one pastel block each.
  timeline,

  /// Bars of how much work each day of the week holds.
  progress,

  /// A grid of squares, one per day, filled by how much was done.
  heatmap,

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
class PlannerHubModuleInfo {
  const PlannerHubModuleInfo({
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
Map<PlannerHubModule, PlannerHubModuleInfo> plannerHubModuleInfo(
  Map<PlannerHubModule, String> titles,
) => <PlannerHubModule, PlannerHubModuleInfo>{
  PlannerHubModule.overview: PlannerHubModuleInfo(
    title: titles[PlannerHubModule.overview] ?? '',
    icon: Icons.today_outlined,
    accent: plannerLavender,
  ),
  PlannerHubModule.tasks: PlannerHubModuleInfo(
    title: titles[PlannerHubModule.tasks] ?? '',
    icon: Icons.check_box_outlined,
    accent: plannerMint,
  ),
  PlannerHubModule.timeline: PlannerHubModuleInfo(
    title: titles[PlannerHubModule.timeline] ?? '',
    icon: Icons.schedule_outlined,
    accent: plannerSky,
  ),
  PlannerHubModule.progress: PlannerHubModuleInfo(
    title: titles[PlannerHubModule.progress] ?? '',
    icon: Icons.bar_chart,
    accent: plannerSky,
  ),
  PlannerHubModule.heatmap: PlannerHubModuleInfo(
    title: titles[PlannerHubModule.heatmap] ?? '',
    icon: Icons.grid_view,
    accent: plannerRose,
  ),
  PlannerHubModule.notes: PlannerHubModuleInfo(
    title: titles[PlannerHubModule.notes] ?? '',
    icon: Icons.sticky_note_2_outlined,
    accent: plannerSand,
  ),
  PlannerHubModule.connections: PlannerHubModuleInfo(
    title: titles[PlannerHubModule.connections] ?? '',
    icon: Icons.people_outline,
    accent: plannerPeach,
  ),
};

/// Which modules the hub shows, and in what order.
///
/// The customization stores an ordered list of visible modules and an ordered
/// list of hidden ones, which is enough for both the "Customize Hub" dialog and
/// for restoring the hub. A module that is neither visible nor hidden is not in
/// this customization at all and falls back to the default order.
/// How much room a module takes in the grid.
///
/// A normal module sits in one of the two columns on a wide screen; a wide
/// module takes the whole row, which is what the resize control changes.
enum PlannerHubModuleSize { normal, wide }

class PlannerHubCustomization {
  const PlannerHubCustomization({
    this.visible = PlannerHubCustomization.defaultVisible,
    this.hidden = const <PlannerHubModule>[],
    this.sizes = const <PlannerHubModule, PlannerHubModuleSize>{},
  });

  /// The modules the hub shows before the user changes anything.
  static const List<PlannerHubModule> defaultVisible = <PlannerHubModule>[
    PlannerHubModule.overview,
    PlannerHubModule.tasks,
    PlannerHubModule.timeline,
    PlannerHubModule.progress,
    PlannerHubModule.heatmap,
    PlannerHubModule.notes,
    PlannerHubModule.connections,
  ];

  /// The modules the hub shows, in the order it shows them.
  ///
  /// Every module in [PlannerHubModule] appears exactly once, so a saved list
  /// from an older build that did not know a newer module is still complete.
  final List<PlannerHubModule> visible;

  /// The modules the user hid, in the order they were hidden.
  final List<PlannerHubModule> hidden;

  /// How much room each module takes, for the ones the user resized.
  final Map<PlannerHubModule, PlannerHubModuleSize> sizes;

  /// The room [module] takes, or normal when nothing was stored.
  PlannerHubModuleSize sizeOf(PlannerHubModule module) =>
      sizes[module] ?? PlannerHubModuleSize.normal;

  /// Every module the hub knows, visible first and then hidden.
  List<PlannerHubModule> get all => <PlannerHubModule>[...visible, ...hidden];

  /// Whether the module is shown.
  bool isVisible(PlannerHubModule module) => visible.contains(module);

  /// The default order, which is also the order the customization dialog
  /// starts from.
  factory PlannerHubCustomization.defaultOrder() =>
      const PlannerHubCustomization();

  /// Hides [module] and keeps the rest in place.
  PlannerHubCustomization withHidden(PlannerHubModule module) {
    if (!isVisible(module)) return this;
    return PlannerHubCustomization(
      visible: visible.where((item) => item != module).toList(),
      hidden: <PlannerHubModule>[...hidden, module],
    );
  }

  /// Shows [module] again, putting it at the end of the visible list.
  PlannerHubCustomization withShown(PlannerHubModule module) {
    if (isVisible(module)) return this;
    return PlannerHubCustomization(
      visible: <PlannerHubModule>[...visible, module],
      hidden: hidden.where((item) => item != module).toList(),
    );
  }

  /// Resizes [module], keeping every other module as it was.
  PlannerHubCustomization withSize(PlannerHubModule module, PlannerHubModuleSize size) {
    final next = Map<PlannerHubModule, PlannerHubModuleSize>.of(sizes);
    if (size == PlannerHubModuleSize.normal) {
      next.remove(module);
    } else {
      next[module] = size;
    }
    return PlannerHubCustomization(
      visible: visible,
      hidden: hidden,
      sizes: next,
    );
  }

  /// Moves [module] to [index] among the visible modules.
  ///
  /// The index is clamped to the visible list, because a user cannot drag a
  /// module out of the hub they are looking at.
  PlannerHubCustomization withReordered(PlannerHubModule module, int index) {
    if (!isVisible(module)) return this;
    final moved = visible.where((item) => item != module).toList();
    final clamped = index.clamp(0, moved.length);
    moved.insert(clamped, module);
    return PlannerHubCustomization(visible: moved, hidden: hidden);
  }

  /// Reads the customization from a stored list of identifiers.
  ///
  /// A stored list that names an unknown module is read as far as it goes and
  /// the rest is appended in the default order, so a saved customization never
  /// loses a module the app added later.
  factory PlannerHubCustomization.fromNames(List<String> names) {
    final visibleParsed = <PlannerHubModule>[];
    final hiddenParsed = <PlannerHubModule>[];
    final sizesParsed = <PlannerHubModule, PlannerHubModuleSize>{};
    for (final name in names) {
      final hidden = name.startsWith(hiddenPrefix);
      var bare = hidden ? name.substring(hiddenPrefix.length) : name;
      PlannerHubModuleSize? size;
      final suffix = bare.indexOf(':');
      if (suffix > 0 && !hidden) {
        if (bare.substring(suffix + 1) == 'w') size = PlannerHubModuleSize.wide;
        bare = bare.substring(0, suffix);
      }
      final module = PlannerHubModule.values.firstWhere(
        (item) => item.name == bare,
        orElse: () => PlannerHubModule.overview,
      );
      if (module.name != bare) continue;
      if (size != null) sizesParsed[module] = size;
      final target = hidden ? hiddenParsed : visibleParsed;
      if (target.contains(module)) continue;
      target.add(module);
    }
    if (visibleParsed.isEmpty && hiddenParsed.isEmpty) {
      return const PlannerHubCustomization();
    }
    // A module named both visible and hidden is read as hidden, because a
    // hidden mark is the stronger statement about a module.
    visibleParsed.removeWhere(hiddenParsed.contains);
    for (final module in PlannerHubModule.values) {
      if (visibleParsed.contains(module) || hiddenParsed.contains(module)) {
        continue;
      }
      visibleParsed.add(module);
    }
    return PlannerHubCustomization(
      visible: visibleParsed,
      hidden: hiddenParsed,
      sizes: sizesParsed,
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
    for (final module in visible)
      module.name + (sizeOf(module) == PlannerHubModuleSize.wide ? ':w' : ''),
    for (final module in hidden) '$hiddenPrefix${module.name}',
  ];

  @override
  bool operator ==(Object other) =>
      other is PlannerHubCustomization &&
      _sameOrder(other.visible, visible) &&
      _sameOrder(other.hidden, hidden) &&
      _sameSizes(other.sizes, sizes);

  static bool _sameSizes(
    Map<PlannerHubModule, PlannerHubModuleSize> left,
    Map<PlannerHubModule, PlannerHubModuleSize> right,
  ) {
    if (left.length != right.length) return false;
    for (final entry in left.entries) {
      if (right[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(visible),
    Object.hashAll(hidden),
  );

  static bool _sameOrder(List<PlannerHubModule> left, List<PlannerHubModule> right) {
    if (left.length != right.length) return false;
    for (var index = 0; index < left.length; index++) {
      if (left[index] != right[index]) return false;
    }
    return true;
  }
}
