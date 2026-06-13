import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../../config/uly_constants.dart';
import 'env_service.dart';

/// Voice profiles for Wavenet voices.
enum VoiceGender {
  feminine('Voix A', 'Voice A', 'Clair & Dynamique', 'Bright & Dynamic'),
  masculine('Voix B', 'Voice B', 'Calme & Posée', 'Calm & Composed');

  const VoiceGender(
    this.displayNameFr,
    this.displayNameEn,
    this.subtitleFr,
    this.subtitleEn,
  );

  final String displayNameFr;
  final String displayNameEn;
  final String subtitleFr;
  final String subtitleEn;
}

/// Wavenet voice configuration per language and gender.
class _VoiceProfile {
  final String languageCode;
  final String voiceName;
  final String ssmlGender;

  const _VoiceProfile({
    required this.languageCode,
    required this.voiceName,
    required this.ssmlGender,
  });
}

/// Service for Google Cloud Text-to-Speech with Wavenet voices.
///
/// Features:
/// - FR/EN Wavenet voice profiles (masculine/feminine)
/// - Secure API key loaded via [EnvService]
/// - Paragraph-based streaming for reduced latency
/// - Audio playback via platform channel (iOS AVAudioPlayer)
class TtsService extends ChangeNotifier {
  VoiceGender _selectedGender = VoiceGender.masculine;
  bool _isSpeaking = false;
  bool _isInitialized = false;
  String? _apiKey;

  /// Completer that resolves when native AVAudioPlayer finishes playback.
  /// Null when no audio is currently playing.
  Completer<void>? _playbackCompleter;

  VoiceGender get selectedGender => _selectedGender;
  bool get isSpeaking => _isSpeaking;

  /// Voice mapping table.
  static const _voices = {
    SupportedLanguage.fr: {
      VoiceGender.feminine: _VoiceProfile(
        languageCode: 'fr-FR',
        voiceName: 'fr-FR-Wavenet-A',
        ssmlGender: 'FEMALE',
      ),
      VoiceGender.masculine: _VoiceProfile(
        languageCode: 'fr-FR',
        voiceName: 'fr-FR-Wavenet-B',
        ssmlGender: 'MALE',
      ),
    },
    SupportedLanguage.en: {
      VoiceGender.feminine: _VoiceProfile(
        languageCode: 'en-US',
        voiceName: 'en-US-Wavenet-F',
        ssmlGender: 'FEMALE',
      ),
      VoiceGender.masculine: _VoiceProfile(
        languageCode: 'en-US',
        voiceName: 'en-US-Wavenet-D',
        ssmlGender: 'MALE',
      ),
    },
  };

  /// Platform channel for audio playback on iOS/Android.
  static const _audioChannel = MethodChannel('com.itha.tts/audio');

  /// Google Cloud TTS API endpoint.
  static const _ttsEndpoint =
      'https://texttospeech.googleapis.com/v1/text:synthesize';

  /// Initializes the service by resolving the platform-specific API key.
  ///
  /// Uses [EnvService.activeApiKey] which selects WEB/IOS/ANDROID key
  /// automatically based on the current runtime platform.
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      _apiKey = EnvService.activeApiKey;

      // Listen for native playback-finished callback
      _setupNativeCallHandler();

