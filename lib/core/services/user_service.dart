import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// User profile and preference persistence via Firestore.
///
/// Extends [ChangeNotifier] so the Profile UI can reactively watch
/// language/voice changes via `context.watch<UserService>()`.
class UserService extends ChangeNotifier {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? _cachedLangCode;
  int _cachedRadar = 2;

  /// Two-letter language code used for Uly's voice and UI locale.
  ///
  /// Defaults to 'fr' until [loadUserLanguage] resolves from Firestore.
  String get preferredLanguage {
    final code = _cachedLangCode ?? 'fr';
    // Normalise locale strings like 'fr-FR' → 'fr'
    return code.split('-').first.split('_').first;
  }

  /// Discovery Radar level (1 = Précision, 2 = Équilibre, 3 = Curiosité).
  ///
  /// Defaults to 2 until [loadUserLanguage] (or a dedicated load) resolves.
  int get discoveryRadar => _cachedRadar;

  /// Persists the radar level to `users/{uid}.discovery_radar` and notifies
  /// listeners so the slider reflects the new value immediately.
  Future<void> updateDiscoveryRadar(int level) async {
    final ref = _profileRef;
    if (ref == null) {
      debugPrint('UserService: No authenticated user, cannot save radar');
      return;
    }
    try {
      await ref.set(
        {'discovery_radar': level},
        SetOptions(merge: true),
      );
      _cachedRadar = level;
      notifyListeners();
      debugPrint('UserService: Saved discovery_radar → $level');
    } catch (e) {
      debugPrint('UserService: Failed to save discovery_radar: $e');
    }
  }

  /// Returns the cached language code, or null if not yet loaded.
  String? get cachedLangCode => _cachedLangCode;

  /// Reference to the user's profile document.
  DocumentReference? get _profileRef {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;
    return _db.collection('users').doc(uid);
  }

  /// Loads the user's saved language preference from Firestore.
  ///
  /// Returns the locale code (e.g., 'fr-FR') or null if not set.
  /// Caches the result in memory for subsequent calls.
  Future<String?> loadUserLanguage() async {
    if (_cachedLangCode != null) return _cachedLangCode;

    final ref = _profileRef;
    if (ref == null) {
      debugPrint('UserService: No authenticated user');
      return null;
    }

    try {
      final doc = await ref.get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>?;
        _cachedLangCode = data?['preferredLanguage'] as String?;
        debugPrint('UserService: Loaded language → $_cachedLangCode');
      }
    } catch (e) {
      debugPrint('UserService: Failed to load language: $e');
    }

    return _cachedLangCode;
  }

  /// Saves the detected language preference to Firestore.
  ///
  /// Called once after the first successful STT exchange.
  /// Uses merge to avoid overwriting existing profile fields.
  Future<void> updateUserLanguage(String langCode) async {
    final ref = _profileRef;
    if (ref == null) {
      debugPrint('UserService: No authenticated user, cannot save language');
      return;
    }

    try {
      await ref.set({
        'preferredLanguage': langCode,
        'languageUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      _cachedLangCode = langCode;
      notifyListeners();
      debugPrint('UserService: Saved language → $langCode');
    } catch (e) {
      debugPrint('UserService: Failed to save language: $e');
    }
  }

  /// Sets the preferred language to [langCode] (e.g. 'fr' or 'en').
  ///
  /// Persists via [updateUserLanguage] and triggers a rebuild of any
  /// widget watching this service via `context.watch<UserService>()`.
  Future<void> setPreferredLanguage(String langCode) =>
      updateUserLanguage(langCode);

  /// Loads the user's saved voice gender preference from Firestore.
  ///
  /// Returns 'masculine' or 'feminine', or null if not set.
  Future<String?> loadUserVoice() async {
    final ref = _profileRef;
    if (ref == null) return null;

    try {
      final doc = await ref.get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>?;
        final voice = data?['voiceGender'] as String?;
        debugPrint('UserService: Loaded voice → $voice');
        return voice;
      }
    } catch (e) {
      debugPrint('UserService: Failed to load voice: $e');
    }
    return null;
  }

  /// Saves the selected voice gender to Firestore.
  ///
  /// Called after voice selection screen confirmation.
  Future<void> updateUserVoice(dynamic gender) async {
    final ref = _profileRef;
    if (ref == null) {
      debugPrint('UserService: No authenticated user, cannot save voice');
      return;
    }

    // Accept both VoiceGender enum and String
    final genderStr = gender.toString().contains('.')
        ? gender.toString().split('.').last
        : gender.toString();

    try {
      await ref.set({
        'voiceGender': genderStr,
        'voiceUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      debugPrint('UserService: Saved voice → $genderStr');
    } catch (e) {
      debugPrint('UserService: Failed to save voice: $e');
    }
  }

  /// Clears the cached language (e.g., on logout).
  void clearCache() {
    _cachedLangCode = null;
    notifyListeners();
  }
}
