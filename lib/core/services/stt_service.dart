import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// Result of a speech-to-text transcription with detected language.
class TranscriptionResult {
  /// The transcribed text.
  final String text;

  /// The detected locale code (e.g., 'fr-FR' or 'en-US').
  final String langCode;

  /// Confidence score [0.0 – 1.0].
  final double confidence;

  const TranscriptionResult({
    required this.text,
    required this.langCode,
    required this.confidence,
  });
}

/// Speech-to-text service with FR/EN auto-detection.
///
/// Uses on-device recognition via `speech_to_text` package.
/// Handles microphone permissions via `permission_handler`.
class SttService extends ChangeNotifier {
  final stt.SpeechToText _speech = stt.SpeechToText();

  bool _isListening = false;
  bool _isAvailable = false;
  String? _errorMessage;

  /// Set by [cancel]/[stop] — prevents the voice loop from
  /// auto-reopening the mic after a manual interruption.
  bool _manuallyCancelled = false;

  /// Set by the error handler — lets [listenContinuous] callers
  /// distinguish an error exit from a normal silence-timeout exit.
  bool _lastErrorOccurred = false;

  bool get isListening => _isListening;
  bool get isAvailable => _isAvailable;
  bool get manuallyCancelled => _manuallyCancelled;
  String? get errorMessage => _errorMessage;

  /// Supported locales for auto-detection, ordered by priority.
  static const _detectionLocales = ['fr-FR', 'en-US'];

  /// Initializes the STT engine and checks microphone permission.
  ///
  /// Returns `true` if both permission and engine are available.
  Future<bool> initialize() async {
    // 1. Check microphone permission
    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      _errorMessage = micStatus.isPermanentlyDenied
          ? 'Accès micro refusé. Active-le dans Réglages > Itha > Microphone.'
          : 'Uly a besoin du microphone pour t\'écouter. Autorise l\'accès pour continuer.';
      _isAvailable = false;
      notifyListeners();
      return false;
    }

    // 2. Initialize speech engine with iOS-specific options
    _isAvailable = await _speech.initialize(
      debugLogging: true,
      onError: (error) {
        debugPrint('SttService error: ${error.errorMsg}');
        _errorMessage = 'Erreur de reconnaissance vocale: ${error.errorMsg}';
        _lastErrorOccurred = true;

        // Backoff: delay before releasing _isListening so the caller's
        // polling loop doesn't retry instantaneously.
        Future.delayed(const Duration(milliseconds: 800), () {
          _isListening = false;
          notifyListeners();
        });
      },
      onStatus: (status) {
        debugPrint('SttService status: $status');
        if (status == 'done' || status == 'notListening') {
          // Small backoff to let iOS fully release the AVAudioSession
          Future.delayed(const Duration(milliseconds: 200), () {
            _isListening = false;
            notifyListeners();
          });
        }
      },
    );

    if (!_isAvailable) {
      _errorMessage = 'La reconnaissance vocale n\'est pas disponible sur cet appareil.';
    }

