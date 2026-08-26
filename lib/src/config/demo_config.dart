/// 스토어 스크린샷 촬영용 데모 모드.
///
/// `flutter build apk --dart-define=DEMO=true`로 빌드하면
/// 로그인 없이 목업 데이터(친구·플레이리스트·연락처·알림)로 동작한다.
/// 일반 빌드에는 아무 영향이 없다.
class DemoConfig {
  static const enabled = bool.fromEnvironment('DEMO');

  /// 데모 계정 닉네임 (플레이리스트 소유자 등으로 표시)
  static const nickname = '민규';
}
