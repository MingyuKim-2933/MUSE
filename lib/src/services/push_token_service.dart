import 'dart:async';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/demo_config.dart';
import '../config/supabase_config.dart';

/// FCM 푸시 토큰을 발급받아 서버(device_tokens)에 등록한다.
/// 서버는 반응·친구 요청이 생기면 이 토큰으로 푸시를 보낸다.
class PushTokenService {
  StreamSubscription<String>? _refreshSub;

  Future<void> register() async {
    if (DemoConfig.enabled || !SupabaseConfig.isConfigured) return;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;

    try {
      final messaging = FirebaseMessaging.instance;
      if (Platform.isIOS) {
        await messaging.requestPermission();
      }
      // Android 13+ 알림 권한은 ReactionNotificationService에서 이미 요청함
      final token = await messaging.getToken();
      if (token != null) await _save(uid, token);

      _refreshSub?.cancel();
      _refreshSub = messaging.onTokenRefresh.listen((t) => _save(uid, t));
    } catch (_) {
      // 푸시 등록 실패는 앱 사용에 지장 없음 — 다음 실행 때 재시도
    }
  }

  Future<void> _save(String uid, String token) async {
    await Supabase.instance.client.from('device_tokens').upsert({
      'user_id': uid,
      'token': token,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  void dispose() {
    _refreshSub?.cancel();
  }
}