    notifyListeners();
    return _isAvailable;
  }

  /// Listens with a specific locale (for returning users with saved preference).
  ///
  /// Use this when the user's language is already known from Firestore.
  Future<TranscriptionResult?> listenWithLocale(String localeId) async {
    if (!_isAvailable) {
      debugPrint('SttService: Not available, call initialize() first');
      return null;
    }

    _errorMessage = null;
    _isListening = true;
    notifyListeners();

    TranscriptionResult? result;

    await _speech.listen(
      localeId: localeId,
      listenOptions: stt.SpeechListenOptions(
        listenMode: stt.ListenMode.dictation,
      ),
      onResult: (recognitionResult) {
        if (recognitionResult.finalResult) {
          result = TranscriptionResult(
            text: recognitionResult.recognizedWords,
            langCode: localeId,
            confidence: recognitionResult.confidence,
          );
        }
      },
    );

    // Wait for the speech to complete (the listener auto-stops on silence)
    while (_isListening) {
      await Future.delayed(const Duration(milliseconds: 100));
    }

    return result;
  }

  /// Listens with automatic FR/EN detection for first-time users.
  ///
  /// Strategy: Start with FR locale. On the first successful transcription,
  /// the locale used becomes the detected language. If FR fails below
  /// confidence threshold, retry with EN.
  Future<TranscriptionResult?> listenWithAutoDetection() async {
    if (!_isAvailable) {
      debugPrint('SttService: Not available, call initialize() first');
      return null;
    }

    _errorMessage = null;

    // Try each locale in priority order
    for (final locale in _detectionLocales) {
      debugPrint('SttService: Attempting locale $locale');

      _isListening = true;
      notifyListeners();

      TranscriptionResult? result;

      await _speech.listen(
        localeId: locale,
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.dictation,
        ),
        onResult: (recognitionResult) {
          if (recognitionResult.finalResult) {
            result = TranscriptionResult(
              text: recognitionResult.recognizedWords,
              langCode: locale,
              confidence: recognitionResult.confidence,
            );
          }
        },
      );

      // Wait for completion
      while (_isListening) {
        await Future.delayed(const Duration(milliseconds: 100));
      }

      // Accept transcription if confidence is acceptable
      if (result != null && result!.text.isNotEmpty && result!.confidence >= 0.5) {
        debugPrint('SttService: Detected $locale (confidence: ${result!.confidence})');
        return result;
      }

      debugPrint('SttService: $locale low confidence, trying next');
    }

    debugPrint('SttService: Auto-detection failed for all locales');
    return null;
  }

  /// Stops any active listening session.
  ///
  /// Sets [_manuallyCancelled] so the voice loop knows not to reopen.
  Future<void> stop() async {
    _manuallyCancelled = true;
    if (_isListening) {
      await _speech.stop();
      _isListening = false;
      notifyListeners();
    }
  }

  /// Cancels the current listening session without result.
  ///
  /// Sets [_manuallyCancelled] so the voice loop knows not to reopen.
  Future<void> cancel() async {
    _manuallyCancelled = true;
    if (_isListening) {
      await _speech.cancel();
      _isListening = false;
      notifyListeners();
    }
  }

  // ═══════════════════════════════════════════════════════════
  // CONTINUOUS LISTENING (Hands-Free Mode)
  // ═══════════════════════════════════════════════════════════

  double _soundLevel = 0.0;

  /// Current sound level [0.0–1.0], updated in real-time during listening.
  double get soundLevel => _soundLevel;

  /// Listens continuously until silence exceeds [pauseFor].
  ///
  /// Unlike [listenWithLocale], this method:
  /// - Configures `pauseFor` for long-silence tolerance (hands-free use)
  /// - Returns a [Future] that resolves when speech is finalized
  /// - Updates [soundLevel] for UI animation binding
  /// - Returns `null` on error or manual cancellation (caller should
  ///   check [manuallyCancelled] before retrying)
  Future<TranscriptionResult?> listenContinuous({
    required String localeId,
    Duration pauseFor = const Duration(milliseconds: 3500),
  }) async {
    if (!_isAvailable) {
      debugPrint('SttService: Not available, call initialize() first');
      return null;
    }

    // Reset flags for this new listening session
    _errorMessage = null;
    _manuallyCancelled = false;
    _lastErrorOccurred = false;
    _isListening = true;
    _soundLevel = 0.0;
    notifyListeners();

    TranscriptionResult? result;

    try {
      // Grace period: let the iOS Simulator stabilize the
      // AVAudioSession (playAndRecord) after TTS playback ends.
      await Future.delayed(const Duration(milliseconds: 300));

      await _speech.listen(
        localeId: localeId,
        pauseFor: pauseFor,
        onSoundLevelChange: (level) {
          // Normalize: raw dBFS is typically -50..0, map to 0..1
          _soundLevel = ((level + 50) / 50).clamp(0.0, 1.0);
          notifyListeners();
        },
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.dictation,
          cancelOnError: false,
          partialResults: true,
        ),
        onResult: (recognitionResult) {
          if (recognitionResult.finalResult) {
            result = TranscriptionResult(
              text: recognitionResult.recognizedWords,
              langCode: localeId,
              confidence: recognitionResult.confidence,
            );
          }
        },
      );
    } catch (e) {
      debugPrint('SttService: listen() threw: $e');
      _lastErrorOccurred = true;
    }

    // Wait for the speech engine to finalize (auto-stops after pauseFor silence)
    while (_isListening && !_manuallyCancelled) {
      await Future.delayed(const Duration(milliseconds: 100));
    }

    _soundLevel = 0.0;
    notifyListeners();

    // If an error occurred, apply an additional backoff before returning
    // so the caller's retry loop doesn't spam iOS.
    if (_lastErrorOccurred) {
      debugPrint('SttService: Error exit — backoff 800ms before returning null');
      await Future.delayed(const Duration(milliseconds: 800));
      return null;
    }

    return result;
  }

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }
}
