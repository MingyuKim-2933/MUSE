import 'song.dart';

/// 플레이리스트 공개 범위.
///
/// 저장값(wire)은 Supabase playlists.visibility 컬럼과 1:1로 맞춘다.
enum PlaylistVisibility {
  private('private', '나만 보기', '🔒'),
  friends('friends', '친구 공개', '👥'),
  public('public', '전체 공개', '🌐');

  const PlaylistVisibility(this.wire, this.label, this.icon);

  final String wire;
  final String label;
  final String icon;

  static PlaylistVisibility fromWire(String? value) =>
      PlaylistVisibility.values.firstWhere(
        (v) => v.wire == value,
        orElse: () => PlaylistVisibility.private,
      );

  /// 둘러보기(공개·친구 탭)에 노출되는지 여부
  bool get isShared => this != PlaylistVisibility.private;
}

class Playlist {
  final String id;
  final String title;
  final String ownerId;
  final String ownerNickname;
  final String emoji; // 커버 대신 쓰는 이모지
  final List<Song> songs;
  final int likeCount;
  final int forkCount; // 퍼가요 수
  final bool likedByMe;
  final String? forkedFromTitle; // 퍼온 플레이리스트 원본 제목
  final int sortOrder; // 내 플레이리스트 수동 정렬 순서
  final PlaylistVisibility visibility;
  final DateTime updatedAt;

  const Playlist({
    required this.id,
    required this.title,
    required this.ownerId,
    required this.ownerNickname,
    this.emoji = '🎵',
    this.songs = const [],
    this.likeCount = 0,
    this.forkCount = 0,
    this.likedByMe = false,
    this.forkedFromTitle,
    this.sortOrder = 0,
    this.visibility = PlaylistVisibility.private,
    required this.updatedAt,
  });

  Playlist copyWith({
    String? title,
    String? emoji,
    List<Song>? songs,
    int? likeCount,
    int? forkCount,
    bool? likedByMe,
    int? sortOrder,
    PlaylistVisibility? visibility,
    DateTime? updatedAt,
  }) =>
      Playlist(
        id: id,
        title: title ?? this.title,
        ownerId: ownerId,
        ownerNickname: ownerNickname,
        emoji: emoji ?? this.emoji,
        songs: songs ?? this.songs,
        likeCount: likeCount ?? this.likeCount,
        forkCount: forkCount ?? this.forkCount,
        likedByMe: likedByMe ?? this.likedByMe,
        forkedFromTitle: forkedFromTitle,
        sortOrder: sortOrder ?? this.sortOrder,
        visibility: visibility ?? this.visibility,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'ownerId': ownerId,
        'ownerNickname': ownerNickname,
        'emoji': emoji,
        'songs': songs.map((s) => s.toJson()).toList(),
        'likeCount': likeCount,
        'forkCount': forkCount,
        'likedByMe': likedByMe,
        'forkedFromTitle': forkedFromTitle,
        'sortOrder': sortOrder,
        'visibility': visibility.wire,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Playlist.fromJson(Map<String, dynamic> json) => Playlist(
        id: json['id'] as String,
        title: json['title'] as String,
        ownerId: json['ownerId'] as String,
        ownerNickname: json['ownerNickname'] as String,
        emoji: json['emoji'] as String? ?? '🎵',
        songs: (json['songs'] as List? ?? [])
            .map((s) => Song.fromJson(Map<String, dynamic>.from(s as Map)))
            .toList(),
        likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
        forkCount: (json['forkCount'] as num?)?.toInt() ?? 0,
        likedByMe: json['likedByMe'] as bool? ?? false,
        forkedFromTitle: json['forkedFromTitle'] as String?,
        sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
        visibility: PlaylistVisibility.fromWire(json['visibility'] as String?),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
}
