import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/report_reason.dart';
import '../repositories/friends_repository.dart';

/// 사용자 신고 · 차단 시트.
///
/// 플레이리스트 제목과 닉네임이 다른 사용자에게 공개되므로, 불쾌한 콘텐츠를
/// 신고하고 상대를 차단할 수단이 필요하다 (App Store 가이드라인 1.2).
///
/// [playlistId] 를 주면 해당 플레이리스트에 대한 신고로 기록된다.
Future<void> showReportBlockSheet(
  BuildContext context, {
  required String profileId,
  required String nickname,
  String? playlistId,
  VoidCallback? onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF1A1526),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _ReportBlockSheet(
      profileId: profileId,
      nickname: nickname,
      playlistId: playlistId,
      onChanged: onChanged,
    ),
  );
}

class _ReportBlockSheet extends StatelessWidget {
  const _ReportBlockSheet({
    required this.profileId,
    required this.nickname,
    this.playlistId,
    this.onChanged,
  });

  final String profileId;
  final String nickname;
  final String? playlistId;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.flag_outlined, color: Colors.orangeAccent),
            title: const Text('신고하기'),
            subtitle: Text(
              playlistId != null ? '이 플레이리스트를 신고해요' : '$nickname님을 신고해요',
              style: const TextStyle(color: Colors.white38, fontSize: 12),
            ),
            onTap: () async {
              Navigator.of(context).pop();
              await _report(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.block, color: Colors.redAccent),
            title: Text('$nickname님 차단하기'),
            subtitle: const Text(
              '서로의 감상 기록과 플레이리스트가 보이지 않아요',
              style: TextStyle(color: Colors.white38, fontSize: 12),
            ),
            onTap: () async {
              Navigator.of(context).pop();
              await _block(context);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Future<void> _report(BuildContext context) async {
    final repo = context.read<FriendsRepository>();
    final messenger = ScaffoldMessenger.of(context);

    final reason = await showModalBottomSheet<ReportReason>(
      context: context,
      backgroundColor: const Color(0xFF1A1526),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('신고 사유를 골라주세요',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            ),
            for (final r in ReportReason.values)
              ListTile(
                title: Text(r.label),
                onTap: () => Navigator.of(ctx).pop(r),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (reason == null) return;

    try {
      await repo.reportUser(
        profileId: profileId,
        reason: reason,
        playlistId: playlistId,
      );
      messenger.showSnackBar(const SnackBar(
        content: Text('신고가 접수됐어요. 확인 후 조치할게요.'),
      ));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(
        content: Text('신고를 접수하지 못했어요. 잠시 후 다시 시도해 주세요.'),
      ));
    }
  }

  Future<void> _block(BuildContext context) async {
    final repo = context.read<FriendsRepository>();
    final messenger = ScaffoldMessenger.of(context);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1526),
        title: Text('$nickname님을 차단할까요?'),
        content: const Text(
          '서로의 감상 기록과 플레이리스트가 보이지 않고,\n'
          '친구 관계도 끊어져요. 설정에서 차단을 해제할 수 있어요.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('차단'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await repo.blockUser(profileId);
      onChanged?.call();
      messenger.showSnackBar(
        SnackBar(content: Text('$nickname님을 차단했어요')),
      );
    } catch (_) {
      messenger.showSnackBar(const SnackBar(
        content: Text('차단하지 못했어요. 잠시 후 다시 시도해 주세요.'),
      ));
    }
  }
}