      _isInitialized = true;
      debugPrint('TtsService: Initialized with platform API key');
    } catch (e) {
      debugPrint('TtsService: Failed to resolve API key: $e');
      rethrow;
    }
  }

  /// Registers a MethodCallHandler on the audio channel to receive
  /// the `playbackDidFinish` event from native AVAudioPlayerDelegate.
  void _setupNativeCallHandler() {
    _audioChannel.setMethodCallHandler((call) async {
      if (call.method == 'playbackDidFinish') {
        debugPrint('🔊 TtsService: received playbackDidFinish from native');
        _playbackCompleter?.complete();
        _playbackCompleter = null;
      }
    });
  }

  /// Changes the voice gender for TTS output.
  void setVoiceGender(VoiceGender gender) {
    if (_selectedGender != gender) {
      _selectedGender = gender;
      notifyListeners();
    }
  }

  /// Speaks a text using the appropriate Wavenet voice.
  ///
  /// The voice is selected based on [language] and current [_selectedGender].
  Future<void> speak(String text, SupportedLanguage language) async {
    if (!_isInitialized || _apiKey == null) {
      debugPrint('TtsService: Not initialized, call initialize() first');
      return;
    }

    if (text.trim().isEmpty) return;

    _isSpeaking = true;
    notifyListeners();

    try {
      final voice = _voices[language]![_selectedGender]!;
      final audioBytes = await _synthesize(text, voice);

      if (audioBytes != null) {
        await _playAudio(audioBytes);
      }
    } catch (e) {
      debugPrint('TtsService.speak error: $e');
    } finally {
      _isSpeaking = false;
      notifyListeners();
    }
  }

  /// Plays a short preview with the given gender and language.
  ///
  /// Used by VoiceSelectionScreen to let the user hear each voice
  /// before committing to a choice.
  Future<void> previewVoice(VoiceGender gender, SupportedLanguage language) async {
    if (!_isInitialized || _apiKey == null) return;

    final previewTexts = {
      SupportedLanguage.fr:
          'Je suis prêt à vous accompagner dans vos piliers '
          "d'accomplissement, de vitalité et d'exploration.",
      SupportedLanguage.en:
          'I am ready to guide you through your pillars '
          'of achievement, vitality and exploration.',
    };

    _isSpeaking = true;
    notifyListeners();

    try {
      final voice = _voices[language]![gender]!;
      final audioBytes = await _synthesize(previewTexts[language]!, voice);

      if (audioBytes != null && _isSpeaking) {
        await _playAudio(audioBytes);
      }
    } catch (e) {
      debugPrint('TtsService.previewVoice error: $e');
    } finally {
      _isSpeaking = false;
      notifyListeners();
    }
  }

  /// Speaks the full text as a single TTS API call → single audio buffer.
  ///
  /// Avoids the stutter caused by paragraph-by-paragraph playback where
  /// AVAudioPlayer instances overlap or get GC'd between chunks.
  Future<void> speakFull(
    String text,
    SupportedLanguage language,
  ) async {
    if (!_isInitialized || text.trim().isEmpty) return;

    _isSpeaking = true;
    notifyListeners();

    try {
      final voice = _voices[language]![_selectedGender]!;
      debugPrint('🔊 TTS speakFull: Synthesizing ${text.length} chars');
      final audioBytes = await _synthesize(text, voice);

      if (audioBytes != null && _isSpeaking) {
        debugPrint('🔊 TTS speakFull: Playing ${audioBytes.length} bytes');
        await _playAudio(audioBytes);
        debugPrint('🔊 TTS speakFull: Playback invoked');
      } else {
        debugPrint('🔊 TTS speakFull: Synthesis returned null or cancelled');
      }
    } catch (e) {
      debugPrint('🔊 TTS speakFull error: $e');
    } finally {
      _isSpeaking = false;
      notifyListeners();
      debugPrint('🔊 TTS speakFull: finished');
    }
  }

  /// Speaks text paragraph by paragraph for streaming-first latency.
  ///
  /// Starts speaking the first paragraph immediately while subsequent
  /// paragraphs are queued sequentially.
  Future<void> speakStreaming(
    List<String> paragraphs,
    SupportedLanguage language,
  ) async {
    if (!_isInitialized || paragraphs.isEmpty) return;

    _isSpeaking = true;
    notifyListeners();

    try {
      for (int i = 0; i < paragraphs.length; i++) {
        if (!_isSpeaking) break;
        final paragraph = paragraphs[i];
        if (paragraph.trim().isEmpty) continue;

        debugPrint('🔊 TTS: Synthesizing paragraph ${i + 1}/${paragraphs.length} (${paragraph.length} chars)');
        final voice = _voices[language]![_selectedGender]!;
        final audioBytes = await _synthesize(paragraph, voice);

        if (audioBytes != null && _isSpeaking) {
          debugPrint('🔊 TTS: Playing audio (${audioBytes.length} bytes)');
          await _playAudio(audioBytes);
          debugPrint('🔊 TTS: Playback invoked');
        } else {
          debugPrint('🔊 TTS: Synthesis returned null or cancelled');
        }
      }
    } catch (e) {
      debugPrint('🔊 TTS speakStreaming error: $e');
    } finally {
      _isSpeaking = false;
      notifyListeners();
      debugPrint('🔊 TTS: speakStreaming finished');
    }
  }

  /// Stops any ongoing speech and resolves the pending playback completer.
  Future<void> stop() async {
    _isSpeaking = false;
    notifyListeners();

    // Complete any pending playback future so callers don't hang
    _playbackCompleter?.complete();
    _playbackCompleter = null;

    // Platform channel only available on native platforms
    if (kIsWeb) return;

    try {
      await _audioChannel.invokeMethod('stop');
    } catch (e) {
      debugPrint('TtsService.stop error: $e');
    }
  }

  /// Calls Google Cloud TTS API to synthesize audio from text.
  Future<Uint8List?> _synthesize(String text, _VoiceProfile voice) async {
    try {
      final response = await http.post(
        Uri.parse('$_ttsEndpoint?key=$_apiKey'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'input': {'text': text},
          'voice': {
            'languageCode': voice.languageCode,
            'name': voice.voiceName,
            'ssmlGender': voice.ssmlGender,
          },
          'audioConfig': {
            'audioEncoding': 'MP3',
            'speakingRate': 1.0,
            'pitch': 0.0,
          },
        }),
      );

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final audioContent = json['audioContent'] as String?;
        if (audioContent != null) {
          return base64Decode(audioContent);
        }
      } else {
        debugPrint('TtsService._synthesize HTTP ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      debugPrint('TtsService._synthesize error: $e');
    }
    return null;
  }

  /// Plays audio bytes via platform channel.
  ///
  /// Blocks until native AVAudioPlayer finishes the entire buffer.
  /// On native: uses a [Completer] resolved by the `playbackDidFinish`
  /// callback from AppDelegate's AVAudioPlayerDelegate.
  /// On web: fire-and-forget (no native delegate available).
  Future<void> _playAudio(Uint8List audioBytes) async {
    // Platform channel only available on native platforms
    if (kIsWeb) return;

    // Create a fresh completer that will be resolved by the native callback
    _playbackCompleter = Completer<void>();

    try {
      debugPrint('🔊 _playAudio: invoking channel with ${audioBytes.length} bytes');
      await _audioChannel.invokeMethod('play', {'audioData': audioBytes});
      debugPrint('🔊 _playAudio: channel accepted, awaiting native playback finish...');

      // Block here until audioPlayerDidFinishPlaying fires on native side
      await _playbackCompleter?.future;
      debugPrint('🔊 _playAudio: native playback finished');
    } catch (e) {
      debugPrint('🔊 _playAudio ERROR: $e');
      // Ensure we don't leave a dangling completer
      _playbackCompleter?.complete();
      _playbackCompleter = null;
    }
  }
}
