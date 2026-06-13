import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Secure environment variable loader with platform-aware API key selection.
///
/// Why: API keys must never be hardcoded. This loads from .env
/// (excluded from git via .gitignore) at app startup.
/// The [activeApiKey] getter resolves the correct key for the current platform.
class EnvService {
  EnvService._();

  static final Map<String, String> _values = {};
  static bool _isInitialized = false;

  /// .env key names per platform.
  static const _keyWeb = 'GOOGLE_CLOUD_API_KEY_WEB';
  static const _keyIos = 'GOOGLE_CLOUD_API_KEY_IOS';
  static const _keyAndroid = 'GOOGLE_CLOUD_API_KEY_ANDROID';

  /// Loads environment variables from the .env asset file.
  ///
  /// Call this once in main() before using [get] or [activeApiKey].
  static Future<void> load() async {
    if (_isInitialized) return;

    try {
      final content = await rootBundle.loadString('.env');
      for (final line in content.split('\n')) {
        final trimmed = line.trim();
        // Skip comments and empty lines
        if (trimmed.isEmpty || trimmed.startsWith('#')) continue;

        final separatorIndex = trimmed.indexOf('=');
        if (separatorIndex == -1) continue;

        final key = trimmed.substring(0, separatorIndex).trim();
        final value = trimmed
            .substring(separatorIndex + 1)
            .trim()
            .replaceAll(RegExp(r'^["\x27]|["\x27]$'), ''); // Strip quotes

        _values[key] = value;
      }

      _isInitialized = true;
      debugPrint('EnvService: Loaded ${_values.length} variables');
    } catch (e) {
      debugPrint('EnvService: Failed to load .env: $e');
      rethrow;
    }
  }

  /// Returns the Google Cloud API key for the current platform.
  ///
  /// Resolution order:
  /// 1. Web → GOOGLE_CLOUD_API_KEY_WEB
  /// 2. iOS → GOOGLE_CLOUD_API_KEY_IOS
  /// 3. Android → GOOGLE_CLOUD_API_KEY_ANDROID
  ///
  /// Throws [StateError] if the key for the detected platform is missing.
  static String get activeApiKey {
    _ensureInitialized();

    final String platformKey;
    final String platformName;

    if (kIsWeb) {
      platformKey = _keyWeb;
      platformName = 'Web';
    } else if (Platform.isIOS) {
      platformKey = _keyIos;
      platformName = 'iOS';
    } else if (Platform.isAndroid) {
      platformKey = _keyAndroid;
      platformName = 'Android';
    } else {
      throw StateError(
        'EnvService: Unsupported platform. '
        'Only Web, iOS, and Android are supported.',
      );
    }

    final value = _values[platformKey];
    if (value == null || value.isEmpty) {
      throw StateError(
        'EnvService: Missing API key for $platformName. '
        'Add $platformKey to your .env file.',
      );
    }

    debugPrint('EnvService: Using $platformName API key ($platformKey)');
    return value;
  }

  /// Retrieves an environment variable by key.
  ///
  /// Throws [StateError] if not initialized or key not found.
  static String get(String key) {
    _ensureInitialized();
    final value = _values[key];
    if (value == null) {
      throw StateError('EnvService: Key "$key" not found in .env');
    }
    return value;
  }

  /// Retrieves an environment variable, returning null if not found.
  static String? getOrNull(String key) {
    if (!_isInitialized) return null;
    return _values[key];
  }

  static void _ensureInitialized() {
    if (!_isInitialized) {
      throw StateError('EnvService not initialized. Call EnvService.load() first.');
    }
  }
}
