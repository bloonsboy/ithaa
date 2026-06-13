import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class ThemeService extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.light;
  bool _disposed = false;

  ThemeMode get themeMode => _themeMode;

  ThemeService() {
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user == null) {
        return;
      }
      _loadThemeForUser(user.uid);
    });
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) {
      return;
    }
    _themeMode = mode;
    notifyListeners();
    await _saveThemeForCurrentUser(mode);
  }

  Future<void> _loadThemeForUser(String uid) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      final data = doc.data();
      final stored = data?['themeMode'] as String?;
      final resolved = _parseThemeMode(stored);
      if (resolved != null && resolved != _themeMode) {
        _themeMode = resolved;
        if (!_disposed) {
          notifyListeners();
        }
      }
    } catch (_) {
      // Ignore load errors; fallback to current theme.
    }
  }

  Future<void> _saveThemeForCurrentUser(ThemeMode mode) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return;
    }
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({'themeMode': _serializeThemeMode(mode)}, SetOptions(merge: true));
    } catch (_) {
      // Ignore save errors; UI state remains updated locally.
    }
  }

  String _serializeThemeMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.light:
        return 'light';
      case ThemeMode.system:
        return 'system';
    }
  }

  ThemeMode? _parseThemeMode(String? value) {
    switch (value) {
      case 'dark':
        return ThemeMode.dark;
      case 'light':
        return ThemeMode.light;
      case 'system':
        return ThemeMode.system;
      default:
        return null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
