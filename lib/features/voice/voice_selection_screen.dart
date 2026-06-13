import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../config/uly_constants.dart';
import '../../core/services/tts_service.dart';
import '../../core/services/user_service.dart';
import 'package:permission_handler/permission_handler.dart';
import '../onboarding/onboarding_screen.dart';

/// Écran de sélection de l'identité sonore d'Uly.
///
/// Permet à l'utilisateur de choisir entre la voix masculine ou féminine
/// avant de démarrer l'onboarding conversationnel.
class VoiceSelectionScreen extends StatefulWidget {
  const VoiceSelectionScreen({super.key});

  @override
  State<VoiceSelectionScreen> createState() => _VoiceSelectionScreenState();
}

class _VoiceSelectionScreenState extends State<VoiceSelectionScreen>
    with SingleTickerProviderStateMixin {
  final TtsService _tts = TtsService();
  final UserService _userService = UserService();

  VoiceGender? _selected;
  bool _isPreviewing = false;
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

    _initTts();
  }

  Future<void> _initTts() async {
    try {
      await _tts.initialize();
    } catch (e) {
      debugPrint('VoiceSelectionScreen: TTS init failed: $e');
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _tts.stop();
    _tts.dispose();
    super.dispose();
  }

  Future<void> _onCardTapped(VoiceGender gender) async {
    if (_isPreviewing || _isSaving) return;

    setState(() {
      _selected = gender;
      _isPreviewing = true;
    });

    _tts.setVoiceGender(gender);
    await _tts.previewVoice(gender, SupportedLanguage.fr);

    if (mounted) {
      setState(() => _isPreviewing = false);
    }
  }

  Future<void> _onConfirm() async {
    if (_selected == null || _isSaving) return;

    setState(() => _isSaving = true);

    await _userService.updateUserVoice(_selected!);

    // ── Explicit iOS permission request (blocking) ──
    // Must happen HERE so the system popup appears on this screen,
    // not during the onboarding voice loop.
    final Map<Permission, PermissionStatus> statuses;
    if (kIsWeb) {
      statuses = await [
        Permission.microphone,
      ].request();
    } else {
      statuses = await [
        Permission.microphone,
        Permission.speech,
      ].request();
    }

    final micGranted = statuses[Permission.microphone]?.isGranted == true &&
        (kIsWeb || statuses[Permission.speech]?.isGranted == true);

    debugPrint('🎙️ Permission mic: ${statuses[Permission.microphone]}');
    if (!kIsWeb) {
      debugPrint('🎙️ Permission speech: ${statuses[Permission.speech]}');
    }
    debugPrint('🎙️ micGranted: $micGranted');

    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OnboardingChatScreen(micGranted: micGranted),
      ),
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
                const SizedBox(height: 48),
                _buildVoiceCards(),
                const Spacer(flex: 3),
                _buildConfirmButton(),
                const SizedBox(height: 32),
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
        // Brand title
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
        // Subtitle
        Text(
          'Choisissez la voix d\'Uly',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.6),
            fontSize: 16,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildVoiceCards() {
    return Row(
      children: [
        Expanded(
          child: _VoiceCard(
            gender: VoiceGender.feminine,
            icon: Icons.spa_outlined,
            isSelected: _selected == VoiceGender.feminine,
            isPreviewing: _isPreviewing && _selected == VoiceGender.feminine,
            onTap: () => _onCardTapped(VoiceGender.feminine),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _VoiceCard(
            gender: VoiceGender.masculine,
            icon: Icons.diamond_outlined,
            isSelected: _selected == VoiceGender.masculine,
            isPreviewing: _isPreviewing && _selected == VoiceGender.masculine,
            onTap: () => _onCardTapped(VoiceGender.masculine),
          ),
        ),
      ],
    );
  }

  Widget _buildConfirmButton() {
    final isReady = _selected != null && !_isPreviewing && !_isSaving;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: isReady ? 1.0 : 0.3,
      child: SizedBox(
        width: double.infinity,
        height: 54,
        child: ElevatedButton(
          onPressed: isReady ? _onConfirm : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF6366F1),
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFF6366F1).withValues(alpha: 0.3),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            elevation: isReady ? 8 : 0,
            shadowColor: const Color(0xFF6366F1).withValues(alpha: 0.5),
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text(
                  'Continuer',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1,
                  ),
                ),
        ),
      ),
    );
  }
}

/// Carte de sélection de voix avec animation de glow.
class _VoiceCard extends StatelessWidget {
  final VoiceGender gender;
  final IconData icon;
  final bool isSelected;
  final bool isPreviewing;
  final VoidCallback onTap;

  const _VoiceCard({
    required this.gender,
    required this.icon,
    required this.isSelected,
    required this.isPreviewing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF6366F1).withValues(alpha: 0.12)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF6366F1)
                : Colors.white.withValues(alpha: 0.1),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.25),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [],
        ),
        child: Column(
          children: [
            // Icon with glow
            AnimatedContainer(
              duration: const Duration(milliseconds: 350),
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected
                    ? const Color(0xFF6366F1).withValues(alpha: 0.2)
                    : Colors.white.withValues(alpha: 0.06),
              ),
              child: isPreviewing
                  ? const Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF6366F1),
                        ),
                      ),
                    )
                  : Icon(
                      icon,
                      color: isSelected
                          ? const Color(0xFF6366F1)
                          : Colors.white.withValues(alpha: 0.5),
                      size: 28,
                    ),
            ),
            const SizedBox(height: 16),
            // Label
            Text(
              gender.displayNameFr,
              style: TextStyle(
                color: isSelected
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.6),
                fontSize: 16,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 6),
            // Subtitle (personality)
            Text(
              gender.subtitleFr,
              style: TextStyle(
                color: isSelected
                    ? const Color(0xFF6366F1).withValues(alpha: 0.8)
                    : Colors.white.withValues(alpha: 0.3),
                fontSize: 12,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
