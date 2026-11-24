import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart' as kakao;
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// 로그인 실패 예외를 사용자에게 보여줄 문구로 변환한다.
///
/// 카카오/네이버는 콘솔 설정(플랫폼 등록·키 해시·패키지명)이 어긋나면
/// 앱 코드가 정상이어도 실패하기 때문에, 원인 코드를 그대로 노출해
/// 어떤 설정을 고쳐야 하는지 바로 알 수 있게 한다.
String describeAuthError(Object e) {
  if (e is kakao.KakaoAuthException) {
    final detail = e.errorDescription?.trim();
    final suffix = (detail == null || detail.isEmpty) ? '' : '\n($detail)';
    switch (e.error) {
      case kakao.AuthErrorCause.misconfigured:
        // 카카오 개발자 콘솔의 Android 플랫폼 등록 정보와 실제 앱이 다를 때.
        // 배포판은 구글 Play 앱 서명 키로 재서명되므로, 업로드 키 해시만
        // 등록해 두면 스토어에서 받은 앱에서만 이 오류가 난다.
        return '카카오 앱 설정이 맞지 않아요 (misconfigured).\n'
            '개발자 콘솔에 이 앱의 패키지명·키 해시가 등록됐는지 확인해 주세요.$suffix';
      case kakao.AuthErrorCause.accessDenied:
        return '카카오 로그인 동의가 취소됐어요.';
      case kakao.AuthErrorCause.unauthorized:
        return '카카오 로그인이 활성화되지 않았어요 (unauthorized).$suffix';
      default:
        return '카카오 로그인에 실패했어요 (${e.error.name}).$suffix';
    }
  }
  if (e is SignInWithAppleAuthorizationException) {
    if (e.code == AuthorizationErrorCode.canceled) {
      return 'Apple 로그인이 취소됐어요.';
    }
    return 'Apple 로그인에 실패했어요 (${e.code.name}): ${e.message}';
  }
  if (e is kakao.KakaoClientException) {
    return '카카오 로그인에 실패했어요 (${e.reason.name}): ${e.msg}';
  }
  return '로그인에 실패했어요: $e';
}
