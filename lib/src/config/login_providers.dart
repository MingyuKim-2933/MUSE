import 'dart:io' show Platform;

/// 로그인 수단 노출 여부.
///
/// 네이버 로그인은 네이버 개발자센터 검수가 끝나기 전까지 등록된 개발자
/// 계정으로만 로그인된다. 그 상태로 버튼을 노출하면 일반 사용자와 심사자에게
/// "눌러도 실패하는 버튼"이 보이므로, 검수가 끝난 플랫폼에서만 켠다.
///
/// Android 는 이미 검수 신청을 마치고 배포된 상태라 유지하고,
/// iOS 는 검수가 완료되면 [naverReviewedOnIOS] 를 true 로 바꾸면 된다.
class LoginProviders {
  /// 네이버 iOS 검수 완료 여부. 검수가 끝나면 true 로 바꾸고 재배포한다.
  static const naverReviewedOnIOS = false;

  static bool get showNaver {
    if (Platform.isIOS) return naverReviewedOnIOS;
    return true;
  }
}
