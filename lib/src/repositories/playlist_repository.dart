import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../config/demo_config.dart';
import '../models/playlist.dart';
import '../models/song.dart';

/// 플레이리스트 데이터 소스.
///
/// 내 플레이리스트는 기기 로컬(SharedPreferences)에 저장하고,
/// "둘러보기"(다른 사람 플레이리스트)·좋아요·퍼가기 집계는
/// 백엔드가 붙기 전까지 목업으로 동작한다.
abstract class PlaylistRepository {
  /// 내 플레이리스트 (수동 정렬 순서 반영)
  Future<List<Playlist>> fetchMyPlaylists();

  /// 둘러보기 > 공개 — 전체 공개 플레이리스트. 좋아요 많은 순, [query]로 제목 검색
  Future<List<Playlist>> fetchExplore({String? query});

  /// 둘러보기 > 친구 — 친구가 공개(친구 공개/전체 공개)한 플레이리스트
  Future<List<Playlist>> fetchFriendsPlaylists({String? query});

  Future<Playlist> createPlaylist({
    required String title,
    required String emoji,
    required String ownerId,
    required String ownerNickname,
    PlaylistVisibility visibility = PlaylistVisibility.private,
  });
  Future<void> deletePlaylist(String id);

  /// 이름/이모지/공개 범위 변경
  Future<Playlist> updatePlaylist(String id,
      {String? title, String? emoji, PlaylistVisibility? visibility});

  /// 내 플레이리스트 수동 정렬 (표시 순서대로 id 목록 전달)
  Future<void> reorderMyPlaylists(List<String> orderedIds);

  Future<Playlist> addSong(String playlistId, Song song);
  Future<Playlist> removeSong(String playlistId, int trackId);

  /// 곡 순서 변경 (표시 순서대로 trackId 목록 전달)
  Future<Playlist> reorderSongs(String playlistId, List<int> orderedTrackIds);

  /// 좋아요 토글. 토글 후 상태 반환.
  Future<Playlist> toggleLike(Playlist playlist);

  /// 다른 사람 플레이리스트를 내 플레이리스트로 퍼가기(포크).
  Future<Playlist> fork(Playlist source,
      {required String myId, required String myNickname});
}

class LocalPlaylistRepository implements PlaylistRepository {
  static const _kMine = 'playlists_mine';
  static const _kLiked = 'playlists_liked_ids';

  int _seq = 0;

  Future<List<Playlist>> _loadMine(SharedPreferences prefs) async {
    final raw = prefs.getString(_kMine);
    if (raw == null) return DemoConfig.enabled ? _demoMine() : [];
    return (jsonDecode(raw) as List)
        .map((p) => Playlist.fromJson(Map<String, dynamic>.from(p as Map)))
        .toList();
  }

  Future<void> _saveMine(SharedPreferences prefs, List<Playlist> lists) async {
    await prefs.setString(
        _kMine, jsonEncode(lists.map((p) => p.toJson()).toList()));
  }

  @override
  Future<List<Playlist>> fetchMyPlaylists() async {
    final prefs = await SharedPreferences.getInstance();
    final mine = await _loadMine(prefs);
    mine.sort((a, b) => a.sortOrder != b.sortOrder
        ? a.sortOrder.compareTo(b.sortOrder)
        : b.updatedAt.compareTo(a.updatedAt));
    return mine;
  }

  @override
  Future<Playlist> updatePlaylist(String id,
      {String? title, String? emoji, PlaylistVisibility? visibility}) async {
    return _update(id, (p) => p.copyWith(
          title: title,
          emoji: emoji,
          visibility: visibility,
          updatedAt: DateTime.now(),
        ));
  }

  @override
  Future<void> reorderMyPlaylists(List<String> orderedIds) async {
    final prefs = await SharedPreferences.getInstance();
    final mine = await _loadMine(prefs);
    for (var i = 0; i < mine.length; i++) {
      final order = orderedIds.indexOf(mine[i].id);
      mine[i] = mine[i].copyWith(sortOrder: order == -1 ? 999 : order);
    }
    await _saveMine(prefs, mine);
  }

  @override
  Future<Playlist> reorderSongs(
      String playlistId, List<int> orderedTrackIds) async {
    return _update(playlistId, (p) {
      final songs = [...p.songs]..sort((a, b) => orderedTrackIds
          .indexOf(a.trackId)
          .compareTo(orderedTrackIds.indexOf(b.trackId)));
      return p.copyWith(songs: songs, updatedAt: DateTime.now());
    });
  }

