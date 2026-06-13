import Flutter
import UIKit
import AVFoundation

@main
@objc class AppDelegate: FlutterAppDelegate, AVAudioPlayerDelegate {
    /// Strong reference — prevents iOS from deallocating mid-playback.
    private var audioPlayer: AVAudioPlayer?

    /// Holds the FlutterResult callback so we can resolve it
    /// only when AVAudioPlayer finishes playing the entire buffer.
    private var pendingPlayResult: FlutterResult?

    /// Reference to the MethodChannel for sending events back to Dart.
    private var audioChannel: FlutterMethodChannel?

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        GeneratedPluginRegistrant.register(with: self)

        // ─── Configure Audio Session once at launch ───
        configureAudioSession()

        // ─── TTS Audio Channel ───
        guard let controller = window?.rootViewController as? FlutterViewController else {
            return super.application(application, didFinishLaunchingWithOptions: launchOptions)
        }

        let channel = FlutterMethodChannel(
            name: "com.itha.tts/audio",
            binaryMessenger: controller.binaryMessenger
        )
        self.audioChannel = channel

        channel.setMethodCallHandler { [weak self] (call, result) in
            switch call.method {
            case "play":
                guard let args = call.arguments as? [String: Any],
                      let audioData = args["audioData"] as? FlutterStandardTypedData else {
                    let msg = "audioData (Uint8List) is required. Got: \(String(describing: call.arguments))"
                    NSLog("🔊 AppDelegate PLAY ERROR: %@", msg)
                    result(FlutterError(
                        code: "INVALID_ARGS",
                        message: msg,
                        details: nil
                    ))
                    return
                }
                NSLog("🔊 AppDelegate: play invoked (%d bytes)", audioData.data.count)
                self?.playAudio(data: audioData.data, result: result)

            case "stop":
                NSLog("🔊 AppDelegate: stop invoked")
                self?.stopAudio()
                result(nil)

            default:
                result(FlutterMethodNotImplemented)
            }
        }

        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    // MARK: - Audio Session

    /// Configures AVAudioSession for TTS playback.
    /// - `.playAndRecord` allows mic + speaker simultaneously.
    /// - `.defaultToSpeaker` forces audio to the speaker (critical on simulator).
    /// - `.mixWithOthers` prevents iOS from stealing the session.
    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .mixWithOthers]
            )
            try session.setActive(true, options: [])
            NSLog("🔊 AppDelegate: Audio session configured OK (playAndRecord + defaultToSpeaker)")
        } catch {
            NSLog("🔊 AppDelegate: Audio session config FAILED: %@", error.localizedDescription)
        }
    }

    // MARK: - AVAudioPlayer helpers

    private func playAudio(data: Data, result: @escaping FlutterResult) {
        do {
            // Re-configure + activate session before each play.
            // After STT mic close, iOS can route to earpiece — force speaker.
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .allowBluetooth]
            )
            try session.setActive(true)

            audioPlayer = try AVAudioPlayer(data: data)
            guard let player = audioPlayer else {
                let msg = "AVAudioPlayer init returned nil"
                NSLog("🔊 AppDelegate PLAY ERROR: %@", msg)
                result(FlutterError(code: "PLAYER_NIL", message: msg, details: nil))
                return
            }

            // Store the result callback — we resolve it in the delegate method
            pendingPlayResult = result

            player.delegate = self
            player.prepareToPlay()
            let started = player.play()
            NSLog("🔊 AppDelegate: play() returned %@, duration=%.2fs, volume=%.2f", started ? "true" : "false", player.duration, player.volume)

            if !started {
                pendingPlayResult = nil
                result(FlutterError(
                    code: "PLAY_FAILED",
                    message: "AVAudioPlayer.play() returned false",
                    details: nil
                ))
            }
            // Do NOT call result(nil) here — wait for delegate callback
        } catch {
            NSLog("🔊 AppDelegate PLAY ERROR: %@", error.localizedDescription)
            pendingPlayResult = nil
            result(FlutterError(
                code: "PLAYBACK_ERROR",
                message: error.localizedDescription,
                details: nil
            ))
        }
    }

    // MARK: - AVAudioPlayerDelegate

    /// Called by iOS when the audio buffer has been fully consumed.
    /// Resolves the pending FlutterResult and notifies Dart via the channel.
    ///
    /// IMPORTANT: Do NOT call `setActive(false)` here — the speech_to_text
    /// plugin manages its own AVAudioSession activation. Deactivating it here
    /// prevents STT from re-acquiring the mic and causes `error_listen_failed`.
    /// Instead, re-apply the PlayAndRecord category so the session is in a
    /// clean, known state for the plugin to work with.
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        NSLog("🔊 AppDelegate: audioPlayerDidFinishPlaying (success=%@)", flag ? "true" : "false")

        // Re-apply PlayAndRecord category (do NOT deactivate the session)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .allowBluetooth]
            )
            NSLog("🔊 AppDelegate: AVAudioSession re-configured for STT handoff")
        } catch {
            NSLog("🔊 AppDelegate: AVAudioSession re-config failed: %@", error.localizedDescription)
        }

        // Resolve the pending Flutter result so _playAudio's Future completes
        pendingPlayResult?(nil)
        pendingPlayResult = nil

        // Also send an explicit event to Dart (belt-and-suspenders)
        audioChannel?.invokeMethod("playbackDidFinish", arguments: nil)
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        NSLog("🔊 AppDelegate: decode error: %@", error?.localizedDescription ?? "unknown")
        pendingPlayResult?(FlutterError(
            code: "DECODE_ERROR",
            message: error?.localizedDescription ?? "Audio decode error",
            details: nil
        ))
        pendingPlayResult = nil
    }

    private func stopAudio() {
        audioPlayer?.stop()
        audioPlayer = nil
        // Resolve any pending result so Dart doesn't hang
        pendingPlayResult?(nil)
        pendingPlayResult = nil
    }
}
