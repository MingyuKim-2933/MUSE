import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/track.dart';

/// Android 전용: 네이티브 MediaSession 리스너와 통신하는 채널.
///
/// 멜론/지니/FLO/유튜브뮤직 등은 공개 API가 없으므로,
/// Android 알림 접근 권한(MediaSessionManager)으로 기기에서 직접
/// "지금 재생 중" 메타데이터를 읽는다. iOS에서는 동작하지 않는다.
class MediaSessionChannel {
  static const _method = MethodChannel('muse/media');
  static const _events = EventChannel('muse/media_events');

  static bool get isSupported => Platform.isAndroid;

  /// 알림 접근 권한이 허용되어 있는지 확인.
  static Future<bool> hasPermission() async {
    if (!isSupported) return false;
    final granted = await _method.invokeMethod<bool>('hasNotificationAccess');
    return granted ?? false;
  }

  /// 시스템 설정의 알림 접근 허용 화면을 연다.
  static Future<void> openPermissionSettings() async {
    if (!isSupported) return;
    await _method.invokeMethod('openNotificationAccessSettings');
  }

  /// 알림 리스너 서비스가 실제로 시스템에 붙어 있는지.
  ///
  /// 권한을 방금 켠 직후에는 아직 바인딩 전일 수 있어 [hasPermission] 과
  /// 결과가 다를 수 있다.
  static Future<bool> isServiceRunning() async {
    if (!isSupported) return false;
    final running = await _method.invokeMethod<bool>('isServiceRunning');
    return running ?? false;
  }

  /// 네이티브 서비스가 서버에 직접 업로드할 수 있도록 세션을 넘긴다.
  ///
  /// 감지는 앱이 죽은 뒤에도 계속되므로, Flutter 의 Supabase 세션을 쓸 수
  /// 없다. 로그인/세션 복원 시점에 토큰을 넘겨 두어야 그 뒤로 올라간다.
  static Future<void> saveSession({
    required String accessToken,
    String? refreshToken,
    required String userId,
    required String supabaseUrl,
    required String anonKey,
  }) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod('saveSession', {
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'userId': userId,
        'supabaseUrl': supabaseUrl,
        'anonKey': anonKey,
      });
    } on PlatformException catch (e) {
      debugPrint('네이티브 세션 저장 실패: ${e.message}');
    }
  }

  /// 로그아웃 시 네이티브 세션을 지운다 (마지막 재생 상태도 내려간다).
  static Future<void> clearSession() async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod('clearSession');
    } on PlatformException catch (e) {
      debugPrint('네이티브 세션 삭제 실패: ${e.message}');
    }
  }

  /// 기기 내 음악 앱들의 재생 상태 스트림.
  static Stream<NowPlaying?> nowPlayingStream() {
    if (!isSupported) return const Stream.empty();
    return _events.receiveBroadcastStream().map((event) {
      if (event == null) return null;
      final map = Map<String, dynamic>.from(event as Map);
      return NowPlaying(
        title: map['title'] as String? ?? '알 수 없는 곡',
        artist: map['artist'] as String? ?? '알 수 없는 아티스트',
        albumArtUrl: null, // 네이티브 아트워크는 추후 바이트 전송으로 확장
        source: MusicSource.fromPackage(map['package'] as String? ?? ''),
        isPlaying: map['isPlaying'] as bool? ?? false,
        updatedAt: DateTime.now(),
      );
    });
  }
}
