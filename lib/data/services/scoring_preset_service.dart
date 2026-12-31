import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../catalog/catalog_migrations.dart';
import '../models/scoring_preset.dart';
import 'scoring_preset_defaults.dart';

typedef ScoringPresetLoader = Future<String> Function();

/// Loads the data-driven `game_rules_custom` preset table from the
/// bundled asset, applies catalog migration overrides and merges the
/// user's own saved presets.
class ScoringPresetService {
  ScoringPresetService({ScoringPresetLoader? loader})
    : _loader =
          loader ??
          (() =>
              rootBundle.loadString('assets/database/game_rules_custom.json'));

  final ScoringPresetLoader _loader;
  List<ScoringPreset>? _cached;

  Future<List<ScoringPreset>> load({
    CatalogOverlay? overlay,
    List<ScoringPreset> userPresets = const [],
    bool force = false,
  }) async {
    if (force || _cached == null) {
      _cached = await _loadBase();
    }
    return mergePresets(_cached!, overlay: overlay, userPresets: userPresets);
  }

  Future<List<ScoringPreset>> _loadBase() async {
    try {
      final raw = await _loader();
      final decoded = jsonDecode(raw);
      if (decoded is! List) return defaultScoringPresets;
      final loaded = [
        for (final item in decoded)
          if (item is Map)
            ScoringPreset.fromJson(item.cast<String, dynamic>(), builtIn: true),
      ];
      return loaded.isEmpty ? defaultScoringPresets : loaded;
    } catch (_) {
      // Missing asset or malformed JSON: keep the synchronous fallback
      // table so presets never disappear from the setup screen.
      return defaultScoringPresets;
    }
  }

  /// Pure merge used by the service and by tests: base presets ->
  /// overlay upserts/deletes -> user presets (user wins on slug).
  static List<ScoringPreset> mergePresets(
    List<ScoringPreset> base, {
    CatalogOverlay? overlay,
    List<ScoringPreset> userPresets = const [],
  }) {
    final bySlug = <String, ScoringPreset>{};
    final order = <String>[];
    void put(ScoringPreset preset) {
      if (!bySlug.containsKey(preset.slug)) order.add(preset.slug);
      bySlug[preset.slug] = preset;
    }

    for (final preset in base) {
      put(preset);
    }
    if (overlay != null) {
      for (final slug in overlay.ruleDeletes) {
        bySlug.remove(slug);
        order.remove(slug);
      }
      for (final entry in overlay.ruleUpserts.entries) {
        try {
          put(ScoringPreset.fromJson(entry.value, builtIn: true));
        } catch (_) {
          // Invalid overlay payload is ignored, never crashes the UI.
        }
      }
    }
    for (final preset in userPresets) {
      put(preset);
    }
    return [
      for (final slug in order)
        if (bySlug[slug] != null) bySlug[slug]!,
    ];
  }
}
