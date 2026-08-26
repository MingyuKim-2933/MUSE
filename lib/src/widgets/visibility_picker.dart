import 'package:flutter/material.dart';

import '../models/playlist.dart';

/// 공개 범위 뱃지 — 타일/헤더에서 현재 상태를 한눈에 보여준다.
class VisibilityBadge extends StatelessWidget {
  const VisibilityBadge(this.visibility, {super.key, this.compact = false});

  final PlaylistVisibility visibility;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = switch (visibility) {
      PlaylistVisibility.private => Colors.white38,
      PlaylistVisibility.friends => const Color(0xFF7C4DFF),
      PlaylistVisibility.public => const Color(0xFF4DD0A7),
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        compact ? visibility.icon : '${visibility.icon} ${visibility.label}',
        style: TextStyle(color: color, fontSize: 11, height: 1.2),
      ),
    );
  }
}

/// 공개 범위 선택 UI. 생성 다이얼로그와 상세 화면에서 함께 쓴다.
class VisibilitySelector extends StatelessWidget {
  const VisibilitySelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final PlaylistVisibility value;
  final ValueChanged<PlaylistVisibility> onChanged;

  static const _descriptions = {
    PlaylistVisibility.private: '나만 볼 수 있어요',
    PlaylistVisibility.friends: '친구들의 둘러보기에 보여요',
    PlaylistVisibility.public: '누구나 둘러보기에서 볼 수 있어요',
  };

  @override
  Widget build(BuildContext context) {
    return RadioGroup<PlaylistVisibility>(
      groupValue: value,
      onChanged: (picked) {
        if (picked != null) onChanged(picked);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final v in PlaylistVisibility.values)
            RadioListTile<PlaylistVisibility>(
              value: v,
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${v.icon} ${v.label}'),
              subtitle: Text(
                _descriptions[v]!,
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

/// 공개 범위를 바꾸는 바텀시트. 바뀐 값을 돌려주고, 취소하면 null.
Future<PlaylistVisibility?> showVisibilitySheet(
  BuildContext context,
  PlaylistVisibility current,
) {
  return showModalBottomSheet<PlaylistVisibility>(
    context: context,
    backgroundColor: const Color(0xFF1A1526),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('이 플레이리스트 공개 범위',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 8),
            VisibilitySelector(
              value: current,
              onChanged: (v) => Navigator.of(ctx).pop(v),
            ),
          ],
        ),
      ),
    ),
  );
}
