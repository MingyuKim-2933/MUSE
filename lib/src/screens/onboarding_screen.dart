import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/apple_music_channel.dart';
import '../services/media_session_channel.dart';
import '../services/now_playing_service.dart';
import 'invite_friends_screen.dart';

/// 첫 실행 온보딩. 완료하면 다시 보이지 않는다.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  static const _kDone = 'onboarding_done';

  /// 아직 온보딩을 본 적이 없으면 true
  static Future<bool> shouldShow() async {
    final prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool(_kDone) ?? false);
  }

  static Future<void> markDone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kDone, true);
  }

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with WidgetsBindingObserver {
  final _controller = PageController();
  int _page = 0;
  bool _notificationGranted = false;
  AppleMusicPermission _appleMusic = AppleMusicPermission.notDetermined;

  static const _accent = Color(0xFF7C4DFF);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  /// 시스템 설정에서 돌아오면 권한 상태 갱신
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPermission();
  }

  Future<void> _checkPermission() async {
    final granted = await MediaSessionChannel.hasPermission();
    final apple = await AppleMusicChannel.permission();
    if (mounted) {
      setState(() {
        _notificationGranted = granted;
        _appleMusic = apple;
      });
    }
  }

  Future<void> _finish({bool openInvite = false}) async {
    await OnboardingScreen.markDone();
    if (!mounted) return;
    // 권한을 켰다면 곧바로 재생 감지가 시작되도록 갱신
    context.read<NowPlayingService>().refreshConnections();
    Navigator.of(context).pop();
    if (openInvite) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const InviteFriendsScreen()),
      );
    }
  }

  void _next() {
    if (_page == _pages.length - 1) {
      _finish();
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  List<_OnboardingPage> get _pages => [
        _OnboardingPage(
          emoji: '🎧',
          title: '내가 듣는 노래를\n친구들과 실시간으로',
          // iOS 는 다른 앱의 재생 정보를 읽을 수 없다. 감지되지 않는 앱을
          // 나열하면 사실과 달라지므로 플랫폼별로 문구를 나눈다.
          body: AppleMusicChannel.isSupported
              ? 'Apple Music, 스포티파이에서 듣는 곡이\n'
                  '친구 피드에 표시돼요.\n'
                  '친구가 안드로이드라면 멜론·지니·FLO도 보여요.'
              : '멜론, 지니, FLO, 유튜브뮤직, 스포티파이 —\n'
                  '어떤 앱으로 듣든 지금 재생 중인 곡이\n친구 피드에 실시간으로 표시돼요.',
        ),
        const _OnboardingPage(
          emoji: '❤️',
          title: '친구가 듣는 곡에\n하트로 공감해요',
          body: '홈 피드에서 친구들이 지금 뭘 듣는지 보고,\n'
              '하트를 눌러 반응을 보내보세요.\n같은 곡을 들으면 특별한 배너도 떠요!',
        ),
        _OnboardingPage(
          emoji: '🔔',
          title: '재생 감지를 켜주세요',
          body: AppleMusicChannel.isSupported
              ? '음악 앱에서 듣는 곡을 읽으려면\n미디어 접근 권한이 필요해요.\n'
                  '곡 제목·아티스트만 읽어요.'
              : '음악 앱의 재생 정보를 읽으려면\n알림 접근 권한이 필요해요.\n'
                  '곡 제목·아티스트만 읽고, 다른 알림은 보지 않아요.',
          action: switch (defaultTargetPlatform) {
            _ when AppleMusicChannel.isSupported => _appleMusic.isGranted
                ? const _GrantedBadge()
                : FilledButton.icon(
                    onPressed: () async {
                      if (_appleMusic.needsSettings) {
                        await AppleMusicChannel.openSettings();
                      } else {
                        await context
                            .read<NowPlayingService>()
                            .connectAppleMusic();
                        await _checkPermission();
                      }
                    },
                    style: FilledButton.styleFrom(backgroundColor: _accent),
                    icon: const Icon(Icons.library_music_outlined),
                    label: Text(_appleMusic.needsSettings
                        ? '설정에서 허용하기'
                        : 'Apple Music 연결하기'),
                  ),
            _ when MediaSessionChannel.isSupported => _notificationGranted
                ? const _GrantedBadge()
                : FilledButton.icon(
                    onPressed: MediaSessionChannel.openPermissionSettings,
                    style: FilledButton.styleFrom(backgroundColor: _accent),
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: const Text('알림 접근 허용하기'),
                  ),
            _ => null,
          },
        ),
        const _OnboardingPage(
          emoji: '🤝',
          title: '친구를 추가하면\n피드가 채워져요',
          body: '연락처·닉네임·친구 코드로 친구 요청을 보내고,\n'
              '상대가 수락하면 서로의 음악이 공유돼요.',
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final pages = _pages;
    final isLast = _page == pages.length - 1;

    return Scaffold(
      backgroundColor: const Color(0xFF0E0B16),
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _finish(),
                child: const Text('건너뛰기',
                    style: TextStyle(color: Colors.white54)),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (i) => setState(() => _page = i),
                children: pages,
              ),
            ),
            // 페이지 인디케이터
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < pages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _page ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page ? _accent : Colors.white24,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: _next,
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        isLast ? '시작하기' : '다음',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  if (isLast)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: TextButton(
                        onPressed: () => _finish(openInvite: true),
                        child: const Text('바로 친구 추가하러 가기 →'),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.emoji,
    required this.title,
    required this.body,
    this.action,
  });

  final String emoji;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 72)),
          const SizedBox(height: 28),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 14,
              height: 1.6,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 24),
            action!,
          ],
        ],
      ),
    );
  }
}

class _GrantedBadge extends StatelessWidget {
  const _GrantedBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1DB954).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle, color: Color(0xFF1DB954), size: 18),
          SizedBox(width: 6),
          Text('알림 접근 허용 완료!',
              style: TextStyle(
                  color: Color(0xFF1DB954), fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
