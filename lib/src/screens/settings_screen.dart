import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/legal_links.dart';
import '../widgets/delete_account_dialog.dart';

import '../repositories/friends_repository.dart';
import '../services/auth_service.dart';
import '../services/apple_music_channel.dart';
import '../services/media_session_channel.dart';
import '../services/now_playing_service.dart';
import '../services/spotify_auth.dart';
import '../widgets/phone_register_dialog.dart';
import 'blocked_users_screen.dart';
import 'nickname_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _busy = false;
  late Future<bool> _phoneRegistered;

  @override
  void initState() {
    super.initState();
    _phoneRegistered = context.read<FriendsRepository>().isMyPhoneRegistered();
  }

  Future<void> _connectSpotify() async {
    setState(() => _busy = true);
    try {
      final ok = await context.read<SpotifyAuth>().connect();
      if (!mounted) return;
      if (ok) {
        await context.read<NowPlayingService>().refreshConnections();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ok ? 'Spotify 연결 완료!' : 'Spotify 연결에 실패했어요')),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('연결이 취소되었거나 오류가 발생했어요')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = context.watch<NowPlayingService>();
    final auth = context.watch<AuthService>();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('설정'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('계정',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(color: Colors.white54)),
          const SizedBox(height: 8),
          Card(
            color: const Color(0xFF1A1526),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: Colors.white10,
                backgroundImage: auth.user?.profileImageUrl != null
                    ? NetworkImage(auth.user!.profileImageUrl!)
                    : null,
                child: auth.user?.profileImageUrl == null
                    ? const Icon(Icons.person, color: Colors.white70)
                    : null,
              ),
              title: Text(auth.user?.nickname ?? ''),
              subtitle: Text(
                '${auth.user?.provider.label ?? ''} 로그인'
                '${auth.user?.email != null ? ' · ${auth.user!.email}' : ''}',
              ),
              trailing: TextButton(
                onPressed: () async {
                  await context.read<AuthService>().signOut();
                  if (context.mounted) {
                    Navigator.of(context).popUntil((r) => r.isFirst);
                  }
                },
                child: const Text('로그아웃'),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            color: const Color(0xFF1A1526),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            child: ListTile(
              leading: const Icon(Icons.badge_outlined, color: Colors.white70),
              title: const Text('닉네임 변경'),
              subtitle: const Text('친구들에게 보이는 이름이에요',
                  style: TextStyle(color: Colors.white38, fontSize: 12)),
              trailing: const Icon(Icons.chevron_right, color: Colors.white38),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                final changed = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) =>
                        NicknameScreen(initial: auth.user?.nickname),
                  ),
                );
                if (changed == true) {
                  messenger.showSnackBar(
                    const SnackBar(content: Text('닉네임을 바꿨어요')),
                  );
                }
              },
            ),
          ),
          const SizedBox(height: 24),
          Text('친구 찾기',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(color: Colors.white54)),
          const SizedBox(height: 8),
          Card(
            color: const Color(0xFF1A1526),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            child: FutureBuilder<bool>(
              future: _phoneRegistered,
              builder: (context, snapshot) {
                final registered = snapshot.data ?? false;
                return ListTile(
                  leading: const Icon(Icons.phone_iphone,
                      color: Colors.white70),
                  title: const Text('내 전화번호 등록'),
                  subtitle: Text(
                    registered
                        ? '등록됨 · 친구들이 연락처로 나를 찾을 수 있어요'
                        : '등록하면 친구들이 연락처로 나를 찾을 수 있어요',
                  ),
                  trailing: registered
                      ? const Icon(Icons.check_circle,
                          color: Color(0xFF00CD3C))
                      : TextButton(
                          onPressed: () async {
                            final ok =
                                await showPhoneRegisterDialog(context);
                            if (ok == true && mounted) {
                              setState(() {
                                _phoneRegistered = context
                                    .read<FriendsRepository>()
                                    .isMyPhoneRegistered();
                              });
                            }
                          },
                          child: const Text('등록'),
                        ),
                );
              },
            ),
          ),
          const SizedBox(height: 24),
          Text('음악 연결',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(color: Colors.white54)),
          const SizedBox(height: 8),
          Card(
            color: const Color(0xFF1A1526),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.music_note,
                      color: Color(0xFF1DB954)),
                  title: const Text('Spotify'),
                  subtitle: Text(
                    service.spotifyConnected
                        ? '연결됨 · iOS/Android 모두 지원'
                        : '공식 API로 실시간 감상 조회',
                  ),
                  trailing: service.spotifyConnected
                      ? const Icon(Icons.check_circle,
                          color: Color(0xFF1DB954))
                      : TextButton(
                          onPressed: _busy ? null : _connectSpotify,
                          child: const Text('연결'),
                        ),
                ),
                if (AppleMusicChannel.isSupported) ...[
                  const Divider(height: 1, color: Colors.white10),
                  ListTile(
                    leading: const Icon(Icons.library_music,
                        color: Color(0xFFFA243C)),
                    title: const Text('Apple Music'),
                    subtitle: Text(
                      switch (service.appleMusicPermission) {
                        AppleMusicPermission.authorized =>
                          '연결됨 · 음악 앱 재생을 자동 감지 중',
                        AppleMusicPermission.denied ||
                        AppleMusicPermission.restricted =>
                          '설정 앱에서 미디어 접근을 허용해 주세요',
                        _ => '음악 앱에서 듣는 곡을 자동으로 감지해요',
                      },
                    ),
                    trailing: switch (service.appleMusicPermission) {
                      AppleMusicPermission.authorized => const Icon(
                          Icons.check_circle,
                          color: Color(0xFFFA243C)),
                      AppleMusicPermission.denied ||
                      AppleMusicPermission.restricted =>
                        TextButton(
                          onPressed: AppleMusicChannel.openSettings,
                          child: const Text('설정 열기'),
                        ),
                      _ => TextButton(
                          onPressed: _busy
                              ? null
                              : () => service.connectAppleMusic(),
                          child: const Text('연결'),
                        ),
                    },
                  ),
                ],
                const Divider(height: 1, color: Colors.white10),
                ListTile(
                  leading:
                      const Icon(Icons.phone_android, color: Colors.white70),
                  title: const Text('멜론 · 지니 · FLO · 유튜브뮤직'),
                  subtitle: Text(
                    MediaSessionChannel.isSupported
                        ? (service.androidPermissionGranted
                            ? '알림 접근 허용됨 · 재생 자동 감지 중'
                            : '알림 접근 권한을 허용하면 자동 감지돼요')
                        : 'iOS에서는 지원되지 않아요 (공식 API 없음)',
                  ),
                  trailing: !MediaSessionChannel.isSupported
                      ? null
                      : service.androidPermissionGranted
                          ? const Icon(Icons.check_circle,
                              color: Color(0xFF00CD3C))
                          : TextButton(
                              onPressed: () async {
                                await MediaSessionChannel
                                    .openPermissionSettings();
                              },
                              child: const Text('허용하기'),
                            ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('안내',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(color: Colors.white54)),
          const SizedBox(height: 8),
          const Card(
            color: Color(0xFF1A1526),
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                '멜론, 지니뮤직, FLO는 외부에 감상 기록 API를 제공하지 않아요.\n'
                'Android에서는 알림 접근 권한으로 기기에서 직접 재생 정보를 '
                '읽어 이 앱들까지 모두 감지해요.\n\n'
                'iOS는 다른 앱의 재생 정보를 읽는 방법이 없어서 '
                'Apple Music과 Spotify만 감지돼요.\n\n'
                '수집된 정보는 친구에게 "지금 듣는 곡"을 보여주는 데만 사용돼요.',
                style: TextStyle(color: Colors.white70, height: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('안전',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(color: Colors.white54)),
          const SizedBox(height: 8),
          Card(
            color: const Color(0xFF1A1526),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            child: ListTile(
              leading: const Icon(Icons.block, color: Colors.white70),
              title: const Text('차단한 사용자'),
              subtitle: const Text(
                '차단을 해제할 수 있어요',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right, color: Colors.white38),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const BlockedUsersScreen()),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('약관 및 정책',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(color: Colors.white54)),
          const SizedBox(height: 8),
          Card(
            color: const Color(0xFF1A1526),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.description_outlined,
                      color: Colors.white70),
                  title: const Text('서비스 이용약관'),
                  trailing: const Icon(Icons.open_in_new, size: 16),
                  onTap: () => launchUrl(Uri.parse(LegalLinks.terms),
                      mode: LaunchMode.externalApplication),
                ),
                const Divider(height: 1, color: Colors.white10),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined,
                      color: Colors.white70),
                  title: const Text('개인정보처리방침'),
                  trailing: const Icon(Icons.open_in_new, size: 16),
                  onTap: () => launchUrl(Uri.parse(LegalLinks.privacy),
                      mode: LaunchMode.externalApplication),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('위험 구역',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(color: Colors.redAccent.withValues(alpha: 0.8))),
          const SizedBox(height: 8),
          Card(
            color: const Color(0xFF1A1526),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                  color: Colors.redAccent.withValues(alpha: 0.3)),
            ),
            child: ListTile(
              leading:
                  const Icon(Icons.delete_forever, color: Colors.redAccent),
              title: const Text('계정 삭제'),
              subtitle: const Text('계정과 모든 데이터가 영구 삭제돼요',
                  style: TextStyle(color: Colors.white38, fontSize: 12)),
              onTap: () async {
                final deleted = await showDeleteAccountDialog(context);
                if (deleted == true && context.mounted) {
                  Navigator.of(context).popUntil((r) => r.isFirst);
                }
              },
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
