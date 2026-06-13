import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../config/uly_constants.dart';

/// Service for fetching Uly's dynamic prompts from Firestore.
///
/// Features:
/// - In-memory caching to minimize Firestore reads
/// - Fallback to local constants if Firestore fails
/// - Language-aware prompt selection (FR/EN)
class PromptConfigService {
  static final PromptConfigService _instance = PromptConfigService._internal();
  factory PromptConfigService() => _instance;
  PromptConfigService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Cached prompt configuration.
  Map<String, dynamic>? _cachedConfig;

  /// Whether the cache is valid.
  bool get _isCacheValid => _cachedConfig != null;

  /// Firestore document path.
  static const String _configCollection = 'system_config';
  static const String _promptDocId = 'uly_onboarding_prompt';

  /// Fetches the full configuration from Firestore, with caching.
  Future<Map<String, dynamic>?> _fetchConfig({bool forceRefresh = false}) async {
    if (_isCacheValid && !forceRefresh) {
      return _cachedConfig;
    }

    try {
      final docSnapshot = await _firestore
          .collection(_configCollection)
          .doc(_promptDocId)
          .get();

      if (docSnapshot.exists && docSnapshot.data() != null) {
        _cachedConfig = docSnapshot.data();

        debugPrint('PromptConfigService: Config loaded from Firestore');
        return _cachedConfig;
      }

      debugPrint('PromptConfigService: Document not found, using fallback');
      return null;
    } catch (e) {
      debugPrint('PromptConfigService: Firestore error: $e, using fallback');
      return null;
    }
  }

  /// Returns the system prompt for the given language.
  ///
  /// Falls back to [systemPrompt] from uly_constants.dart if Firestore fails.
  Future<String> fetchUlyPrompt(SupportedLanguage language) async {
    final config = await _fetchConfig();

    if (config != null) {
      final systemPrompts = config['system_prompt'] as Map<String, dynamic>?;
      if (systemPrompts != null) {
        final prompt = systemPrompts[language.code] as String?;
        if (prompt != null && prompt.isNotEmpty) {
          return prompt;
        }
      }
    }

    // Fallback to local constant
    debugPrint('PromptConfigService: Using fallback systemPrompt');
    return systemPrompt;
  }

  /// Returns the greeting message for the given language.
  ///
  /// Falls back to [SupportedLanguage.greeting] from uly_constants.dart.
  Future<String> fetchUlyGreeting(SupportedLanguage language) async {
    final config = await _fetchConfig();

    if (config != null) {
      final greetings = config['greeting'] as Map<String, dynamic>?;
      if (greetings != null) {
        final greeting = greetings[language.code] as String?;
        if (greeting != null && greeting.isNotEmpty) {
          return greeting;
        }
      }
    }

    // Fallback to local constant
    debugPrint('PromptConfigService: Using fallback greeting');
    return language.greeting;
  }

  /// Clears the cached configuration.
  void clearCache() {
    _cachedConfig = null;
    debugPrint('PromptConfigService: Cache cleared');
  }

  /// Forces a refresh of the configuration from Firestore.
  Future<void> refreshConfig() async {
    await _fetchConfig(forceRefresh: true);
  }
}
