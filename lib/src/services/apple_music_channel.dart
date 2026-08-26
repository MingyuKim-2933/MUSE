import 'dart:io';

import 'package:flutter/services.dart';

import '../models/track.dart';

/// 미디어 라이브러리 접근 권한 상태
enum AppleMusicPermission {
  notDetermined,
  denied,
  restricted,
  authorized;

  static AppleMusicPermission fromWire(String? value) => switch (value) {
        'authorized' => AppleMusicPermission.authorized,
        'denied' => AppleMusicPermission.denied,
        'restricted' => AppleMusicPermission.restricted,
        _ => AppleMusicPermission.notDetermined,
      };

  bool get isGranted => this == AppleMusicPermission.authorized;

  /// 시스템 설정에서 직접 바꿔야만 되돌릴 수 있는 상태
  bool get needsSettings =>
      this == AppleMusicPermission.denied || this == AppleMusicPermission.restricted;
}

/// iOS 전용: 기본 음악 앱(Apple Music)의 재생 정보를 읽는 채널.
///
/// iOS 에는 서드파티 앱(멜론·지니·FLO·유튜브뮤직)의 재생 정보를 읽는 API가
/// 없다. 시스템이 열어주는 것은 기본 음악 앱뿐이라 그것만 다루고,
/// Spotify 는 Web API 폴링으로 따로 처리한다.
class AppleMusicChannel {
  static const _method = MethodChannel('muse/apple_music');
  static const _events = EventChannel('muse/apple_music_events');

  static bool get isSupported => Platform.isIOS;

  static Future<AppleMusicPermission> permission() async {
    if (!isSupported) return AppleMusicPermission.denied;
    final value = await _method.invokeMethod<String>('authorizationStatus');
    return AppleMusicPermission.fromWire(value);
  }

  /// 권한 팝업을 띄운다. 이미 거부된 상태면 팝업 없이 그대로 돌아온다.
  static Future<AppleMusicPermission> requestPermission() async {
    if (!isSupported) return AppleMusicPermission.denied;
    final value = await _method.invokeMethod<String>('requestAuthorization');
    return AppleMusicPermission.fromWire(value);
  }

  /// 거부된 뒤에는 앱에서 다시 물을 수 없어 설정 앱으로 보낸다.
  static Future<void> openSettings() async {
    if (!isSupported) return;
    await _method.invokeMethod('openSettings');
  }

  static NowPlaying? _parse(Object? event) {
    if (event == null) return null;
    final map = Map<String, dynamic>.from(event as Map);
    final title = map['title'] as String? ?? '';
    if (title.isEmpty) return null;
    return NowPlaying(
      title: title,
      artist: map['artist'] as String? ?? '알 수 없는 아티스트',
      albumArtUrl: null,
      source: MusicSource.appleMusic,
      isPlaying: map['isPlaying'] as bool? ?? false,
      updatedAt: DateTime.now(),
    );
  }

  /// 기본 음악 앱의 재생 상태 스트림
  static Stream<NowPlaying?> nowPlayingStream() {
    if (!isSupported) return const Stream.empty();
    return _events.receiveBroadcastStream().map(_parse);
  }

  static Future<NowPlaying?> current() async {
    if (!isSupported) return null;
    final raw = await _method.invokeMethod<Map<Object?, Object?>>('current');
    return _parse(raw);
  }
}
