/// 내가 받은 친구 요청 (보낸 사람 프로필 요약)
class FriendRequest {
  final String requesterId;
  final String nickname;
  final String emoji;
  final DateTime createdAt;

  const FriendRequest({
    required this.requesterId,
    required this.nickname,
    required this.emoji,
    required this.createdAt,
  });
}
