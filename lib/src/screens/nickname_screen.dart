import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';

/// 닉네임 설정 화면.
///
/// 소셜 로그인은 서버가 기본 닉네임으로 계정을 만든다. 카카오가 주는 이름은
/// 실명인 경우가 많아 그대로 쓰면 친구들에게 실명이 공개되므로, 자동으로
/// 채우지 않고 여기서 직접 정하게 한다.
///
/// [isOnboarding] 이면 뒤로 가기와 건너뛰기를 막는다. 로그인 직후 흐름에서는
/// 닉네임을 정해야 다음으로 넘어간다.
class NicknameScreen extends StatefulWidget {
  const NicknameScreen({
    super.key,
    this.isOnboarding = false,
    this.initial,
  });

  final bool isOnboarding;
  final String? initial;

  @override
  State<NicknameScreen> createState() => _NicknameScreenState();
}

class _NicknameScreenState extends State<NicknameScreen> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _valid {
    final t = _controller.text.trim();
    return t.isNotEmpty && t.characters.length <= 12;
  }

  Future<void> _save() async {
    if (!_valid || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthService>().updateNickname(_controller.text);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: !widget.isOnboarding,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          automaticallyImplyLeading: !widget.isOnboarding,
          title: Text(widget.isOnboarding ? '' : '닉네임 변경'),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                Text(
                  widget.isOnboarding ? '어떤 이름으로\n불릴까요?' : '닉네임을 바꿔요',
                  style: theme.textTheme.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.w800, height: 1.3),
                ),
                const SizedBox(height: 12),
                const Text(
                  '친구들에게 보이는 이름이에요. 언제든 바꿀 수 있어요.',
                  style: TextStyle(color: Colors.white54, height: 1.5),
                ),
                const SizedBox(height: 32),
                TextField(
                  controller: _controller,
                  autofocus: true,
                  maxLength: 12,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() => _error = null),
                  onSubmitted: (_) => _save(),
                  inputFormatters: [
                    // 줄바꿈과 앞뒤 공백만 막는다. 이모지는 허용.
                    FilteringTextInputFormatter.deny(RegExp(r'[\n\r]')),
                  ],
                  decoration: InputDecoration(
                    hintText: '예: 민규, 음악덕후',
                    counterText: '${_controller.text.characters.length}/12',
                    errorText: _error,
                    filled: true,
                    fillColor: const Color(0xFF1A1526),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _valid && !_busy ? _save : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(widget.isOnboarding ? '시작하기' : '저장'),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
