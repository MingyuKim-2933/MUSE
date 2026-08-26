import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/demo_config.dart';
import '../config/supabase_config.dart';
import '../models/track.dart';
import 'media_session_channel.dart';
import 'spotify_api.dart';
import 'spotify_auth.dart';

/// 내 "지금 듣는 중" 상태를 통합 관리한다.
///
/// 우선순위:
/// 1. (Android) 기기 내 음악 앱의 MediaSession — 멜론/지니/FLO/유튜브뮤직/스포티파이 전부 감지
/// 2. Spotify Web API 폴링 — iOS 포함 모든 플랫폼에서 동작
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

  StreamSubscription<NowPlaying?>? _nativeSub;
  Timer? _spotifyTimer;
  NowPlaying? _fromNative;
  NowPlaying? _fromSpotify;

  Future<void> start() async {
    if (DemoConfig.enabled) {
      // 데모: 친구(지우)와 같은 곡을 듣는 상황을 연출
      _mine = NowPlaying(
        title: 'Supernova',
        artist: 'aespa',
        albumArtUrl:
            'https://is1-ssl.mzstatic.com/image/thumb/Music221/v4/2b/9b/4e/2b9b4ef2-85f3-1880-934f-9a45f8480cfb/888735947483.png/600x600bb.jpg',
        source: MusicSource.youtubeMusic,
        isPlaying: true,
        updatedAt: DateTime.now(),
      );
      notifyListeners();
      return;
    }
    _spotifyConnected = await _auth.isConnected;

    if (MediaSessionChannel.isSupported) {
      _androidPermissionGranted = await MediaSessionChannel.hasPermission();
      _nativeSub = MediaSessionChannel.nowPlayingStream().listen((np) {
        _fromNative = np;
        _recompute();
      });
    }

    _spotifyTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _pollSpotify(),
    );
    await _pollSpotify();
    notifyListeners();
  }

  Future<void> refreshConnections() async {
    _spotifyConnected = await _auth.isConnected;
    if (MediaSessionChannel.isSupported) {
      _androidPermissionGranted = await MediaSessionChannel.hasPermission();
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
    final candidates = [_fromNative, _fromSpotify].whereType<NowPlaying>();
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
  Future<void> _uploadMine() async {
    final np = _mine;
    if (np == null || !SupabaseConfig.isConfigured) return;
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
    _spotifyTimer?.cancel();
    super.dispose();
  }
}
