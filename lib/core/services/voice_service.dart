import 'package:flutter/foundation.dart';

import '../../config/uly_constants.dart';
import 'response_parser.dart';
import 'stt_service.dart';
import 'tts_service.dart';
import 'user_service.dart';
import 'vertex_ai_service.dart';

/// State machine for voice interaction cycle.
enum VoiceMode {
  /// No active voice interaction.
  idle,

  /// Microphone is active, capturing user speech.
  listening,

  /// Transcription sent to Gemini, waiting for response.
  thinking,

  /// TTS is reading Uly's narrative response aloud.
  speaking,
}

/// Orchestrator that wires STT → VertexAI → ResponseParser → TTS.
///
/// Manages the complete voice interaction loop:
/// 1. Captures speech via [SttService]
/// 2. Sends transcript to [VertexAIService]
/// 3. Parses response via [ResponseParser] (text vs JSON)
/// 4. Speaks narrative via [TtsService]
/// 5. Routes JSON blocks silently
///
/// Persists detected language via [UserService] after first exchange.
class VoiceService extends ChangeNotifier {
  final SttService _stt;
  final TtsService _tts;
  final VertexAIService _ai;
  final UserService _userService;

  VoiceMode _mode = VoiceMode.idle;
  String? _defaultLocale;
  bool _isInitialized = false;

  VoiceMode get mode => _mode;
  bool get isInitialized => _isInitialized;

  /// Current detected/saved language as [SupportedLanguage].
  SupportedLanguage get currentLanguage {
    if (_defaultLocale?.startsWith('en') == true) {
      return SupportedLanguage.en;
    }
    return SupportedLanguage.fr;
  }

  VoiceService({
    required SttService stt,
    required TtsService tts,
    required VertexAIService ai,
    required UserService userService,
  })  : _stt = stt,
        _tts = tts,
        _ai = ai,
        _userService = userService;

  /// Initializes voice services and loads saved language preference.
  ///
  /// Flow:
  /// 1. Initialize TTS (loads API key)
  /// 2. Initialize STT (requests mic permission)
  /// 3. Load saved language from Firestore
  /// 4. If language found → set as default locale
  /// 5. If not → first exchange will use auto-detection
  Future<bool> initialize() async {
    if (_isInitialized) return true;

    try {
      // 1. TTS: load platform API key
      await _tts.initialize();

      // 2. STT: check mic permissions + engine
      final sttReady = await _stt.initialize();
      if (!sttReady) {
        debugPrint('VoiceService: STT not available');
        // TTS can still work in text-only mode, don't fail entirely
      }

      // 3. Load saved language preference
      _defaultLocale = await _userService.loadUserLanguage();
      if (_defaultLocale != null) {
        debugPrint('VoiceService: Loaded saved locale → $_defaultLocale');
      } else {
        debugPrint('VoiceService: No saved locale, will auto-detect on first exchange');
      }

      _isInitialized = true;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('VoiceService: Initialization error: $e');
      return false;
    }
  }

  /// Starts a complete voice interaction cycle.
  ///
  /// Flow:
  /// 1. Listen (auto-detect or saved locale)
  /// 2. Send transcript to Gemini
  /// 3. Parse response → text + JSON
  /// 4. Speak narrative text
  /// 5. Route JSON blocks silently
  Future<void> startVoiceInteraction() async {
    if (!_isInitialized || !_stt.isAvailable) {
      debugPrint('VoiceService: Not ready for voice interaction');
      return;
    }

    // === Phase 1: LISTEN ===
    // Half-duplex guard: wait for TTS to finish completely
    if (_tts.isSpeaking) {
      debugPrint('VoiceService: TTS still active, polling until idle...');
      for (int i = 0; i < 50 && _tts.isSpeaking; i++) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
    }
    // Grace delay: let iOS release AVAudioSession before STT captures it
    await Future.delayed(const Duration(milliseconds: 500));

    _setMode(VoiceMode.listening);

    TranscriptionResult? transcription;

    if (_defaultLocale != null) {
      // Returning user: use saved locale (no detection delay)
      transcription = await _stt.listenWithLocale(_defaultLocale!);
    } else {
      // First-time user: auto-detect FR/EN
      transcription = await _stt.listenWithAutoDetection();

      // Save detected language on first successful exchange
      if (transcription != null && transcription.text.isNotEmpty) {
        _defaultLocale = transcription.langCode;
        await _userService.updateUserLanguage(transcription.langCode);
        debugPrint('VoiceService: Language saved → ${transcription.langCode}');
      }
    }

    if (transcription == null || transcription.text.isEmpty) {
      debugPrint('VoiceService: No transcription received');
      _setMode(VoiceMode.idle);
      return;
    }

    // === Phase 2: THINK ===
    _setMode(VoiceMode.thinking);

    // Send to VertexAI with detected language context
    await _ai.sendMessage(
      transcription.text,
      userLangCode: _defaultLocale,
    );

    // Get the last Uly response
    final lastMessage = _ai.messages.isNotEmpty
        ? _ai.messages.last
        : null;

    if (lastMessage == null || lastMessage.isUser) {
      _setMode(VoiceMode.idle);
      return;
    }

    // === Phase 3: PARSE + SPEAK ===
    await processResponse(lastMessage.text);
  }

  /// Parses a raw Uly response and speaks the narrative portion.
  ///
  /// JSON blocks are extracted and can be handled by the caller.
  /// Exposed publicly so VertexAI text responses can also be spoken.
  Future<void> processResponse(String rawResponse) async {
    final parsed = ResponseParser.parse(rawResponse);

    // Route JSON blocks silently (no TTS)
    if (parsed.jsonBlocks.isNotEmpty) {
      debugPrint('VoiceService: ${parsed.jsonBlocks.length} JSON block(s) routed silently');
      // JSON routing can be handled by the calling screen or service
    }

    // Speak narrative text paragraph by paragraph
    if (parsed.narrativeText.isNotEmpty) {
      _setMode(VoiceMode.speaking);

      final paragraphs = ResponseParser.toParagraphs(parsed.narrativeText);
      await _tts.speakStreaming(paragraphs, currentLanguage);

      // Grace delay: let iOS release AVAudioSession before next phase
      await Future.delayed(const Duration(milliseconds: 500));
    }

    _setMode(VoiceMode.idle);
  }

  /// Cancels any active voice operation (listening or speaking).
  Future<void> cancel() async {
    if (_mode == VoiceMode.listening) {
      await _stt.cancel();
    } else if (_mode == VoiceMode.speaking) {
      await _tts.stop();
    }
    _setMode(VoiceMode.idle);
  }

  void _setMode(VoiceMode newMode) {
    if (_mode != newMode) {
      _mode = newMode;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _stt.dispose();
    _tts.dispose();
    super.dispose();
  }
}
