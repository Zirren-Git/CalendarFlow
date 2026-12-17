/// Keeps the user's hub customization between runs.
///
/// The customization is a preference and not a model, so it lives in
/// `SharedPreferences` under one key, beside the settings the app already
/// keeps. A read that fails falls back to the default order, because a hub that
/// shows the default modules is better than no hub.
library;

import 'package:shared_preferences/shared_preferences.dart';

import '../shell/brite_hub_module.dart';

/// Reads and writes the hub customization.
class BriteHubCustomizationStore {
  const BriteHubCustomizationStore(this.prefs);

  /// The key the stored list of modules is kept under.
  static const String key = 'briteHubCustomization';

  final SharedPreferences prefs;

  /// The customization the user saved, or the default order.
  BriteHubCustomization read() =>
      BriteHubCustomization.fromNames(prefs.getStringList(key) ?? const <String>[]);

  /// Writes [customization], and reports whether the write took.
  ///
  /// A failed write is reported rather than swallowed, because the caller
  /// tells the user the order was not kept instead of letting them find out
  /// the next time the app opens.
  Future<bool> write(BriteHubCustomization customization) async {
    try {
      return await prefs.setStringList(key, customization.names);
    } catch (_) {
      return false;
    }
  }
}
