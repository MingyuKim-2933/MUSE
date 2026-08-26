import 'dart:io';

import 'package:home_widget/home_widget.dart';

import '../models/friend.dart';

/// Android 홈 화면 위젯에 친구들의 감상 상태를 채운다.
/// 홈 피드를 새로 불러올 때마다 호출된다.
class WidgetService {
  static Future<void> updateFriends(List<Friend> friends) async {
    if (!Platform.isAndroid) return;
    try {
      // 지금 듣는 친구 우선, 그다음 최근에 들은 친구
      final sorted = [...friends]..sort((a, b) {
          int rank(Friend f) {
            final np = f.nowPlaying;
            if (np == null) return 2;
            return np.isPlaying ? 0 : 1;
          }

          final r = rank(a).compareTo(rank(b));
          if (r != 0) return r;
          final at = a.nowPlaying?.updatedAt;
          final bt = b.nowPlaying?.updatedAt;
          if (at == null || bt == null) return 0;
          return bt.compareTo(at);
        });

      final top = sorted.where((f) => f.nowPlaying != null).take(3).toList();
      for (var i = 0; i < 3; i++) {
        final f = i < top.length ? top[i] : null;
        final np = f?.nowPlaying;
        await HomeWidget.saveWidgetData<String?>(
            'name${i + 1}', f?.nickname);
        await HomeWidget.saveWidgetData<String?>(
            'song${i + 1}', np == null ? null : '${np.title} — ${np.artist}');
        await HomeWidget.saveWidgetData<String>(
            'playing${i + 1}', (np?.isPlaying ?? false).toString());
      }
      final now = DateTime.now();
      await HomeWidget.saveWidgetData<String>('updated',
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}');
      await HomeWidget.updateWidget(androidName: 'MuseWidgetProvider');
    } catch (_) {
      // 위젯 갱신 실패는 앱 동작에 영향 주지 않는다
    }
  }
}
