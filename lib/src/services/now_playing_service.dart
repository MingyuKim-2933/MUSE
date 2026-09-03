import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/demo_config.dart';
import '../config/supabase_config.dart';
import '../models/track.dart';
import 'apple_music_channel.dart';
import 'media_session_channel.dart';
import 'spotify_api.dart';
import 'spotify_auth.dart';

/// 내 "지금 듣는 중" 상태를 통합 관리한다.
///
/// 우선순위:
/// 1. (Android) 기기 내 음악 앱의 MediaSession — 멜론/지니/FLO/유튜브뮤직/스포티파이 전부 감지
/// 2. (iOS) 기본 음악 앱(Apple Music) — iOS 는 서드파티 앱 재생 정보를 읽는
///    API 자체가 없어 시스템이 열어주는 기본 음악 앱만 잡힌다
/// 3. Spotify Web API 폴링 — 모든 플랫폼에서 동작
class NowPlayingService extends ChangeNotifier {
  NowPlayingService(SpotifyAuth auth) : _spotify = SpotifyApi(auth), _auth = auth;

  final SpotifyApi _spotify;
  final SpotifyAuth _auth;

  NowPlaying? _mine;
  NowPlaying? get mine => _mine;

  bool _spotifyConnected = false;
  bool get spotifyConnected => _spotifyConnected;

  bool _androidPermissionGranted = false;
  bool get androidPermissionGranted => _androidPermissionGranted;

  AppleMusicPermission _appleMusicPermission = AppleMusicPermission.notDetermined;
  AppleMusicPermission get appleMusicPermission => _appleMusicPermission;

  StreamSubscription<NowPlaying?>? _nativeSub;
  StreamSubscription<NowPlaying?>? _appleMusicSub;
  Timer? _spotifyTimer;
  NowPlaying? _fromNative;
  NowPlaying? _fromAppleMusic;
  NowPlaying? _fromSpotify;