  @override
  Future<Playlist> createPlaylist({
    required String title,
    required String emoji,
    required String ownerId,
    required String ownerNickname,
    PlaylistVisibility visibility = PlaylistVisibility.private,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final mine = await _loadMine(prefs);
    final playlist = Playlist(
      id: 'local:${DateTime.now().millisecondsSinceEpoch}:${_seq++}',
      title: title,
      ownerId: ownerId,
      ownerNickname: ownerNickname,
      emoji: emoji,
      visibility: visibility,
      updatedAt: DateTime.now(),
    );
    mine.add(playlist);
    await _saveMine(prefs, mine);
    return playlist;
  }

  @override
  Future<void> deletePlaylist(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final mine = await _loadMine(prefs);
    mine.removeWhere((p) => p.id == id);
    await _saveMine(prefs, mine);
  }

  @override
  Future<Playlist> addSong(String playlistId, Song song) async {
    return _update(playlistId, (p) {
      if (p.songs.any((s) => s.trackId == song.trackId)) return p;
      return p.copyWith(
        songs: [...p.songs, song],
        updatedAt: DateTime.now(),
      );
    });
  }

  @override
  Future<Playlist> removeSong(String playlistId, int trackId) async {
    return _update(playlistId, (p) {
      return p.copyWith(
        songs: p.songs.where((s) => s.trackId != trackId).toList(),
        updatedAt: DateTime.now(),
      );
    });
  }

  Future<Playlist> _update(
      String playlistId, Playlist Function(Playlist) transform) async {
    final prefs = await SharedPreferences.getInstance();
    final mine = await _loadMine(prefs);
    final index = mine.indexWhere((p) => p.id == playlistId);
    if (index == -1) throw Exception('플레이리스트를 찾을 수 없어요');
    mine[index] = transform(mine[index]);
    await _saveMine(prefs, mine);
    return mine[index];
  }

  @override
  Future<Playlist> toggleLike(Playlist playlist) async {
    final prefs = await SharedPreferences.getInstance();
    final liked = (prefs.getStringList(_kLiked) ?? []).toSet();
    final nowLiked = !liked.contains(playlist.id);
    if (nowLiked) {
      liked.add(playlist.id);
    } else {
      liked.remove(playlist.id);
    }
    await prefs.setStringList(_kLiked, liked.toList());
    // 목업: 좋아요 수는 로컬에서만 증감. 백엔드 도입 시 서버 집계로 교체.
    return playlist.copyWith(
      likedByMe: nowLiked,
      likeCount: playlist.likeCount + (nowLiked ? 1 : -1),
    );
  }

  @override
  Future<Playlist> fork(Playlist source,
      {required String myId, required String myNickname}) async {
    final prefs = await SharedPreferences.getInstance();
    final mine = await _loadMine(prefs);
    final forked = Playlist(
      id: 'local:${DateTime.now().millisecondsSinceEpoch}:${_seq++}',
      title: source.title,
      ownerId: myId,
      ownerNickname: myNickname,
      emoji: source.emoji,
      songs: source.songs,
      forkedFromTitle: '${source.ownerNickname}님의 ${source.title}',
      updatedAt: DateTime.now(),
    );
    mine.add(forked);
    await _saveMine(prefs, mine);
    return forked;
  }

  // ── 스크린샷용 데모 플레이리스트 ──

  static List<Playlist> _demoMine() => [
        Playlist(
          id: 'demo:1',
          title: '출근길 텐션업',
          ownerId: 'demo:me',
          ownerNickname: DemoConfig.nickname,
          emoji: '🔥',
          likeCount: 24,
          forkCount: 3,
          visibility: PlaylistVisibility.public,
          updatedAt: DateTime.now().subtract(const Duration(hours: 2)),
          songs: const [
            Song(
              trackId: 1745281749,
              title: 'Supernova',
              artist: 'aespa',
              artworkUrl:
                  'https://is1-ssl.mzstatic.com/image/thumb/Music221/v4/2b/9b/4e/2b9b4ef2-85f3-1880-934f-9a45f8480cfb/888735947483.png/600x600bb.jpg',
            ),
            Song(
              trackId: 1772644601,
              title: 'Whiplash',
              artist: 'aespa',
              artworkUrl:
                  'https://is1-ssl.mzstatic.com/image/thumb/Music221/v4/1a/26/5d/1a265da7-ff45-8df0-ee94-7b79becfc7d9/888735949562.png/600x600bb.jpg',
            ),
            Song(
              trackId: 1773917064,
              title: 'APT.',
              artist: '로제 & Bruno Mars',
              artworkUrl:
                  'https://is1-ssl.mzstatic.com/image/thumb/Music221/v4/d8/3c/e4/d83ce45f-3d8c-ba71-aaec-a98e8eeabe7d/075679628138_cover.jpg/600x600bb.jpg',
            ),
            Song(
              trackId: 1744448416,
              title: 'How Sweet',
              artist: 'NewJeans',
              artworkUrl:
                  'https://is1-ssl.mzstatic.com/image/thumb/Music221/v4/bf/68/ca/bf68ca64-4acd-543f-bc78-455f11f06105/196922889738_Cover.jpg/600x600bb.jpg',
            ),
            Song(
              trackId: 1734500896,
              title: 'Magnetic',
              artist: '아일릿',
              artworkUrl:
                  'https://is1-ssl.mzstatic.com/image/thumb/Music122/v4/3e/49/1e/3e491e43-4961-21ab-2abe-37fb1c0feb40/196922879227_Cover.jpg/600x600bb.jpg',
            ),
            Song(
              trackId: 1762656732,
              title: 'Die With A Smile',
              artist: 'Lady Gaga & Bruno Mars',
              artworkUrl:
                  'https://is1-ssl.mzstatic.com/image/thumb/Music221/v4/11/ae/f2/11aef294-f57c-bab9-c9fc-529162984e62/24UMGIM85348.rgb.jpg/600x600bb.jpg',
            ),
          ],
        ),
        Playlist(
          id: 'demo:2',
          title: '새벽 감성',
          ownerId: 'demo:me',
          ownerNickname: DemoConfig.nickname,
          emoji: '🌙',
          likeCount: 11,
          sortOrder: 1,
          visibility: PlaylistVisibility.friends,
          updatedAt: DateTime.now().subtract(const Duration(days: 1)),
          songs: const [
            Song(
              trackId: 1471938396,
              title: '한 페이지가 될 수 있게',
              artist: 'DAY6',
              artworkUrl:
                  'https://is1-ssl.mzstatic.com/image/thumb/Music124/v4/b3/8f/9d/b38f9d23-d5c3-cde5-92ad-9a8fa6d0a7eb/DAY6_The_Book_of_Us_Gravity_3000x3000.jpg/600x600bb.jpg',
            ),
            Song(
              trackId: 1726888402,
              title: 'Love wins all',
              artist: '아이유',
              artworkUrl:
                  'https://is1-ssl.mzstatic.com/image/thumb/Music126/v4/e3/56/1e/e3561eb5-de12-790d-569b-53fa22e6b491/cover_KM0019422_1.jpg/600x600bb.jpg',
            ),
            Song(
              trackId: 1657231962,
              title: 'Ditto',
              artist: 'NewJeans',
              artworkUrl:
                  'https://is1-ssl.mzstatic.com/image/thumb/Music112/v4/f6/29/42/f629426e-92fe-535c-cbe4-76e70850819b/196922287107_Cover.jpg/600x600bb.jpg',
            ),
            Song(
              trackId: 1570577415,
              title: '너였다면',
              artist: '정승환',
              artworkUrl:
                  'https://is1-ssl.mzstatic.com/image/thumb/Music115/v4/66/4a/11/664a11b9-a062-8685-0787-17dae2bdb03d/8809484115420_Cover.jpg/600x600bb.jpg',
            ),
          ],
        ),
      ];

  // ── 둘러보기 목업 (백엔드 도입 시 서버 데이터로 교체) ──

  @override
  Future<List<Playlist>> fetchExplore({String? query}) async {
    // 내가 전체 공개한 플레이리스트도 둘러보기에 함께 노출한다.
    final prefs = await SharedPreferences.getInstance();
    final myPublic = (await _loadMine(prefs))
        .where((p) => p.visibility == PlaylistVisibility.public);
    return _mockFeed([..._explorePlaylists, ...myPublic], query);
  }

  @override
  Future<List<Playlist>> fetchFriendsPlaylists({String? query}) =>
      _mockFeed(_friendPlaylists, query);

  Future<List<Playlist>> _mockFeed(
      List<Playlist> source, String? query) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final prefs = await SharedPreferences.getInstance();
    final liked = (prefs.getStringList(_kLiked) ?? []).toSet();
    var result = source
        .map((p) => liked.contains(p.id)
            ? p.copyWith(likedByMe: true, likeCount: p.likeCount + 1)
            : p)
        .toList();
    final q = query?.trim().toLowerCase();
    if (q != null && q.isNotEmpty) {
      result = result
          .where((p) =>
              p.title.toLowerCase().contains(q) ||
              p.ownerNickname.toLowerCase().contains(q))
          .toList();
    }
    result.sort((a, b) => b.likeCount.compareTo(a.likeCount));
    return result;
  }

