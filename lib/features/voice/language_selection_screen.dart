import 'package:flutter/material.dart';

import '../../config/uly_constants.dart';
import '../../core/services/user_service.dart';
import 'voice_selection_screen.dart';

/// Écran de sélection de la langue, affiché avant le choix de voix.
///
/// Propose Français et English. Sauvegarde la préférence dans Firestore
/// puis navigue vers [VoiceSelectionScreen].
class LanguageSelectionScreen extends StatefulWidget {
  const LanguageSelectionScreen({super.key});

  @override
  State<LanguageSelectionScreen> createState() =>
      _LanguageSelectionScreenState();
}

class _LanguageSelectionScreenState extends State<LanguageSelectionScreen>
    with SingleTickerProviderStateMixin {
  final UserService _userService = UserService();
  bool _isSaving = false;

  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _onLanguageSelected(SupportedLanguage language) async {
    if (_isSaving) return;

    setState(() => _isSaving = true);

    await _userService.updateUserLanguage(
      language == SupportedLanguage.fr ? 'fr' : 'en',
    );

    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const VoiceSelectionScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              children: [
                const Spacer(flex: 2),
                _buildHeader(),
                const SizedBox(height: 56),
                _buildLanguageButtons(),
                const Spacer(flex: 3),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        const Text(
          'Itha',
          style: TextStyle(
            color: Colors.white,
            fontSize: 42,
            fontWeight: FontWeight.w300,
            letterSpacing: 6,
          ),
        ),
        const SizedBox(height: 32),
        Text(
          'Choisissez votre langue',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.6),
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Choose your language',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.35),
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildLanguageButtons() {
    return Row(
      children: [
        Expanded(
          child: _LanguageCard(
            label: 'Français',
            flag: '🇫🇷',
            isLoading: _isSaving,
            onTap: () => _onLanguageSelected(SupportedLanguage.fr),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _LanguageCard(
            label: 'English',
            flag: '🇬🇧',
            isLoading: _isSaving,
            onTap: () => _onLanguageSelected(SupportedLanguage.en),
          ),
        ),
      ],
    );
  }
}

/// Grande carte de sélection de langue.
class _LanguageCard extends StatelessWidget {
  final String label;
  final String flag;
  final bool isLoading;
  final VoidCallback onTap;

  const _LanguageCard({
    required this.label,
    required this.flag,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.1),
          ),
        ),
        child: Column(
          children: [
            Text(
              flag,
              style: const TextStyle(fontSize: 48),
            ),
            const SizedBox(height: 16),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w500,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
