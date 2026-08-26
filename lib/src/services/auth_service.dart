import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_naver_login/flutter_naver_login.dart';
import 'package:flutter_naver_login/interface/types/naver_login_status.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart' as kakao;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../config/demo_config.dart';
import '../config/supabase_config.dart';
import '../models/app_user.dart';

/// 로그인 세션 관리.
///
/// 카카오/네이버는 각 공식 SDK로 인증하고, 이메일 가입은 아직 백엔드가 없어
/// 기기 로컬(SharedPreferences)에 계정을 저장하는 목업 구현이다.
/// 백엔드가 붙으면 이메일 계정 저장/검증 부분만 서버 호출로 교체하면 된다.
class AuthService extends ChangeNotifier {
  static const _kSession = 'auth_session';
  static const _kEmailUsers = 'auth_email_users'; // 목업 로컬 계정 DB

  bool get _useSupabase => SupabaseConfig.isConfigured;
  sb.SupabaseClient get _sb => sb.Supabase.instance.client;

  AppUser? _user;
  AppUser? get user => _user;
  bool get isLoggedIn => _user != null;

  bool _initialized = false;
  bool get initialized => _initialized;

  /// 앱 시작 시 저장된 세션 복원
  Future<void> restoreSession() async {
    if (DemoConfig.enabled) {
      _user = const AppUser(
        id: 'demo:me',
        nickname: DemoConfig.nickname,
        provider: AuthProvider.email,
      );
      _initialized = true;
      notifyListeners();
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kSession);
    if (raw != null) {
      try {
        _user = AppUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        await prefs.remove(_kSession);
      }
    }
    _initialized = true;
    notifyListeners();
  }

  // ── 카카오 ──────────────────────────────────────────────

  Future<void> signInWithKakao() async {
    kakao.OAuthToken token;
    if (await kakao.isKakaoTalkInstalled()) {
      try {
        token = await kakao.UserApi.instance.loginWithKakaoTalk();
      } catch (_) {
        // 카카오톡 로그인 취소/실패 시 계정 로그인으로 폴백
        token = await kakao.UserApi.instance.loginWithKakaoAccount();
      }
    } else {
      token = await kakao.UserApi.instance.loginWithKakaoAccount();
    }
    assert(token.accessToken.isNotEmpty);

    final me = await kakao.UserApi.instance.me();
    var userId = 'kakao:${me.id}';

    // 카카오 OIDC 토큰으로 Supabase 세션까지 만든다.
    //
    // 여기서 실패하면 친구·플레이리스트·실시간 피드가 전부 동작하지 않는다.
    // 예전에는 실패를 삼키고 로컬 세션만 만들었는데, 사용자에게는 로그인이
    // 성공한 것처럼 보이면서 서버 기능만 조용히 죽는 상태가 되어 원인을
    // 찾기 어려웠다. 그래서 지금은 그대로 실패시킨다.
    if (_useSupabase) {
      if (token.idToken == null) {
        throw Exception(
          '카카오에서 ID 토큰을 받지 못했어요. '
          '개발자 콘솔에서 OpenID Connect가 켜져 있는지 확인해 주세요.',
        );
      }
      final res = await _sb.auth.signInWithIdToken(
        provider: sb.OAuthProvider.kakao,
        idToken: token.idToken!,
        accessToken: token.accessToken,
      );
      if (res.user == null) {
        throw Exception('서버 로그인에 실패했어요. 잠시 후 다시 시도해 주세요.');
      }
      userId = res.user!.id;
      await _upsertProfile(
        nickname: me.kakaoAccount?.profile?.nickname ?? '카카오 사용자',
        provider: 'kakao',
      );
    }

    await _saveSession(AppUser(
      id: userId,
      nickname: me.kakaoAccount?.profile?.nickname ?? '카카오 사용자',
      provider: AuthProvider.kakao,
      email: me.kakaoAccount?.email,
      profileImageUrl: me.kakaoAccount?.profile?.profileImageUrl,
    ));
  }

  // ── 네이버 ──────────────────────────────────────────────
  // Supabase는 네이버 로그인을 기본 지원하지 않는다.
  // 서버 연동이 필요해지면 Edge Function에서 네이버 토큰 검증 후
  // 커스텀 JWT를 발급하는 방식으로 확장한다. 지금은 로컬 세션만 생성.

