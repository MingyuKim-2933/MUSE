import '../models/friend.dart';
import '../models/friend_group.dart';
import '../models/friend_request.dart';
import '../models/report_reason.dart';
import '../models/reaction.dart';
import '../models/track.dart';
import '../models/user_search_result.dart';
import '../services/contacts_service.dart';

/// 연락처 ↔ 앱 사용자 매칭 결과
class ContactMatch {
  final PhoneContact contact;
  final bool isAppUser;
  final String? profileId; // 매칭된 앱 사용자의 프로필 ID (서버 매칭 시)

  const ContactMatch({
    required this.contact,
    required this.isAppUser,
    this.profileId,
  });
}

/// 친구 피드 데이터 소스.
///
/// 지금은 목업 구현만 있고, 백엔드(Firebase/자체 서버)가 준비되면
/// 이 인터페이스를 구현한 원격 리포지토리로 교체한다.
abstract class FriendsRepository {
  Future<List<Friend>> fetchFriends();

  /// 연락처 목록을 서버에 보내 앱 사용자인지 매칭.
  /// (실서비스에서는 전화번호를 해시해서 전송할 것)
  Future<List<ContactMatch>> matchContacts(List<PhoneContact> contacts);

  /// 앱을 쓰고 있는 연락처에게 친구 요청 보내기
  Future<void> addFriend(ContactMatch match);

  /// 프로필 ID로 친구 요청 보내기 (코드/닉네임 검색 결과용)
  Future<void> addFriendById(String profileId);

  // ── 친구 요청 ──────────────────────────────────────────

  /// 내가 받은 친구 요청 (대기 중, 최신순)
  Future<List<FriendRequest>> fetchFriendRequests();

  /// 요청 수락 → 서로 친구가 된다
  Future<void> acceptFriendRequest(String requesterId);

  /// 요청 거절
  Future<void> declineFriendRequest(String requesterId);

  /// 친구 삭제 (양방향 관계 해제)
  Future<void> removeFriend(String friendId);

  /// 사용자 차단. 차단하면 서로의 감상·플레이리스트가 보이지 않고
  /// 친구 관계도 끊긴다.
  Future<void> blockUser(String profileId);

  Future<void> unblockUser(String profileId);

  /// 내가 차단한 사용자 id 목록
  Future<Set<String>> fetchBlockedIds();

  /// 신고 접수. [playlistId] 를 주면 해당 플레이리스트 신고로 기록된다.
  Future<void> reportUser({
    required String profileId,
    required ReportReason reason,
    String? detail,
    String? playlistId,
  });

  /// 내 친구 코드
  Future<String?> myFriendCode();

  /// 닉네임(부분 일치) 또는 친구 코드(정확히 일치)로 사용자 검색
  Future<List<UserSearchResult>> searchUsers(String query);

  /// 내 전화번호 등록 여부 (등록해야 친구들이 나를 찾을 수 있다)
  Future<bool> isMyPhoneRegistered();

  /// 내 전화번호(E.164)를 해시로 등록
  Future<void> registerMyPhone(String e164);

  /// 친구에게 이모지 반응 보내기
  Future<void> sendReaction({
    required String toUserId,
    String emoji,
    String? trackTitle,
  });

  /// 내가 받은 반응 목록 (최신순)
  Future<List<Reaction>> fetchReceivedReactions();

  // ── 친구 그룹 ──────────────────────────────────────────

  Future<List<FriendGroup>> fetchGroups();
  Future<FriendGroup> createGroup({required String name, required String emoji});
  Future<void> deleteGroup(String groupId);

  /// 그룹 멤버를 [friendIds]로 통째로 교체
  Future<void> setGroupMembers(String groupId, Set<String> friendIds);
}