  Future<void> start() async {
    if (DemoConfig.enabled) {
      // 데모: 친구(지우)와 같은 곡을 듣는 상황을 연출
      _mine = NowPlaying(
        title: 'Supernova',
        artist: 'aespa',
        albumArtUrl:
            'https://is1-ssl.mzstatic.com/image/thumb/Music221/v4/2b/9b/4e/2b9b4ef2-85f3-1880-934f-9a45f8480cfb/888735947483.png/600x600bb.jpg',
        // iOS 에서는 유튜브 뮤직이 잡힐 수 없다. 스토어 스크린샷이 실제
        // 동작과 어긋나지 않도록 플랫폼에 맞는 소스를 쓴다.
        source: AppleMusicChannel.isSupported
            ? MusicSource.appleMusic
            : MusicSource.youtubeMusic,
        isPlaying: true,
        updatedAt: DateTime.now(),
      );
      notifyListeners();
      return;
    }
    _spotifyConnected = await _auth.isConnected;

    if (MediaSessionChannel.isSupported) {
      _androidPermissionGranted = await MediaSessionChannel.hasPermission();
      // 권한이 있는데 서비스가 안 붙어 있으면 네이티브가 재바인딩을 요청한다.
      // 앱 업데이트 직후 시스템이 리스너를 다시 붙이지 않는 경우가 있다.
      if (_androidPermissionGranted) await MediaSessionChannel.isServiceRunning();
      _nativeSub = MediaSessionChannel.nowPlayingStream().listen((np) {
        _fromNative = np;
        _recompute();
      });
    }

    if (AppleMusicChannel.isSupported) {
      _appleMusicPermission = await AppleMusicChannel.permission();
      if (_appleMusicPermission.isGranted) _listenAppleMusic();
    }

    _spotifyTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _pollSpotify(),
    );
    await _pollSpotify();
    notifyListeners();
  }

  void _listenAppleMusic() {
    _appleMusicSub?.cancel();
    _appleMusicSub = AppleMusicChannel.nowPlayingStream().listen((np) {
      _fromAppleMusic = np;
      _recompute();
    });
  }

  /// 설정 화면에서 "Apple Music 연결"을 눌렀을 때 호출한다.
  Future<AppleMusicPermission> connectAppleMusic() async {
    if (!AppleMusicChannel.isSupported) return AppleMusicPermission.denied;
    _appleMusicPermission = await AppleMusicChannel.requestPermission();
    if (_appleMusicPermission.isGranted) {
      _listenAppleMusic();
      _fromAppleMusic = await AppleMusicChannel.current();
      _recompute();
    }
    notifyListeners();
    return _appleMusicPermission;
  }

  Future<void> refreshConnections() async {
    _spotifyConnected = await _auth.isConnected;
    if (MediaSessionChannel.isSupported) {
      _androidPermissionGranted = await MediaSessionChannel.hasPermission();
      if (_androidPermissionGranted) await MediaSessionChannel.isServiceRunning();
    }
    if (AppleMusicChannel.isSupported) {
      _appleMusicPermission = await AppleMusicChannel.permission();
      if (_appleMusicPermission.isGranted) {
        _listenAppleMusic();
        _fromAppleMusic = await AppleMusicChannel.current();
      }
    }
    await _pollSpotify();
    notifyListeners();
  }

  Future<void> _pollSpotify() async {
    if (!_spotifyConnected) return;
    try {
      _fromSpotify = await _spotify.fetchNowPlaying();
    } catch (_) {
      // 네트워크 오류는 조용히 넘어가고 다음 폴링에서 재시도
    }
    _recompute();
  }

  void _recompute() {
    // 실제 재생 중인 소스를 우선, 그다음 최신 업데이트 순
    final candidates =
        [_fromNative, _fromAppleMusic, _fromSpotify].whereType<NowPlaying>();
    NowPlaying? best;
    for (final c in candidates) {
      if (best == null) {
        best = c;
        continue;
      }
      if (c.isPlaying && !best.isPlaying) {
        best = c;
      } else if (c.isPlaying == best.isPlaying &&
          c.updatedAt.isAfter(best.updatedAt)) {
        best = c;
      }
    }
    final changed = best?.toString() != _mine?.toString() ||
        best?.isPlaying != _mine?.isPlaying;
    _mine = best;
    notifyListeners();
    if (changed) _uploadMine();
  }

  /// 내 감상 상태를 서버에 업로드 → 친구들의 피드에 표시된다
  ///
  /// Android 의 기기 감지분은 알림 리스너 서비스가 직접 올린다. 앱이 죽어도
  /// 공유가 이어지게 하려고 그쪽으로 옮겼기 때문이다. 여기서 또 올리면
  /// 같은 값을 두 번 쓰게 되므로 건너뛴다.
  Future<void> _uploadMine() async {
    final np = _mine;
    if (np == null || !SupabaseConfig.isConfigured) return;
    if (identical(np, _fromNative)) return;
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await client.from('now_playing').upsert({
        'user_id': uid,
        'title': np.title,
        'artist': np.artist,
        'source': np.source.name,
        'is_playing': np.isPlaying,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      await _recordHistory(client, uid, np);
    } catch (_) {
      // 업로드 실패는 조용히 무시 — 다음 상태 변화 때 재시도
    }
  }

  String? _lastHistoryKey;

  /// 감상 히스토리 기록 — 같은 곡의 일시정지/재개는 중복 기록하지 않는다
  Future<void> _recordHistory(
      SupabaseClient client, String uid, NowPlaying np) async {
    if (!np.isPlaying) return;
    final key = '${np.title}|${np.artist}';
    if (key == _lastHistoryKey) return;
    _lastHistoryKey = key;
    await client.from('listening_history').insert({
      'user_id': uid,
      'title': np.title,
      'artist': np.artist,
      'source': np.source.name,
    });
  }

  @override
  void dispose() {
    _nativeSub?.cancel();
    _appleMusicSub?.cancel();
    _spotifyTimer?.cancel();
    super.dispose();
  }
}