  Future<void> signInWithNaver() async {
    final result = await FlutterNaverLogin.logIn();
    if (result.status != NaverLoginStatus.loggedIn || result.account == null) {
      // 네이버는 실패 원인을 errorMessage 문자열로만 알려준다. 배포판에서는
      // 로그를 못 보므로 status까지 함께 노출해야 원인을 좁힐 수 있다.
      final detail = result.errorMessage?.trim();
      throw Exception(
        '네이버 로그인에 실패했어요 (${result.status.name})'
        '${detail == null || detail.isEmpty ? '' : ': $detail'}',
      );
    }
    final account = result.account!;
    await _saveSession(AppUser(
      id: 'naver:${account.id}',
      nickname: account.nickname ?? account.name ?? '네이버 사용자',
      provider: AuthProvider.naver,
      email: account.email,
      profileImageUrl: account.profileImage,
    ));
  }

  // ── 이메일 (로컬 목업) ──────────────────────────────────

  Future<void> signUpWithEmail({
    required String email,
    required String password,
    required String nickname,
  }) async {
    if (_useSupabase) {
      final res = await _sb.auth.signUp(
        email: email,
        password: password,
        data: {'nickname': nickname, 'provider': 'email'},
      );
      if (res.session == null) {
        throw Exception(
            '이메일 인증이 필요해요. 메일함을 확인하거나, Supabase 대시보드에서 '
            'Authentication > Providers > Email > Confirm email을 꺼주세요');
      }
      await _saveSession(AppUser(
        id: res.user!.id,
        nickname: nickname,
        provider: AuthProvider.email,
        email: email,
      ));
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final users = _loadEmailUsers(prefs);
    if (users.containsKey(email)) {
      throw Exception('이미 가입된 이메일이에요');
    }
    users[email] = {
      'passwordHash': _hash(password),
      'nickname': nickname,
    };
    await prefs.setString(_kEmailUsers, jsonEncode(users));
    await _saveSession(AppUser(
      id: 'email:$email',
      nickname: nickname,
      provider: AuthProvider.email,
      email: email,
    ));
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (_useSupabase) {
      final sb.AuthResponse res;
      try {
        res = await _sb.auth.signInWithPassword(
          email: email,
          password: password,
        );
      } on sb.AuthException {
        throw Exception('이메일 또는 비밀번호가 올바르지 않아요');
      }
      final nickname =
          res.user?.userMetadata?['nickname'] as String? ?? 'MUSE 유저';
      await _saveSession(AppUser(
        id: res.user!.id,
        nickname: nickname,
        provider: AuthProvider.email,
        email: email,
      ));
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final users = _loadEmailUsers(prefs);
    final record = users[email];
    if (record == null || record['passwordHash'] != _hash(password)) {
      throw Exception('이메일 또는 비밀번호가 올바르지 않아요');
    }
    await _saveSession(AppUser(
      id: 'email:$email',
      nickname: record['nickname'] as String,
      provider: AuthProvider.email,
      email: email,
    ));
  }

  // ── 로그아웃 ────────────────────────────────────────────

  Future<void> signOut() async {
    switch (_user?.provider) {
      case AuthProvider.kakao:
        try {
          await kakao.UserApi.instance.logout();
        } catch (_) {}
      case AuthProvider.naver:
        try {
          await FlutterNaverLogin.logOut();
        } catch (_) {}
      default:
        break;
    }
    if (_useSupabase) {
      try {
        await _sb.auth.signOut();
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kSession);
    _user = null;
    notifyListeners();
  }

  /// 계정 완전 삭제 (Google Play 요구사항).
  /// 서버에서 auth.users를 지우면 프로필·플레이리스트·친구·반응이 함께 삭제된다.
  Future<void> deleteAccount() async {
    if (!_useSupabase || _sb.auth.currentUser == null) {
      throw Exception('로그인 상태에서만 삭제할 수 있어요');
    }
    await _sb.rpc('delete_my_account');
    await signOut();

    // 이메일 목업 계정 잔여 데이터도 정리
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kEmailUsers);
    await prefs.remove('playlists_mine');
    await prefs.remove('playlists_liked_ids');
  }

  /// Supabase 프로필 upsert (소셜 로그인 시 트리거가 못 채우는 정보 보강)
  Future<void> _upsertProfile({
    required String nickname,
    required String provider,
  }) async {
    final uid = _sb.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await _sb.from('profiles').upsert({
        'id': uid,
        'nickname': nickname,
        'provider': provider,
      });
    } catch (_) {}
  }

  // ── 내부 헬퍼 ───────────────────────────────────────────

  Future<void> _saveSession(AppUser user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSession, jsonEncode(user.toJson()));
    _user = user;
    notifyListeners();
  }

  Map<String, dynamic> _loadEmailUsers(SharedPreferences prefs) {
    final raw = prefs.getString(_kEmailUsers);
    if (raw == null) return {};
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  String _hash(String password) =>
      sha256.convert(utf8.encode('muse:$password')).toString();
}