class MockFriendsRepository implements FriendsRepository {
  @override
  Future<List<Friend>> fetchFriends() async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final now = DateTime.now();
    return [
      Friend(
        id: '1',
        nickname: '지우',
        emoji: '🐰',
        nowPlaying: NowPlaying(
          title: 'Supernova',
          artist: 'aespa',
          albumArtUrl:
              'https://is1-ssl.mzstatic.com/image/thumb/Music221/v4/2b/9b/4e/2b9b4ef2-85f3-1880-934f-9a45f8480cfb/888735947483.png/600x600bb.jpg',
          source: MusicSource.melon,
          isPlaying: true,
          updatedAt: now.subtract(const Duration(minutes: 1)),
        ),
      ),
      Friend(
        id: '2',
        nickname: '민준',
        emoji: '🔥',
        nowPlaying: NowPlaying(
          title: 'Die With A Smile',
          artist: 'Lady Gaga, Bruno Mars',
          albumArtUrl:
              'https://is1-ssl.mzstatic.com/image/thumb/Music221/v4/11/ae/f2/11aef294-f57c-bab9-c9fc-529162984e62/24UMGIM85348.rgb.jpg/600x600bb.jpg',
          source: MusicSource.spotify,
          isPlaying: true,
          updatedAt: now.subtract(const Duration(minutes: 3)),
        ),
      ),
      Friend(
        id: '3',
        nickname: '서연',
        emoji: '🌙',
        nowPlaying: NowPlaying(
          title: '한 페이지가 될 수 있게',
          artist: 'DAY6',
          albumArtUrl:
              'https://is1-ssl.mzstatic.com/image/thumb/Music124/v4/b3/8f/9d/b38f9d23-d5c3-cde5-92ad-9a8fa6d0a7eb/DAY6_The_Book_of_Us_Gravity_3000x3000.jpg/600x600bb.jpg',
          source: MusicSource.youtubeMusic,
          isPlaying: false,
          updatedAt: now.subtract(const Duration(hours: 2)),
        ),
      ),
      Friend(
        id: '4',
        nickname: '하준',
        emoji: '🎧',
        nowPlaying: NowPlaying(
          title: 'APT.',
          artist: '로제, Bruno Mars',
          albumArtUrl:
              'https://is1-ssl.mzstatic.com/image/thumb/Music221/v4/d8/3c/e4/d83ce45f-3d8c-ba71-aaec-a98e8eeabe7d/075679628138_cover.jpg/600x600bb.jpg',
          source: MusicSource.flo,
          isPlaying: false,
          updatedAt: now.subtract(const Duration(hours: 5)),
        ),
      ),
      const Friend(id: '5', nickname: '유나', emoji: '🫧'),
      ..._added,
    ].where((f) => !_removed.contains(f.id)).toList();
  }

  final List<Friend> _added = [];
  final Set<String> _removed = {};

  final _blocked = <String>{};

  @override
  Future<void> blockUser(String profileId) async {
    _blocked.add(profileId);
    await removeFriend(profileId);
  }

  @override
  Future<void> unblockUser(String profileId) async {
    _blocked.remove(profileId);
  }

  @override
  Future<Set<String>> fetchBlockedIds() async => {..._blocked};

  @override
  Future<void> reportUser({
    required String profileId,
    required ReportReason reason,
    String? detail,
    String? playlistId,
  }) async {
    // 목업: 서버가 없을 때는 접수만 받은 척한다.
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }

  @override
  Future<void> removeFriend(String friendId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    _removed.add(friendId);
    _added.removeWhere((f) => f.id == friendId);
  }

  @override
  Future<List<ContactMatch>> matchContacts(List<PhoneContact> contacts) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    // 목업: 전화번호 숫자 합이 3의 배수면 앱 사용자라고 가정.
    // 실제로는 번호 해시를 서버로 보내 가입자와 매칭한다.
    return [
      for (final c in contacts)
        ContactMatch(
          contact: c,
          isAppUser: c.phone.runes
                      .where((r) => r >= 0x30 && r <= 0x39)
                      .fold<int>(0, (sum, r) => sum + (r - 0x30)) %
                  3 ==
              0,
        ),
    ];
  }

  @override
  Future<void> addFriend(ContactMatch match) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    _added.add(Friend(
      id: 'contact:${match.contact.phone}',
      nickname: match.contact.name,
      emoji: '🎵',
    ));
  }

  @override
  Future<void> addFriendById(String profileId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    _added.add(Friend(id: profileId, nickname: '새 친구', emoji: '🎧'));
  }

  final List<FriendRequest> _requests = [
    FriendRequest(
      requesterId: 'mock:soyeon',
      nickname: '소연',
      emoji: '🌸',
      createdAt: DateTime.now().subtract(const Duration(minutes: 10)),
    ),
  ];

  @override
  Future<List<FriendRequest>> fetchFriendRequests() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return List.of(_requests);
  }

  @override
  Future<void> acceptFriendRequest(String requesterId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final i = _requests.indexWhere((r) => r.requesterId == requesterId);
    if (i == -1) return;
    final r = _requests.removeAt(i);
    _added.add(Friend(id: r.requesterId, nickname: r.nickname, emoji: r.emoji));
  }

  @override
  Future<void> declineFriendRequest(String requesterId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    _requests.removeWhere((r) => r.requesterId == requesterId);
  }

  @override
  Future<String?> myFriendCode() async => 'MUSE01';

  @override
  Future<List<UserSearchResult>> searchUsers(String query) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    const pool = [
      UserSearchResult(
          id: 'mock:u1', nickname: '지우', emoji: '🐰', friendCode: 'JIWOO1'),
      UserSearchResult(
          id: 'mock:u2', nickname: '민준', emoji: '🔥', friendCode: 'MJ2024'),
    ];
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    return pool
        .where((u) =>
            u.nickname.toLowerCase().contains(q) ||
            u.friendCode.toLowerCase() == q)
        .toList();
  }

  bool _phoneRegistered = false;

  @override
  Future<bool> isMyPhoneRegistered() async => _phoneRegistered;

  @override
  Future<void> registerMyPhone(String e164) async {
    _phoneRegistered = true;
  }

  @override
  Future<void> sendReaction({
    required String toUserId,
    String emoji = '❤️',
    String? trackTitle,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }

  @override
  Future<List<Reaction>> fetchReceivedReactions() async {
    final now = DateTime.now();
    return [
      Reaction(
        id: 'mock:1',
        fromNickname: '지우',
        emoji: '❤️',
        trackTitle: 'Supernova',
        createdAt: now.subtract(const Duration(minutes: 5)),
      ),
      Reaction(
        id: 'mock:2',
        fromNickname: '민준',
        emoji: '💜',
        trackTitle: 'Die With A Smile',
        createdAt: now.subtract(const Duration(minutes: 42)),
      ),
      Reaction(
        id: 'mock:3',
        fromNickname: '서연',
        emoji: '🔥',
        trackTitle: 'APT.',
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
      Reaction(
        id: 'mock:4',
        fromNickname: '하준',
        emoji: '🎧',
        createdAt: now.subtract(const Duration(hours: 8)),
      ),
    ];
  }

  final List<FriendGroup> _groups = [];
  int _groupSeq = 0;

  @override
  Future<List<FriendGroup>> fetchGroups() async => List.of(_groups);

  @override
  Future<FriendGroup> createGroup({
    required String name,
    required String emoji,
  }) async {
    final group = FriendGroup(
      id: 'mock:group:${_groupSeq++}',
      name: name,
      emoji: emoji,
    );
    _groups.add(group);
    return group;
  }

  @override
  Future<void> deleteGroup(String groupId) async {
    _groups.removeWhere((g) => g.id == groupId);
  }

  @override
  Future<void> setGroupMembers(String groupId, Set<String> friendIds) async {
    final i = _groups.indexWhere((g) => g.id == groupId);
    if (i != -1) _groups[i] = _groups[i].copyWith(memberIds: friendIds);
  }
}
