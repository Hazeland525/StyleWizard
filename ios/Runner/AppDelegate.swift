import Flutter
import UIKit
import AVFoundation

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {

  private var audioChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // Register both generated plugins AND our audio channel here,
  // using the engine bridge's messenger — no rootViewController needed.
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AudioSessionPlugin") else {
      return
    }
    audioChannel = FlutterMethodChannel(
      name: "stylecast/audio_session",
      binaryMessenger: registrar.messenger()
    )
    audioChannel?.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "configureForVoiceProcessing":
        self?.configureForVoiceProcessing(result: result)
      case "configureForPlayback":
        self?.configureForPlayback(result: result)
      case "deactivate":
        self?.deactivateAudioSession(result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  // ── Voice processing mode — enables hardware AEC (same as VoIP/FaceTime) ──
  private func configureForVoiceProcessing(result: FlutterResult) {
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(
        .playAndRecord,
        mode: .voiceChat,          // AEC + noise suppression + AGC
        options: [
          .defaultToSpeaker,       // route to speaker, not earpiece
          .allowBluetooth,
          .allowBluetoothA2DP,
        ]
      )
      try session.setActive(true)
      try session.setPreferredIOBufferDuration(0.005)  // 5 ms low-latency buffer
      print("✅ [AudioSession] voiceChat mode active — AEC enabled")
      result(true)
    } catch {
      print("❌ [AudioSession] voiceChat error: \(error)")
      result(FlutterError(
        code: "AUDIO_SESSION_ERROR",
        message: error.localizedDescription,
        details: nil
      ))
    }
  }

  // ── Playback-only mode — for non-live screens ──────────────────────────────
  private func configureForPlayback(result: FlutterResult) {
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .default)
      try session.setActive(true)
      print("✅ [AudioSession] playback mode active")
      result(true)
    } catch {
      result(FlutterError(
        code: "AUDIO_SESSION_ERROR",
        message: error.localizedDescription,
        details: nil
      ))
    }
  }

  private func deactivateAudioSession(result: FlutterResult) {
    do {
      try AVAudioSession.sharedInstance().setActive(
        false,
        options: .notifyOthersOnDeactivation
      )
      result(true)
    } catch {
      result(FlutterError(
        code: "AUDIO_SESSION_ERROR",
        message: error.localizedDescription,
        details: nil
      ))
    }
  }
}
