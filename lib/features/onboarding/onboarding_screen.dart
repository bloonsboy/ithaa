import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_theme.dart';

import '../../config/uly_constants.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/vertex_ai_service.dart';
import '../../core/services/tts_service.dart';
import '../../core/services/stt_service.dart';
import '../../core/services/user_service.dart';
import '../../core/services/time_architect_service.dart';
import '../../core/services/calendar_writer_service.dart';
import '../home/main_layout.dart';

enum _VoicePhase {
  /// Initial state / waiting for services.
  idle,

  /// Uly is speaking via TTS.
  speaking,

  /// Mic is open, listening for user speech.
  listening,

  /// User speech captured, sending to LLM.
  thinking,
}

class OnboardingChatScreen extends StatefulWidget {
  final bool micGranted;

  const OnboardingChatScreen({super.key, this.micGranted = true});

  @override
  State<OnboardingChatScreen> createState() => _OnboardingChatScreenState();
}

class _OnboardingChatScreenState extends State<OnboardingChatScreen>
    with TickerProviderStateMixin {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();

  final TtsService _tts = TtsService();
  final SttService _stt = SttService();
  final UserService _userService = UserService();

  bool _isInitialized = false;
  bool _isInitializing = false;
  bool _isVoiceMode = true;
  bool _architectTriggered = false;
  bool _isArchitectLoading = false;
  bool _completionDialogShown = false;
  bool _voiceLoopActive = false;
  _VoicePhase _phase = _VoicePhase.idle;
  SupportedLanguage _language = SupportedLanguage.fr;


  late final AnimationController _orbPulse;
  late final AnimationController _orbRotation;
  late final Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();

    // Default to text mode if mic was denied
    _isVoiceMode = widget.micGranted;

    _orbPulse = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.15).animate(
      CurvedAnimation(parent: _orbPulse, curve: Curves.easeInOut),
    );

    _orbRotation = AnimationController(
      duration: const Duration(milliseconds: 3000),
      vsync: this,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final authService = context.read<AuthService>();
      if (authService.isOnboarded) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const MainLayout()),
        );
        return;
      }

      final service = context.read<VertexAIService>();
      if (service.messages.isNotEmpty) {
        setState(() => _isInitialized = true);
        return;
      }

      if (!_isInitialized && !_isInitializing) {
        _initializeAndStartLoop();
      }
    });
  }

  @override
  void dispose() {
    _voiceLoopActive = false;
    _stt.cancel();
    _tts.stop();
    _tts.dispose();
    _stt.dispose();
    _orbPulse.dispose();
    _orbRotation.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _initializeAndStartLoop() async {
    if (_isInitialized || _isInitializing) return;
    _isInitializing = true;

    try {
      final savedLang = await _userService.loadUserLanguage();
      _language = (savedLang?.startsWith('en') == true)
          ? SupportedLanguage.en
          : SupportedLanguage.fr;

      if (!mounted) return;

      final service = context.read<VertexAIService>();
      await service.initialize(_language);

      await _tts.initialize();

      // Load the user's saved voice gender and apply it
      final savedVoice = await _userService.loadUserVoice();
      if (savedVoice == 'feminine') {
        _tts.setVoiceGender(VoiceGender.feminine);
      } else {
        _tts.setVoiceGender(VoiceGender.masculine);
      }
      debugPrint('🎙️ TTS voice set to: ${_tts.selectedGender}');
      if (widget.micGranted) {
        await _stt.initialize();
      }

      if (!mounted) return;
      setState(() => _isInitialized = true);

      // 4. Start the hands-free voice loop (only if mic was granted)
      if (_isVoiceMode) {
        _startVoiceLoop();
      }
    } catch (e) {
      debugPrint('Onboarding init error: $e');
      if (mounted) setState(() => _isInitialized = true);
    } finally {
      _isInitializing = false;
    }
  }

  // ═══════════════════════════════════════════════════════════
  // HANDS-FREE VOICE LOOP
  // ═══════════════════════════════════════════════════════════

  /// Starts the continuous voice loop: Speak → Listen → Think → repeat.
  void _startVoiceLoop() {
    if (_voiceLoopActive) return;
    _voiceLoopActive = true;

    // Speak the first Uly message (intro)
    final service = context.read<VertexAIService>();
    if (service.messages.isNotEmpty) {
      final firstUly = service.messages
          .where((m) => !m.isUser)
          .firstOrNull;
      if (firstUly != null) {
        _speakAndListen(firstUly.text);
      }
    }
  }

  /// Speaks text via TTS, then opens mic when done.
  ///
  /// Half-duplex: cancels any active STT session before speaking,
  /// then waits 500 ms after TTS finishes to let iOS release the
  /// AVAudioSession before re-capturing it for recording.
  Future<void> _speakAndListen(String text) async {
    if (!mounted || !_voiceLoopActive) return;

    // Half-duplex: kill any lingering STT session before TTS starts
    await _stt.cancel();

    debugPrint('🎙️ PHASE → SPEAKING (${text.substring(0, text.length.clamp(0, 50))}...)');

    // Clean JSON blocks from the text before speaking
    final cleanText = _cleanForTts(text);

    // ── Phase: SPEAKING ──
    setState(() {
      _phase = _VoicePhase.speaking;
    });
    _orbPulse.duration = const Duration(milliseconds: 1400);
    if (cleanText.isNotEmpty) {
      debugPrint('🎙️ TTS: Sending ${cleanText.length} chars to speakFull...');
      await _tts.speakFull(cleanText, _language);
      debugPrint('🎙️ TTS: speakFull completed');
    } else {
      debugPrint('🎙️ TTS: cleanText was empty, skipping');
    }

    // Grace delay: let iOS release AVAudioSession before STT captures it
    await Future.delayed(const Duration(milliseconds: 500));
    debugPrint('🎙️ Grace delay elapsed (500 ms)');

    if (!mounted || !_voiceLoopActive) return;

    // ── Phase: LISTENING ──
    debugPrint('🎙️ PHASE → LISTENING (opening mic)');
    _openMic();
  }

  /// Opens the microphone for continuous hands-free listening.
  ///
  /// Half-duplex guard: refuses to open the mic if TTS is still playing
  /// to prevent AVAudioSession conflicts on iOS.
  Future<void> _openMic() async {
    if (!mounted || !_voiceLoopActive || !_isVoiceMode) return;

    // Half-duplex guard: never open mic while TTS is active
    if (_tts.isSpeaking) {
      debugPrint('🎙️ GUARD: TTS still playing, aborting mic open');
      return;
    }

    debugPrint('🎙️ PHASE → LISTENING (mic opening...)');
    setState(() => _phase = _VoicePhase.listening);
    _orbPulse.duration = const Duration(milliseconds: 1200);

    final localeId = _language == SupportedLanguage.en ? 'en-US' : 'fr-FR';
    debugPrint('🎙️ STT: listenContinuous locale=$localeId');

    final result = await _stt.listenContinuous(
      localeId: localeId,
      pauseFor: const Duration(milliseconds: 3500),
    );

    debugPrint('🎙️ STT result: ${result?.text ?? "NULL"} (confidence: ${result?.confidence ?? 0})');

    if (!mounted || !_voiceLoopActive) return;

    if (result != null && result.text.trim().isNotEmpty) {
      debugPrint('🎙️ PHASE → THINKING (user said: ${result.text})');
      await _processUserSpeech(result.text);
    } else if (_stt.manuallyCancelled) {
      // Manual cancel (e.g., phase transition) — don't retry
      debugPrint('🎙️ STT was manually cancelled, not retrying');
    } else if (_stt.errorMessage != null &&
               _stt.errorMessage!.contains('error_listen_failed')) {
      // Critical error — go IDLE, user can tap orb to restart
      debugPrint('🎙️ STT CRITICAL ERROR: ${_stt.errorMessage} — stopping voice loop');
      setState(() => _phase = _VoicePhase.idle);
    } else {
      // Empty/null result (error_no_match, silence) — speak retry + re-listen
      debugPrint('🎙️ No speech detected, prompting retry');
      if (_isVoiceMode && _voiceLoopActive) {
        final retryMsg = _language == SupportedLanguage.fr
            ? "Je n'ai pas bien compris, peux-tu répéter ?"
            : "I didn't catch that, could you repeat?";
        await _speakAndListen(retryMsg);
      }
    }
  }

  /// Sends user speech to LLM, gets response, then speaks it.
  ///
  /// Half-duplex: cancels active STT before transitioning to THINKING.
  Future<void> _processUserSpeech(String text) async {
    if (!mounted) return;

    // Capture reference before async gap
    final service = context.read<VertexAIService>();

    // Half-duplex: kill STT so iOS releases the mic AVAudioSession
    await _stt.cancel();

    debugPrint('🎙️ PHASE → THINKING');
    setState(() => _phase = _VoicePhase.thinking);
    _orbRotation.repeat();
    _orbPulse.duration = const Duration(milliseconds: 2000);

    debugPrint('🎙️ LLM: sending message...');
    try {
      await service.sendMessage(text);
    } catch (e) {
      // Never crash the voice loop — log and continue
      debugPrint('🎙️ LLM ERROR (non-fatal): $e');
    }
    debugPrint('🎙️ LLM: response received');

    if (!mounted) return;
    _orbRotation.stop();
    _orbRotation.reset();

    // Check completion triggers
    if (service.isProfileComplete && !_architectTriggered && !_completionDialogShown) {
      _completionDialogShown = true;
      await context.read<AuthService>().refreshOnboardingStatus();
      if (!mounted) return;
      _showCompletionDialog();
    }
    _checkForArchitectTrigger(service);

    // Get last Uly response and speak it → loop
    final lastUly = service.messages.isNotEmpty && !service.messages.last.isUser
        ? service.messages.last.text
        : null;

    if (lastUly != null && _voiceLoopActive) {
      await _speakAndListen(lastUly);
    } else if (_voiceLoopActive && _isVoiceMode) {
      _openMic();
    }
  }

  /// Cleans text for TTS (removes JSON blocks, markdown).
  String _cleanForTts(String text) {
    return text
        .replaceAll(RegExp(r'```json[\s\S]*?```'), '')
        .replaceAll(RegExp(r'```[\s\S]*?```'), '')
        .replaceAll(RegExp(r'\*\*'), '')
        .trim();
  }

  // ═══════════════════════════════════════════════════════════
  // TEXT MODE (Chat fallback)
  // ═══════════════════════════════════════════════════════════

  void _toggleMode() {
    setState(() => _isVoiceMode = !_isVoiceMode);
    if (_isVoiceMode) {
      // Returning to voice mode → force-restart loop
      // (even if it crashed and _voiceLoopActive is false)
      if (!_voiceLoopActive) {
        _startVoiceLoop();
      } else if (_phase == _VoicePhase.idle) {
        _openMic();
      }
    } else {
      // Switching to text mode → stop mic
      _voiceLoopActive = false;
      _stt.cancel();
    }
  }

  Future<void> _sendTextMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    _messageController.clear();
    await _processUserSpeech(text);
  }

  // ═══════════════════════════════════════════════════════════
  // COMPLETION & ARCHITECT TRIGGERS (kept from original)
  // ═══════════════════════════════════════════════════════════

  void _checkForArchitectTrigger(VertexAIService service) {
    if (_architectTriggered || _isArchitectLoading) return;
    final messages = service.messages;
    if (messages.isEmpty) return;
    final lastMessage = messages.last;
    if (lastMessage.isUser) return;
    if (lastMessage.text.contains("Ton voyage est prêt, levons l'ancre") ||
        lastMessage.text.contains("Ta carte de navigation est tracée") ||
        lastMessage.text.contains("Les voiles sont hissées, place à l'action")) {
      _architectTriggered = true;
      _voiceLoopActive = false;
      _stt.cancel();
      _tts.stop();
      _activateTimeArchitect();
    }
  }

  void _showCompletionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Color(0xFF22C55E), size: 28),
            SizedBox(width: 12),
            Text('Profil complété', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: const Text(
          'Tes 3 piliers ont été enregistrés. Tu es prêt à commencer ton voyage avec Uly.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const MainLayout()),
              );
            },
            child: const Text('Continuer'),
          ),
        ],
      ),
    );
  }

  Future<void> _activateTimeArchitect() async {
    setState(() => _isArchitectLoading = true);
    try {
      final vertexService = context.read<VertexAIService>();
      final conversationHistory = vertexService.messages
          .map((m) => "${m.isUser ? 'User' : 'Uly'}: ${m.text}")
          .join("\n");

      final service = TimeArchitectService();
      final blueprintToSend = conversationHistory.isEmpty
          ? "L'utilisateur veut optimiser sa semaine."
          : conversationHistory;

      final missionId = await service.requestSchedule(blueprint: blueprintToSend);

      service.listenToMission(missionId).listen((snapshot) async {
        final data = snapshot.data() as Map<String, dynamic>?;
        if (data != null && data['status'] == 'COMPLETED') {
          debugPrint('✅ TimeArchitect: Mission COMPLETED');
          final plan = data['result'] as Map<String, dynamic>? ?? {};
          final actions = plan['actions'] as List<dynamic>? ?? [];
          final calendarWriter = CalendarWriterService();
          await calendarWriter.applyPlanToCalendar(plan);
          if (mounted) {
            final blueprintActions = plan['scheduling_blueprints'] as List<dynamic>? ?? [];
            final eventsCreated = blueprintActions.isNotEmpty ? blueprintActions.length : actions.length;
            vertexService.addSystemMessage(
              "Parfait ! J'ai ajouté $eventsCreated événements à ton calendrier. "
              "Tu peux les retrouver dans Google Agenda. 🎯",
            );
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const MainLayout()),
            );
          }
        } else if (data != null && data['status'] == 'ERROR') {
          final errorMsg = data['message'] as String? ?? "Une erreur s'est produite.";
          vertexService.addSystemMessage(errorMsg);
        }
      });
    } on NoCalendarDataException {
      if (!mounted) return;
      context.read<VertexAIService>().addSystemMessage(
        "Je n'arrive pas à accéder à tes agendas. Vérifie les accès.",
      );
    } catch (e) {
      debugPrint('❌ Erreur TimeArchitect: $e');
    } finally {
      if (mounted) setState(() => _isArchitectLoading = false);
    }
  }

  // ═══════════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: _buildAppBar(),
      body: _isInitialized
          ? (_isVoiceMode ? _buildVoiceBody() : _buildChatBody())
          : _buildLoadingState(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.darkBg,
      elevation: 0,
      scrolledUnderElevation: 0,
      leadingWidth: 56,
      leading: Padding(
        padding: const EdgeInsets.only(left: 16),
        child: Image.asset(
          'assets/images/itha_logo_black.png',
          width: 32,
          height: 32,
          fit: BoxFit.contain,
        ),
      ),
      centerTitle: true,
      title: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.accent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _UlyAvatar(size: 32),
            const SizedBox(width: 12),
            const Text(
              'Uly',
              style: TextStyle(
                color: Colors.black,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
      actions: [
        // Mode toggle: voice ↔ keyboard
        if (_isInitialized)
          Container(
            margin: const EdgeInsets.only(right: 12),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _toggleMode,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Icon(
                    _isVoiceMode ? Icons.keyboard_rounded : Icons.mic_rounded,
                    color: AppColors.accent,
                    size: 24,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 16),
          const Text(
            'Préparation de la conversation...',
            style: TextStyle(color: AppColors.textSecondaryDark),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // VOICE MODE UI
  // ═══════════════════════════════════════════════════════════

  Widget _buildVoiceBody() {
    return ListenableBuilder(
      listenable: _stt,
      builder: (context, _) {
        return SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Spacer(flex: 3),

              // ── Voice Orb (tappable to restart loop) ──
              GestureDetector(
                onTap: () {
                  if (!_voiceLoopActive && _isVoiceMode) {
                    debugPrint('🎙️ Orb tapped → restarting voice loop');
                    _startVoiceLoop();
                  }
                },
                child: _buildVoiceOrb(),
              ),

              const SizedBox(height: 40),

              // ── Phase label ──
              _buildPhaseLabel(),



              const Spacer(flex: 3),
            ],
          ),
        );
      },
    );
  }

  Widget _buildVoiceOrb() {
    final soundLevel = _stt.soundLevel;

    return AnimatedBuilder(
      animation: Listenable.merge([_pulseAnimation, _orbRotation]),
      builder: (context, child) {
        final baseScale = _pulseAnimation.value;
        // Sound-reactive boost when listening
        final soundBoost = _phase == _VoicePhase.listening ? soundLevel * 0.15 : 0.0;
        final scale = baseScale + soundBoost;

        return SizedBox(
          width: 200,
          height: 200,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Outer ring
              Transform.scale(
                scale: scale * 1.1,
                child: Container(
                  width: 180,
                  height: 180,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _orbColor().withValues(alpha: 0.15),
                      width: 1,
                    ),
                  ),
                ),
              ),

              // Middle ring
              Transform.scale(
                scale: scale,
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _orbColor().withValues(alpha: 0.25),
                      width: 1.5,
                    ),
                  ),
                ),
              ),

              // Core orb with gradient
              Transform.rotate(
                angle: _phase == _VoicePhase.thinking
                    ? _orbRotation.value * 2 * math.pi
                    : 0,
                child: Transform.scale(
                  scale: scale * 0.95,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: _getOrbGradient(),
                      boxShadow: [
                        BoxShadow(
                          color: _orbColor().withValues(alpha: 0.4),
                          blurRadius: 40,
                          spreadRadius: 8,
                        ),
                        BoxShadow(
                          color: _orbColor().withValues(alpha: 0.2),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Center(
                      child: _phase == _VoicePhase.thinking
                          ? const SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              _phase == _VoicePhase.listening
                                  ? Icons.mic_rounded
                                  : Icons.graphic_eq_rounded,
                              color: Colors.white,
                              size: 40,
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Color _orbColor() {
    return switch (_phase) {
      _VoicePhase.listening => AppColors.success,
      _VoicePhase.thinking => AppColors.warning,
      _VoicePhase.speaking => AppColors.accomplissement,
      _VoicePhase.idle => AppColors.accomplissement,
    };
  }

  /// Retourne un gradient vibrant basé sur la phase
  Gradient _getOrbGradient() {
    if (_phase == _VoicePhase.listening) {
      return RadialGradient(
        colors: [
          AppColors.success.withValues(alpha: 0.8),
          AppColors.vitalite.withValues(alpha: 0.3),
        ],
      );
    } else if (_phase == _VoicePhase.thinking) {
      return RadialGradient(
        colors: [
          AppColors.warning.withValues(alpha: 0.8),
          AppColors.accent.withValues(alpha: 0.3),
        ],
      );
    } else {
      return RadialGradient(
        colors: [
          AppColors.accomplissement.withValues(alpha: 0.8),
          AppColors.accentSecondary.withValues(alpha: 0.3),
        ],
      );
    }
  }

  Widget _buildPhaseLabel() {
    final label = switch (_phase) {
      _VoicePhase.listening => 'À ton écoute...',
      _VoicePhase.thinking => 'Uly réfléchit...',
      _VoicePhase.speaking => 'Uly parle...',
      _VoicePhase.idle => 'Prêt',
    };

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: Text(
        label,
        key: ValueKey(label),
        style: TextStyle(
          color: _orbColor().withValues(alpha: 0.8),
          fontSize: 16,
          fontWeight: FontWeight.w500,
          letterSpacing: 1,
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // CHAT MODE UI (fallback)
  // ═══════════════════════════════════════════════════════════

  Widget _buildChatBody() {
    return Column(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.darkBg,
                  AppColors.darkBgSecondary,
                ],
              ),
            ),
            child: _buildMessagesList(),
          ),
        ),
        _buildInputArea(),
      ],
    );
  }

  Widget _buildMessagesList() {
    return Consumer<VertexAIService>(
      builder: (context, service, _) {
        final messages = service.messages;

        if (messages.isEmpty) {
          return const Center(
            child: Text(
              'La conversation va commencer...',
              style: TextStyle(color: Colors.white54),
            ),
          );
        }

        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

        return ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          itemCount: messages.length,
          itemBuilder: (context, index) {
            final message = messages[index];
            return _ChatBubble(message: message);
          },
        );
      },
    );
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Widget _buildInputArea() {
    return Consumer<VertexAIService>(
      builder: (context, service, _) {
        final isLoading = service.isLoading;

        return Container(
          padding: EdgeInsets.only(
            left: 16, right: 16, top: 12,
            bottom: MediaQuery.of(context).padding.bottom + 12,
          ),
          decoration: BoxDecoration(
            color: AppColors.cardDark,
            border: Border(
              top: BorderSide(color: AppColors.accentSecondary.withValues(alpha: 0.2)),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 12,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _messageController,
                  focusNode: _focusNode,
                  enabled: !isLoading,
                  style: const TextStyle(color: AppColors.textPrimaryDark),
                  decoration: InputDecoration(
                    hintText: 'Écris ton message...',
                    hintStyle: const TextStyle(color: AppColors.textSecondaryDark),
                    filled: true,
                    fillColor: AppColors.cardDark,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  ),
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendTextMessage(),
                ),
              ),
              const SizedBox(width: 12),
              isLoading
                  ? const SizedBox(
                      width: 48, height: 48,
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(
                          strokeWidth: 2, color: Color(0xFF6366F1),
                        ),
                      ),
                    )
                  : IconButton(
                      onPressed: _sendTextMessage,
                      icon: const Icon(Icons.send_rounded),
                      color: Theme.of(context).colorScheme.primary,
                      iconSize: 28,
                    ),
            ],
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════
// ULY AVATAR (replaces eye logo)
// ═══════════════════════════════════════════════════════════

/// Minimal gradient avatar with "U" initial.
class _UlyAvatar extends StatelessWidget {
  final double size;
  const _UlyAvatar({required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.gradientAccomplissement,
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size / 2),
        child: Image.asset(
          'assets/images/uly_logo.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// CHAT BUBBLE (logo replaced with _UlyAvatar)
// ═══════════════════════════════════════════════════════════

/// Bulle de message dans le chat.
class _ChatBubble extends StatelessWidget {
  final ChatMessage message;

  const _ChatBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            _UlyAvatar(size: 36),
            const SizedBox(width: 12),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                gradient: isUser
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppColors.darkBgSecondary,
                          AppColors.darkBgTertiary,
                        ],
                      )
                    : LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppColors.darkBgTertiary,
                          AppColors.darkBgTertiary.withValues(alpha: 0.8),
                        ],
                      ),
                borderRadius: isUser
                    ? const BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(20),
                        bottomLeft: Radius.circular(20),
                        bottomRight: Radius.circular(4),
                      )
                    : const BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(20),
                        bottomLeft: Radius.circular(4),
                        bottomRight: Radius.circular(20),
                      ),
                border: isUser
                    ? Border.all(
                        color: AppColors.accent.withValues(alpha: 0.25),
                        width: 1,
                      )
                    : Border.all(
                        color: AppColors.accentSecondary.withValues(alpha: 0.15),
                        width: 1,
                      ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isUser ? 0.2 : 0.15),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Text(
                _cleanMessageText(message.text),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: isUser ? Colors.white : AppColors.textPrimaryDark,
                  height: 1.5,
                  fontWeight: isUser ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ),
          ),
          if (isUser) const SizedBox(width: 12),
        ],
      ),
    );
  }

  /// Nettoie le texte du message (retire les blocs JSON).
  String _cleanMessageText(String text) {
    return text.replaceAll(RegExp(r'```json[\s\S]*?```'), '').trim();
  }
}