  /// 친구가 "친구 공개"로 올린 목업 플레이리스트
  static final _friendPlaylists = [
    Playlist(
      id: 'friend:1',
      title: '우리끼리 노래방 셋리스트',
      ownerId: 'mock:hyun',
      ownerNickname: '현우',
      emoji: '🎤',
      likeCount: 6,
      visibility: PlaylistVisibility.friends,
      updatedAt: DateTime.now().subtract(const Duration(hours: 5)),
      songs: const [
        Song(trackId: 31, title: '밤편지', artist: '아이유', artworkUrl: null),
        Song(trackId: 32, title: '사건의 지평선', artist: '윤하', artworkUrl: null),
        Song(trackId: 33, title: '너의 밤은 어떠니', artist: '이무진', artworkUrl: null),
      ],
    ),
    Playlist(
      id: 'friend:2',
      title: '드라이브 갈 때',
      ownerId: 'mock:jiwoo',
      ownerNickname: '지우',
      emoji: '🚗',
      likeCount: 14,
      visibility: PlaylistVisibility.friends,
      updatedAt: DateTime.now().subtract(const Duration(days: 2)),
      songs: const [
        Song(trackId: 41, title: 'Ditto', artist: 'NewJeans', artworkUrl: null),
        Song(trackId: 42, title: 'Hype Boy', artist: 'NewJeans', artworkUrl: null),
      ],
    ),
  ];

