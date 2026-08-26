import Flutter
import MediaPlayer
import UIKit

/// iOS 에서 "지금 듣는 곡"을 읽는 플러그인.
///
/// Android 는 MediaSession 으로 멜론·지니·FLO·유튜브뮤직까지 전부 잡히지만,
/// iOS 에는 서드파티 앱의 재생 정보를 읽는 API 자체가 없다. 시스템이 열어주는
/// 것은 기본 음악 앱(Apple Music / 로컬 라이브러리)뿐이라, 여기서는
/// MPMusicPlayerController.systemMusicPlayer 만 다룬다.
///
/// Spotify 는 별도로 Web API 폴링으로 처리한다(Dart 쪽 SpotifyApi).
class AppleMusicPlugin: NSObject, FlutterStreamHandler {
    private let player = MPMusicPlayerController.systemMusicPlayer
    private var sink: FlutterEventSink?
    private var observing = false

    static func register(with registrar: FlutterPluginRegistrar) {
        let instance = AppleMusicPlugin()

        let method = FlutterMethodChannel(
            name: "muse/apple_music", binaryMessenger: registrar.messenger())
        method.setMethodCallHandler { call, result in
            instance.handle(call, result: result)
        }

        let events = FlutterEventChannel(
            name: "muse/apple_music_events", binaryMessenger: registrar.messenger())
        events.setStreamHandler(instance)
    }

    private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "authorizationStatus":
            result(Self.statusName(MPMediaLibrary.authorizationStatus()))

        case "requestAuthorization":
            MPMediaLibrary.requestAuthorization { status in
                DispatchQueue.main.async {
                    result(Self.statusName(status))
                }
            }

        case "openSettings":
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
            result(nil)

        case "current":
            result(nowPlayingMap())

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private static func statusName(_ status: MPMediaLibraryAuthorizationStatus) -> String {
        switch status {
        case .authorized: return "authorized"
        case .denied: return "denied"
        case .restricted: return "restricted"
        case .notDetermined: return "notDetermined"
        @unknown default: return "notDetermined"
        }
    }

    /// 현재 재생 중인 항목을 Dart 가 기대하는 형태로 변환한다.
    /// 재생 중이 아니거나 권한이 없으면 nil.
    private func nowPlayingMap() -> [String: Any]? {
        guard MPMediaLibrary.authorizationStatus() == .authorized else { return nil }
        guard let item = player.nowPlayingItem else { return nil }

        let title = item.title ?? ""
        // 제목이 비어 있으면 보여줄 게 없다.
        if title.isEmpty { return nil }

        return [
            "title": title,
            "artist": item.artist ?? "",
            "isPlaying": player.playbackState == .playing,
        ]
    }

    private func emit() {
        sink?(nowPlayingMap())
    }

    // MARK: - FlutterStreamHandler

    func onListen(
        withArguments _: Any?, eventSink events: @escaping FlutterEventSink
    ) -> FlutterError? {
        sink = events
        if !observing {
            NotificationCenter.default.addObserver(
                self, selector: #selector(nowPlayingChanged),
                name: .MPMusicPlayerControllerNowPlayingItemDidChange, object: player)
            NotificationCenter.default.addObserver(
                self, selector: #selector(nowPlayingChanged),
                name: .MPMusicPlayerControllerPlaybackStateDidChange, object: player)
            player.beginGeneratingPlaybackNotifications()
            observing = true
        }
        emit()
        return nil
    }

    func onCancel(withArguments _: Any?) -> FlutterError? {
        if observing {
            NotificationCenter.default.removeObserver(self)
            player.endGeneratingPlaybackNotifications()
            observing = false
        }
        sink = nil
        return nil
    }

    @objc private func nowPlayingChanged() {
        emit()
    }
}
