import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_naver_login/flutter_naver_login.dart';
import 'package:flutter_naver_login/interface/types/naver_login_status.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart' as kakao;
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../config/demo_config.dart';
import '../config/supabase_config.dart';
import '../models/app_user.dart';
import 'media_session_channel.dart';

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

    // 앱을 다시 열 때마다 갱신한다. supabase_flutter 가 토큰을 자동으로
    // 리프레시하므로, 네이티브가 들고 있는 토큰이 낡아 있을 수 있다.
    if (_user != null) await _syncNativeSession();
  }

  // ── Apple ───────────────────────────────────────────────
  // 가이드라인 4.8: 카카오 같은 제3자 로그인을 쓰면 이름·이메일만 받고,
  // 이메일을 가릴 수 있고, 광고 추적을 하지 않는 로그인을 동등하게 제공해야
  // 한다. Sign in with Apple 이 그 조건을 만족한다.
  //
  // Supabase 에는 Apple 이 준 ID 토큰과, 그 토큰에 해시로 박힌 nonce 의
  // 원문을 넘긴다. Apple 은 이름을 첫 로그인 때만 주고, 실명이라
  // 닉네임으로 쓰지 않는다 — 카카오와 같이 앱에서 닉네임을 직접 정한다.

  Future<void> signInWithApple() async {
    final rawNonce = _randomNonce();
    final credential = await SignInWithApple.getAppleIDCredential(
      scopes: const [AppleIDAuthorizationScopes.email],
      nonce: sha256.convert(utf8.encode(rawNonce)).toString(),
    );

    var userId = 'apple:${credential.userIdentifier}';
    if (_useSupabase) {
      final idToken = credential.identityToken;
      if (idToken == null) {
        throw Exception('Apple에서 인증 토큰을 받지 못했어요. 다시 시도해 주세요.');
      }
      final res = await _sb.auth.signInWithIdToken(
        provider: sb.OAuthProvider.apple,
        idToken: idToken,
        nonce: rawNonce,
      );
      if (res.user == null) {
        throw Exception('서버 로그인에 실패했어요. 잠시 후 다시 시도해 주세요.');
      }
      userId = res.user!.id;
    }

    final nickname = await fetchServerNickname() ?? 'MUSE 유저';
    await _saveSession(AppUser(
      id: userId,
      nickname: nickname,
      provider: AuthProvider.apple,
      email: credential.email ?? (_useSupabase ? _sb.auth.currentUser?.email : null),
    ));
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

    // 네이티브 서비스는 앱과 따로 도므로 토큰을 명시적으로 지워야 한다.
    // 그러지 않으면 로그아웃 뒤에도 계속 올라간다.
    await MediaSessionChannel.clearSession();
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
  ///
  /// 프로필 행은 auth.users 트리거가 이미 만들어 두므로 여기서는 갱신만 한다.
  /// 예전에는 upsert 를 썼는데, upsert 는 INSERT ... ON CONFLICT 로 나가서
  /// INSERT 정책이 없던 시절 통째로 거부됐고 그 실패를 조용히 삼켰다.
  /// 그 결과 카카오 가입자가 전부 기본 닉네임에 머물렀다.
  Future<void> _upsertProfile({
    required String nickname,
    required String provider,
  }) async {
    final uid = _sb.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await _sb.from('profiles').update({
        'nickname': nickname,
        'provider': provider,
      }).eq('id', uid);
    } catch (e) {
      // 프로필 갱신 실패는 로그인 자체를 막을 정도는 아니지만,
      // 조용히 넘기면 닉네임이 기본값에 머무는 걸 아무도 모른다.
      debugPrint('프로필 갱신 실패: $e');
    }
  }

  /// 서버에 저장된 내 닉네임. 소셜 로그인 직후 기본값인지 확인할 때 쓴다.
  Future<String?> fetchServerNickname() async {
    if (!_useSupabase) return _user?.nickname;
    final uid = _sb.auth.currentUser?.id;
    if (uid == null) return null;
    try {
      final row = await _sb
          .from('profiles')
          .select('nickname')
          .eq('id', uid)
          .maybeSingle();
      return row?['nickname'] as String?;
    } catch (e) {
      debugPrint('닉네임 조회 실패: $e');
      return null;
    }
  }

  /// 아직 닉네임을 직접 정하지 않은 계정인지.
  ///
  /// 소셜 로그인은 트리거가 넣은 기본값으로 시작한다. 카카오가 주는 name 은
  /// 실명인 경우가 많아 자동으로 넣지 않으므로, 사용자가 직접 정하게 한다.
  ///
  /// 판단 기준(기본 닉네임 목록)은 DB 의 needs_nickname 함수에 두었다.
  /// 앱 이름이 또 바뀌어 기본값이 늘어나도 재배포 없이 DB 만 고치면 된다.
  Future<bool> needsNickname() async {
    if (!_useSupabase) return false;
    final uid = _sb.auth.currentUser?.id;
    if (uid == null) return false;
    try {
      final result = await _sb.rpc('needs_nickname', params: {'uid': uid});
      return result == true;
    } catch (e) {
      // 조회 실패로 로그인 흐름을 막지는 않는다.
      debugPrint('닉네임 확인 실패: $e');
      return false;
    }
  }

  /// 닉네임 변경. 서버와 로컬 세션을 함께 갱신한다.
  Future<void> updateNickname(String nickname) async {
    final trimmed = nickname.trim();
    if (trimmed.isEmpty) {
      throw Exception('닉네임을 입력해 주세요');
    }
    if (trimmed.characters.length > 12) {
      throw Exception('닉네임은 12자까지 쓸 수 있어요');
    }

    if (_useSupabase) {
      final uid = _sb.auth.currentUser?.id;
      if (uid == null) throw Exception('로그인이 필요해요');
      await _sb.from('profiles').update({'nickname': trimmed}).eq('id', uid);
    }

    final current = _user;
    if (current != null) {
      await _saveSession(current.copyWith(nickname: trimmed));
    }
  }

  // ── 내부 헬퍼 ───────────────────────────────────────────

  Future<void> _saveSession(AppUser user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSession, jsonEncode(user.toJson()));
    _user = user;
    notifyListeners();
    await _syncNativeSession();
  }

  /// 네이티브 알림 리스너에 Supabase 세션을 넘긴다.
  ///
  /// Android 는 앱이 죽은 뒤에도 서비스가 음악을 감지하고 서버에 올린다.
  /// 그 서비스는 Flutter 의 Supabase 클라이언트를 쓸 수 없으므로 토큰을
  /// 따로 넘겨 줘야 한다. 이걸 빠뜨리면 감지는 되는데 아무것도 올라가지
  /// 않는다.
  Future<void> _syncNativeSession() async {
    if (!MediaSessionChannel.isSupported || !_useSupabase) return;
    final session = _sb.auth.currentSession;
    final uid = session?.user.id;
    if (session == null || uid == null) return;
    await MediaSessionChannel.saveSession(
      accessToken: session.accessToken,
      refreshToken: session.refreshToken,
      userId: uid,
      supabaseUrl: SupabaseConfig.url,
      anonKey: SupabaseConfig.publishableKey,
    );
  }

  Map<String, dynamic> _loadEmailUsers(SharedPreferences prefs) {
    final raw = prefs.getString(_kEmailUsers);
    if (raw == null) return {};
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  String _randomNonce([int length = 32]) {
    const chars =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(length, (_) => chars[random.nextInt(chars.length)])
        .join();
  }

  String _hash(String password) =>
      sha256.convert(utf8.encode('muse:$password')).toString();
}
