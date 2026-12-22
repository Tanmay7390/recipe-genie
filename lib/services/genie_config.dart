// Model names and feature flags come from Firebase Remote Config so they can
// change without an app release — Gemini model names are retired over time.

import 'dart:async';

import 'package:firebase_ai/firebase_ai.dart' show ThinkingConfig, ThinkingLevel;
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

class GenieConfig {
  GenieConfig(this._rc, [this._overrides = const {}]);

  /// Fixed values, e.g. for benchmarks: `GenieConfig.fixed({'genie_model': '…'})`.
  GenieConfig.fixed(Map<String, String> overrides) : this(null, overrides);

  final FirebaseRemoteConfig? _rc;
  final Map<String, String> _overrides;

  static const defaults = <String, Object>{
    // Main model: recipe extraction from video, photo understanding.
    'genie_model': 'gemini-4-hydrogen',
    // Fast model: mood ideas and mid-cook chat (NF1: ≤ 5 s).
    'genie_fast_model': 'gemini-3.5-flash-lite',
    // Model used with Grounding with Google Maps for nearby places.
    'genie_places_model': 'gemini-4-hydrogen',
    // Optional dish-image model (needs the Blaze plan). Empty = off.
    'genie_image_model': '',
    // Thinking level per task: minimal, low, medium, high, or '' for the
    // model's default. gemini-4-hydrogen doesn't support "minimal".
    // Measured Dec 2026 (integration_test/perf_eval_test.dart and
    // places_model_eval_test.dart): recipes take 6-10 s at "low" or default,
    // and "low" thinks less. Maps search used Google Maps in 1 of 8 trials
    // at "low", 3 of 3 at "medium" (median 22 s) and 2 of 2 at default (37 s).
    'genie_thinking': 'low',
    'genie_fast_thinking': '',
    'genie_places_thinking': 'medium',
  };

  static Future<GenieConfig> load() async {
    try {
      final rc = FirebaseRemoteConfig.instance;
      await rc.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 8),
        minimumFetchInterval: kDebugMode ? const Duration(minutes: 5) : const Duration(hours: 6),
      ));
      await rc.setDefaults(defaults);
      // Don't block launch on the network: activate what we have and
      // refresh in the background.
      unawaited(rc.fetchAndActivate().catchError((Object e) {
        debugPrint('Remote Config fetch failed: $e');
        return false;
      }));
      return GenieConfig(rc);
    } catch (e) {
      debugPrint('Remote Config unavailable: $e');
      return GenieConfig(null);
    }
  }

  String _get(String key) {
    final v = _overrides[key] ?? _rc?.getString(key) ?? '';
    return v.isNotEmpty ? v : (defaults[key] as String);
  }

  ThinkingConfig? _thinking(String key) {
    final level = ThinkingLevel.values.asNameMap()[_get(key)];
    return level == null ? null : ThinkingConfig.withThinkingLevel(level);
  }

  String get model => _get('genie_model');
  String get fastModel => _get('genie_fast_model');
  String get placesModel => _get('genie_places_model');
  ThinkingConfig? get thinking => _thinking('genie_thinking');
  ThinkingConfig? get fastThinking => _thinking('genie_fast_thinking');
  ThinkingConfig? get placesThinking => _thinking('genie_places_thinking');
  String get imageModel => _overrides['genie_image_model'] ?? _rc?.getString('genie_image_model') ?? '';
  bool get imagesEnabled => imageModel.isNotEmpty;
}
