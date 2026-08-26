import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // "지금 듣는 곡" — iOS 는 기본 음악 앱(Apple Music)만 읽을 수 있다.
    AppleMusicPlugin.register(
      with: engineBridge.pluginRegistry.registrar(forPlugin: "AppleMusicPlugin")!)
  }
}
