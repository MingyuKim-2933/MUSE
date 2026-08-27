import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/user_search_result.dart';
import '../repositories/friends_repository.dart';
import '../widgets/error_retry.dart';

/// 차단한 사용자 목록 · 차단 해제.
///
/// 차단만 되고 되돌릴 수 없으면 안 되므로 해제 경로를 따로 둔다.
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  List<UserSearchResult> _blocked = [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _failed = false);
    try {
      final repo = context.read<FriendsRepository>();
      final ids = await repo.fetchBlockedIds();
      // 차단 목록은 보통 아주 짧다. 별도 조회 API 대신 id 로 프로필만 가져온다.
      final profiles = <UserSearchResult>[];
      for (final id in ids) {
        final found = await repo.searchUsers(id);
        profiles.addAll(found.where((p) => p.id == id));
      }
      if (!mounted) return;
      setState(() {
        _blocked = profiles;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _unblock(UserSearchResult user) async {
    final repo = context.read<FriendsRepository>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await repo.unblockUser(user.id);
      if (!mounted) return;
      setState(() => _blocked.removeWhere((b) => b.id == user.id));
      messenger.showSnackBar(
        SnackBar(content: Text('${user.nickname}님 차단을 해제했어요')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('차단을 해제하지 못했어요')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('차단한 사용자'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
              ? ErrorRetry(
                  message: '차단 목록을 불러오지 못했어요',
                  onRetry: () {
                    setState(() => _loading = true);
                    _load();
                  },
                )
              : _blocked.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          '차단한 사용자가 없어요.\n\n'
                          '친구 목록이나 플레이리스트에서 상대를 길게 누르면\n'
                          '신고하거나 차단할 수 있어요.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white54, height: 1.6),
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _blocked.length,
                      itemBuilder: (context, i) {
                        final u = _blocked[i];
                        return Card(
                          color: const Color(0xFF1A1526),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Colors.white10,
                              child: Text(u.emoji),
                            ),
                            title: Text(u.nickname),
                            trailing: TextButton(
                              onPressed: () => _unblock(u),
                              child: const Text('차단 해제'),
                            ),
                          ),
                        );
                      },
                    ),
    );
  }
}
