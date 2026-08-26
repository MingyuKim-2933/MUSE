/// Supabase 프로젝트 설정.
///
/// https://supabase.com/dashboard → 프로젝트 생성 →
/// Settings > API Keys 에서 Project URL과 Publishable key를 복사해 붙여넣는다.
/// (구형 프로젝트의 anon public 키를 넣어도 동작한다)
/// 이 키는 RLS(Row Level Security)로 보호되므로 앱에 포함해도 안전하다.
library;

import 'demo_config.dart';

class SupabaseConfig {
  static const url = 'https://vehxzxphvrmgavbatgwq.supabase.co';
  static const publishableKey =
      'sb_publishable_ib7D3L01m8A6tK8zryctTg_UtYdBUvv';

  // 데모 모드에서는 Supabase를 끄고 전부 목업 데이터로 동작시킨다
  static bool get isConfigured =>
      !DemoConfig.enabled &&
      !url.contains('YOUR_') &&
      !publishableKey.contains('YOUR_');
}
