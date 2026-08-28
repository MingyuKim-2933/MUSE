import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/demo_config.dart';
import '../services/auth_service.dart';
import '../services/push_token_service.dart';
import '../services/reaction_notification_service.dart';
import 'home_screen.dart';
import 'invite_friends_screen.dart';
import 'nickname_screen.dart';
import 'onboarding_screen.dart';
import 'playlists_screen.dart';
import 'stats_screen.dart';

/// 하단 탭 셸 (홈 / 플레이리스트)
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  final _reactionNotifications = ReactionNotificationService();
  final _pushTokens = PushTokenService();

  @override
  void initState() {
    super.initState();
    _reactionNotifications.start();
    _pushTokens.register();
    _maybeAskNickname();
    _maybeOpenDemoScreen();
  }

  /// 닉네임을 아직 정하지 않았으면 먼저 받는다.
  ///
  /// 소셜 로그인은 서버가 기본 닉네임('MUSE 유저' 등)으로 계정을 만든다.
  /// 그 상태로 두면 친구 목록에서 서로 같은 이름으로만 보인다.
  /// 닉네임을 받은 뒤에 온보딩을 띄운다.
  Future<void> _maybeAskNickname() async {
    if (DemoConfig.enabled) {
      _maybeShowOnboarding();
      return;
    }
    final auth = context.read<AuthService>();
    final needs = await auth.needsNickname();
    if (!mounted) return;

    if (needs) {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => const NicknameScreen(isOnboarding: true),
        ),
      );
      if (!mounted) return;
    }
    _maybeShowOnboarding();
  }

  /// 스토어 스크린샷용: 지정된 화면으로 바로 이동한다.
  void _maybeOpenDemoScreen() {
    if (!DemoConfig.enabled) return;
    final target = DemoConfig.screen;
    if (target.isEmpty) return;
    if (target == 'playlists') {
      setState(() => _index = 1);
      return;
    }
    final builder = switch (target) {
      'invite' => (BuildContext _) => const InviteFriendsScreen(),
      'stats' => (BuildContext _) => const StatsScreen(),
      _ => null,
    };
    if (builder == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute(builder: builder));
    });
  }

  /// 첫 실행이면 온보딩을 띄운다 (데모 모드 제외)
  Future<void> _maybeShowOnboarding() async {
    if (DemoConfig.enabled) return;
    if (!await OnboardingScreen.shouldShow()) return;
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.of(context).push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => const OnboardingScreen(),
        ),
      );
    });
  }

  @override
  void dispose() {
    _reactionNotifications.stop();
    _pushTokens.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [HomeScreen(), PlaylistsScreen()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        backgroundColor: const Color(0xFF141021),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.headphones_outlined),
            selectedIcon: Icon(Icons.headphones),
            label: '홈',
          ),
          NavigationDestination(
            icon: Icon(Icons.queue_music_outlined),
            selectedIcon: Icon(Icons.queue_music),
            label: '플레이리스트',
          ),
        ],
      ),
    );
  }
}