  static final _explorePlaylists = [
    Playlist(
      id: 'explore:1',
      title: '새벽 감성 발라드',
      ownerId: 'mock:jiwoo',
      ownerNickname: '지우',
      emoji: '🌙',
      likeCount: 128,
      visibility: PlaylistVisibility.public,
      updatedAt: DateTime.now().subtract(const Duration(hours: 3)),
      songs: const [
        Song(
          trackId: 1725572560,
          title: '한 페이지가 될 수 있게',
          artist: 'DAY6',
          artworkUrl:
              'https://is1-ssl.mzstatic.com/image/thumb/Music221/v4/60/22/32/602232a3-5f4d-2b25-a7ac-2807e7e1554e/196922729539_Cover.jpg/600x600bb.jpg',
        ),
        Song(
          trackId: 1440818346,
          title: '너였다면',
          artist: '정승환',
          artworkUrl: null,
        ),
        Song(trackId: 3, title: '무제', artist: 'G-DRAGON', artworkUrl: null),
      ],
    ),
    Playlist(
      id: 'explore:2',
      title: '출근길 텐션업 K-POP',
      ownerId: 'mock:minjun',
      ownerNickname: '민준',
      emoji: '🔥',
      likeCount: 342,
      visibility: PlaylistVisibility.public,
      updatedAt: DateTime.now().subtract(const Duration(hours: 8)),
      songs: const [
        Song(trackId: 11, title: 'Supernova', artist: 'aespa', artworkUrl: null),
        Song(trackId: 12, title: 'APT.', artist: '로제, Bruno Mars', artworkUrl: null),
        Song(trackId: 13, title: 'Magnetic', artist: '아일릿', artworkUrl: null),
        Song(trackId: 14, title: 'How Sweet', artist: 'NewJeans', artworkUrl: null),
      ],
    ),
    Playlist(
      id: 'explore:3',
      title: '공부할 때 듣는 로파이',
      ownerId: 'mock:seoyeon',
      ownerNickname: '서연',
      emoji: '📚',
      likeCount: 87,
      visibility: PlaylistVisibility.public,
      updatedAt: DateTime.now().subtract(const Duration(days: 1)),
      songs: const [
        Song(trackId: 21, title: 'Snowman', artist: 'WYS', artworkUrl: null),
        Song(trackId: 22, title: 'Daydream', artist: 'potsu', artworkUrl: null),
      ],
    ),
  ];
}
