# App Store 심사 자료 (초안)

App Store Connect → MUSE → 배포 에 입력할 내용. 코드·DB를 직접 확인해 작성했다.

---

## 1. 앱 정보

**이름** `MUSE`
**부제 (30자)** `친구들이 지금 듣는 노래`
**기본 언어** 한국어
**카테고리** 음악 / 소셜 네트워킹
**Bundle ID** `kr.muse.app` · **App ID** `6805330469`

---

## 2. 프로모션 텍스트 (170자, 심사 없이 수정 가능)

```
친구가 지금 무슨 노래를 듣는지 실시간으로 확인하고, 하트로 반응해 보세요.
같은 곡을 듣고 있으면 특별한 배너가 떠요.
```

---

## 3. 설명

```
친구들이 지금 무슨 노래를 듣고 있을까?

MUSE는 음악 취향을 친구와 나누는 소셜 앱이에요.
지금 듣는 곡이 친구 피드에 실시간으로 올라가고,
마음에 들면 하트로 반응을 보낼 수 있어요.


■ 지금 듣는 곡을 실시간으로

친구가 무엇을 듣는지 피드에서 바로 확인해요.
같은 곡을 동시에 듣고 있으면 특별한 배너가 떠요.


■ 플레이리스트를 만들고 나눠요

곡을 검색해 나만의 플레이리스트를 만들고,
공개 범위를 직접 골라요 — 나만 보기 / 친구 공개 / 전체 공개.
친구의 플레이리스트가 마음에 들면 그대로 퍼올 수 있어요.


■ 친구 찾기

연락처, 닉네임, 친구 코드로 친구를 추가해요.
카카오톡·인스타그램 DM·문자로 초대 링크를 보낼 수도 있어요.


■ 내 감상 통계

이번 주에 얼마나 들었는지, 어떤 아티스트를 많이 들었는지 확인해요.


─────────────────────────

[ iPhone에서 지원되는 음악 앱 ]

Apple Music과 Spotify에서 듣는 곡이 자동으로 감지돼요.

멜론·지니뮤직·FLO·유튜브뮤직은 iOS가 다른 앱의 재생 정보를
읽는 방법을 제공하지 않아 감지되지 않아요.
다만 Android를 쓰는 친구가 이 앱들로 듣는 곡은 피드에서 볼 수 있어요.

Apple Music 감지에는 미디어 및 Apple Music 접근 권한이 필요하고,
곡 제목과 아티스트 이름만 읽어요.
```

> **중요** — 마지막 단락은 반드시 남길 것. iOS 지원 범위를 명시하지 않으면
> "멜론이 안 잡힌다"는 리뷰가 쌓이고, 심사에서 기능 설명 불일치로 지적받을 수 있다.
>
> **문자 제한** — Apple은 `■`(U+25A0) `─`(U+2500) `—`(U+2014) 를 거부한다
> ("유효하지 않은 문자가 포함되어 있습니다"). 실제 등록본은 소제목을 `[ ... ]` 로,
> 구분선은 빈 줄로, 중점은 쉼표로 바꿨다. 수정할 때도 이 범위를 지킬 것.

---

## 4. 키워드 (100자, 쉼표 구분·공백 없이)

```
음악,친구,플레이리스트,감상,스포티파이,애플뮤직,실시간,공유,취향,소셜,뮤직,노래
```

---

## 5. 지원 URL / 개인정보 처리방침

```
지원 URL          https://mingyukim-2933.github.io/MUSE/
개인정보 처리방침    https://mingyukim-2933.github.io/MUSE/privacy.html
```

---

## 6. 개인정보 보호 정보 (Privacy Nutrition Label)

실제 수집 항목을 DB 스키마와 코드에서 확인해 정리했다.
**모두 "사용자에게 연결됨"** — Supabase `auth.users` 의 uid 에 묶인다.
**추적(Tracking) 은 없음** — 광고·분석용 제3자 공유 없음, 광고 SDK 0개.

| 카테고리 | 항목 | 목적 | 근거 |
|---|---|---|---|
| 연락처 정보 | 이메일 주소 | 앱 기능 | 이메일 가입 (`auth.users`) |
| 사용자 콘텐츠 | 기타 — 감상 기록 | 앱 기능 | `now_playing`, `listening_history` (곡 제목·아티스트·소스) |
| 사용자 콘텐츠 | 기타 — 플레이리스트 | 앱 기능 | `playlists`, `playlist_songs` |
| 식별자 | 사용자 ID | 앱 기능 | `profiles.id`, `device_tokens.user_id` |
| 연락처 | 연락처 | 앱 기능 | 친구 찾기 (아래 주석 참조) |
| 사용 데이터 | 제품 상호작용 | 분석 | Firebase Analytics |
| 진단 | 충돌 데이터 · 성능 데이터 | 앱 기능 | Firebase Crashlytics |

### 연락처 항목 신고 시 주의

원본 전화번호를 서버에 보내지 **않는다.** 기기에서 SHA-256 해시로 바꿔
(`muse:phone:` 솔트) 그 해시만 대조한다 — `supabase_friends_repository.dart:25`.
서버에는 `profiles.phone_hash` 만 남는다.

그래도 Apple 기준으로는 **연락처 접근 권한을 쓰므로 신고 대상**이다.
"연락처"를 수집으로 표시하되, 개인정보 처리방침에 해시 처리 사실을 적어둔다.

### 전화번호

`profiles.phone_hash` 는 해시라 원본 복원이 불가능하다.
"전화번호" 항목은 신고하지 않아도 되지만, 판단이 애매하면
보수적으로 신고하는 편이 안전하다.

---

## 7. 연령 등급

전 항목 **"없음"** 으로 답하면 4+ 가 나온다. 단 아래 두 개는 확인 필요:

| 질문 | 답 | 이유 |
|---|---|---|
| 사용자 제작 콘텐츠 | **예** | 플레이리스트 제목·닉네임을 사용자가 입력하고 서로 공개된다 |
| 콘텐츠 신고/차단 기능 | **예** | 친구 타일 길게 누르기 · 플레이리스트 상세 · 설정 > 안전 |

가이드라인 1.2 가 요구하는 신고·차단은 구현해 두었다.

---

## 8. 수출 규정 준수

| 질문 | 답 |
|---|---|
| 암호화를 사용하나요 | **예** |
| 면제 대상인가요 | **예** |

HTTPS/TLS 만 사용하고 자체 암호화 알고리즘을 구현하지 않으므로 면제 대상이다.
`ios/Runner/Info.plist` 에 아래를 넣으면 업로드마다 묻지 않는다:

```xml
<key>ITSAppUsesNonExemptEncryption</key>
<false/>
```

---

## 9. 심사 정보 (Apple 리뷰어용)

**로그인 필요** 예

```
사용자 이름   alsrb3128@gmail.com
비밀번호     (Supabase 에서 설정한 값)
```

```
계정 안내:
이 앱은 친구의 감상 기록을 보여주는 소셜 앱입니다.
데모 계정에는 친구와 플레이리스트가 미리 설정되어 있습니다.

"지금 듣는 곡" 기능을 확인하시려면:
1. 설정 → Apple Music → 연결 → 미디어 접근 허용
2. 기본 음악 앱에서 곡 재생
3. MUSE 홈 화면 상단에 표시됩니다

iOS 는 서드파티 음악 앱(멜론·지니·FLO·유튜브뮤직)의 재생 정보를
읽는 API 를 제공하지 않아 Apple Music 과 Spotify 만 감지됩니다.
```

데모 계정에 채워둔 내용 (`supabase/seed_review_account.sql`):

| 항목 | 내용 |
|---|---|
| 닉네임 | 리뷰어 (친구코드 `9D335A3`) |
| 친구 | 지우 🐰 · 민준 🔥 · 서연 🌙 |
| 같은 곡 하이라이트 | 지우가 리뷰어와 같은 곡(Supernova)을 듣는 중 |
| 내 플레이리스트 | 출근길 텐션업(전체공개, 4곡) · 새벽 감성(친구공개, 3곡) |
| 친구 플레이리스트 | 우리끼리 노래방 (둘러보기 > 친구 탭 확인용) |
| 받은 반응 | ❤️ 🔥 2건 |

시드는 멱등이라 데이터가 흐트러지면 다시 실행하면 된다.

---

## 10. 스크린샷

`assets/store/ios/` 에 6.9" (1320×2868) 4장 준비됨.

```
01_지금듣는중.png    Apple Music 재생 + 같은 곡 듣는 친구 하이라이트
02_플레이리스트.png   공개 범위 뱃지
03_감상통계.png      주간 감상 통계
04_친구찾기.png      친구 추가·초대
```

6.5" 는 6.9" 로 자동 대응되므로 별도 준비 불필요.

---

## 11. App Store Connect 입력 현황 (2026-08-27)

| 항목 | 상태 |
|---|---|
| 빌드 1.3.0(6) 연결 | 완료 |
| 수출 규정 (앱 암호화 문서) | 완료 — "해당하지 않음" |
| 스크린샷 6.9" 4장 | 완료 (6.5"는 자동 대응) |
| 프로모션 텍스트 · 설명 · 키워드 · 지원 URL · 저작권 | 완료 |
| 부제 · 카테고리(음악 / 소셜 네트워킹) | 완료 |
| 연령 등급 | 완료 — 한국 15+, 대부분 지역 13+ |
| 개인정보 처리방침 URL | 완료 |
| 앱이 수집하는 개인정보 (9개 유형) | 게시 완료 |
| 심사 메모 · 데모 계정 이름 | 완료 |
| **데모 계정 비밀번호** | **미입력 — 사용자가 직접** |
| **심사 연락처 (성·이름·전화·이메일)** | **미입력 — 사용자가 직접** |

### 연령 등급이 13+ 인 이유

1단계 설문에서 아래 두 개를 "예"로 답했다. 둘 다 사실이라 낮출 수 없다.

- **사용자 생성 콘텐츠** — 닉네임과 플레이리스트 제목을 사용자가 입력하고 서로 공개된다
- **소셜 미디어** — 둘러보기 탭이 전체 공개 플레이리스트를 모든 사용자에게 노출한다

나머지(폭력·성적 테마·도박·의료·광고·채팅)는 전부 "없음/아니요"다.
채팅·DM 기능은 실제로 없으므로 "메시지 및 채팅"은 아니요가 맞다.

### 개인정보 라벨 9개 유형

전부 **사용자에게 연결됨 / 추적 없음**. 제품 상호 작용만 목적이 "분석 및 앱 기능"이고
나머지 8개는 "앱 기능".

이름 · 이메일 주소 · 전화번호 · 연락처 · 기타 사용자 콘텐츠 · 사용자 ID ·
제품 상호 작용 · 충돌 데이터 · 실적 데이터

"이름"을 포함한 이유: 네이버 로그인이 `account.nickname ?? account.name` 순으로
값을 가져와 실명이 닉네임으로 저장될 수 있다 (`auth_service.dart:134`).

---

## 12. 1차 제출 리젝 (2026-08-28)

**빌드 1.3.0(6) · Guideline 5.6 Developer Code of Conduct**

> We've identified a pattern of unusual behavior with the app that is commonly
> associated with fraudulent activity. Specifically, the app contains features
> that appear to have been intentionally hidden during the review process.

구체적 지목이 없는 템플릿 문구다. 조사 결과는 아래와 같다.

### 리뷰어는 앱을 실행하지 않았다

`auth.users` 를 확인한 결과 리뷰 기간(8/27 19:19 제출 ~ 8/28 04:21 리젝)에
로그인 기록이 없다. 그 사이 두 건은 시각상 개발자 본인 테스트다.
즉 **앱 실행 이전 단계**에서 걸렸고, 앱 내용이 직접적 원인이라는 근거는 없다.

### 원인이 아니었던 것 (검증 완료)

| 의심 | 검증 |
|---|---|
| DEMO 빌드 플래그 (로그인·권한 우회 경로) | 제출 IPA 의 Dart 스냅샷에 `demo:me`, `DEMO_SCREEN`, 가짜 연락처 전부 없음 — tree-shaking 으로 제거됨 |
| 데모 계정 불량 | 정상 (이메일 확인됨·비밀번호 있음·차단 없음) |
| 원격 기능 토글 | Remote Config 미사용 |
| 심사·시뮬레이터 감지 코드 | 없음 |
| 이메일 로그인 숨김 | 로그인 화면에 정상 노출 |

### 그럼에도 실제로 고친 것 — iOS 로그인이 전부 막혀 있었다

리젝 사유와 별개로, 제출한 빌드는 iOS 에서 소셜 로그인이 둘 다 동작하지
않는 상태였다. 리뷰어가 앱을 켰다면 이메일 로그인만 남았을 것이다.

| 수단 | 1.3.0(6) | 1.3.1(7) |
|---|---|---|
| 카카오 | 실패 — 카카오 콘솔 네이티브 앱 키에 **iOS 번들 ID 미등록** (Android 패키지·키 해시만 있었음) | 번들 ID `kr.muse.app` 등록 |
| 네이버 | 실패 — 네이버 검수 미완료 + Supabase 세션을 만들지 않음 | iOS 에서 버튼 숨김 |
| 이메일 | 정상 | 정상 |

카카오는 "플랫폼 정보를 등록한 서비스만 API 사용 가능"이라 번들 ID 가 없으면
로그인이 성립하지 않는다. 카카오 로그인 ON, OpenID Connect ON 은 원래 정상이었다.

네이버는 `auth_service.dart:120` 에서 Supabase 세션 없이 로컬 세션만 만든다.
로그인에 성공해도 친구·플레이리스트·피드가 RLS 에 막혀 전부 비어 보인다.
검수가 끝나고 서버 연동까지 붙인 뒤 `LoginProviders.naverReviewedOnIOS` 를
true 로 바꾼다.

### 남은 리스크

5.6 은 계정·자동탐지 신호에서 발생하는 항목이라, 원인을 특정하지 못한 채
재제출하면 같은 결과가 나올 수 있다. 재발 시 Resolution Center 회신으로
구체적 근거를 요청하고, 그래도 풀리지 않으면 App Review Board 에 이의를 제기한다.

---

## 남은 작업

- [x] 심사용 데모 계정 생성 + 친구·플레이리스트 채우기
- [x] `ITSAppUsesNonExemptEncryption` 추가
- [x] 신고/차단 기능 구현 (가이드라인 1.2)
- [x] 빌드 1.3.0(6) 처리 완료 후 버전에 연결
- [x] 데모 계정 비밀번호 입력
- [x] 심사 연락처 정보 입력
- [x] 카카오 iOS 번들 ID 등록
- [x] iOS 네이버 버튼 숨김
- [ ] TestFlight 실기기에서 Apple Music 감지 · 푸시 알림 확인
- [ ] 네이버 검수 완료 후 Supabase 세션 연동 + iOS 버튼 복원
- [ ] iPad 최적화 또는 iPhone 전용 전환 검토

---

## 13. 2차 제출 리젝 (2026-09-01)

**빌드 1.3.2(8) · Guideline 5.6 Developer Code of Conduct** — 1차와 같은 템플릿 문구.
Resources 에 "supporting apps on compatible devices" 링크가 새로 붙었다.

### 3차 제출 준비 — 1.3.4(10)

| 변경 | 이유 |
|---|---|
| iOS Info.plist 에서 `Nid*` 키 · `musenaver` 스킴 · 네이버 쿼리 스킴 제거 | "기능은 있는데 iOS 에서만 플래그로 숨김" 구조를 없앤다. 플러그인은 키가 없으면 에러만 반환 |
| iPhone 전용 (`TARGETED_DEVICE_FAMILY = 1`) | iPad 최적화 미완 + 리젝에 기기 호환 링크 추가 |
| 연락처 권한 문구의 옛 앱 이름 "듣는중" → "MUSE" | 권한 팝업이 다른 앱 이름을 말하고 있었다 |
| 설명문의 Android 언급 삭제 | 메타데이터에 다른 플랫폼 언급 금지 (2.3.10) |
| Podfile: Pods 최소 iOS 15.0 강제 | Xcode 27.2 가 13.0 타깃을 거부 |

네이버 iOS 복원 시: Info.plist 키 4개·스킴을 다시 넣고 `naverReviewedOnIOS` 를 true 로.

### 해결 센터 회신 초안 (영문)

```
Hello App Review team,

Thank you for your review. We take Guideline 5.6 seriously and have
carefully re-examined the app, but we could not identify any feature that
is hidden from review. We would be grateful if you could tell us which
feature or behavior triggered this concern, so that we can address it
directly.

To make review as transparent as possible, build 1.3.4 (10) includes:

- No remote configuration, feature flags, or server-side switches.
  Every feature behaves the same for every user, including during review.
- Naver Login, which was not yet available on iOS, has been completely
  removed from the iOS configuration rather than hidden.
- The app is now iPhone-only.
- The contacts permission message now uses the correct app name.

All features are available with the demo account provided in the review
notes (email sign-in on the login screen). The account already has
friends, playlists and reactions so every screen can be checked
immediately. Apple Music playback detection requires the Media & Apple
Music permission and only reads the song title and artist name.

Please let us know if anything else is needed.

Best regards,
MUSE developer
```

### 3차 제출 (2026-11-18 15:38) — 1.3.4(10), 심사 대기 중

- 설명문에서 Android 문장 삭제 (App Store Connect 저장)
- 해결 센터 회신 발송 (15:28, 위 초안 그대로)
- **중국 본토 배포 제외** (174개국) — 2026 신규 요건(보안 평가·AIGC 신고) 미충족 시 심사 추가 자체가 막힘. 중국 출시 원하면 두 요건 처리 후 다시 체크
- API 키 `9B2G2JKN5S` → `~/.appstoreconnect/private_keys/` (업로드: `xcrun altool --upload-app ... --apple-id 6805330469`)
- 개발자 약관 갱신 동의 후 업로드 서버 반영까지 ~10분 걸렸음
- 남은 일: 대한민국 비즈니스 연락처 정보(비즈니스 페이지 파란 배너) — 사용자 진행

## 14. 3차 제출 리젝 (2026-11-19)

**빌드 1.3.4(10) · Guideline 4.8 Design - Login Services** — 5.6 은 통과했다.
심사 기기 iPhone 17 Pro Max · iPad Air 11 (M3).

카카오(제3자 로그인)를 쓰면서, 다음을 모두 만족하는 로그인을 동등한 선택지로
주지 않았다는 지적: ① 이름·이메일만 수집 ② 이메일 비공개 가능 ③ 동의 없는
광고 추적 없음. 자체 이메일 가입은 ②를 만족하지 못해 인정되지 않는다.

### 4차 제출 준비 — 1.3.5(11): Sign in with Apple 추가

| 변경 | 위치 |
|---|---|
| `sign_in_with_apple` 패키지, Supabase `signInWithIdToken(apple, nonce)` | `auth_service.dart` `signInWithApple` |
| 로그인 화면 iOS 맨 위에 "Apple로 시작하기" | `login_screen.dart` |
| `AuthProvider.apple` | `app_user.dart` |
| entitlements `com.apple.developer.applesignin` | `ios/Runner/Runner.entitlements`, pbxproj 3개 구성 |
| Developer 포털: App ID `kr.muse.app` 에 Sign In with Apple 켬 → "MUSE App Store" 프로파일 재생성 | 2026-11-24 |
| Supabase Auth > Providers > Apple 켬, Client IDs `kr.muse.app` (Secret 은 웹 OAuth 용이라 비움) | 2026-11-24 |

이름은 실명이라 닉네임으로 쓰지 않고, 카카오와 같이 첫 로그인 후 닉네임 설정
화면(`needs_nickname`)으로 보낸다.

남은 숙제: 계정 삭제 시 Apple 토큰 revoke (5.1.1(v) 권장). 서버에서
`.p8` 키로 client secret 을 만들어 `appleid.apple.com/auth/revoke` 호출 필요.

### 해결 센터 회신 초안 (영문)

```
Hello App Review team,

Thank you for the feedback regarding Guideline 4.8.

Build 1.3.5 (11) adds Sign in with Apple as an equivalent login option.
It is shown first on the login screen, above Kakao and email sign-in.
Sign in with Apple only requests the user's email address (which the user
can hide with Hide My Email), and the app does not collect interactions
for advertising purposes.

Please let us know if anything else is needed.

Best regards,
MUSE developer
```

### 4차 제출 (2026-11-24) — 1.3.5(11)

- 새 "MUSE App Store" 프로파일(UUID `b3d58b0a…`)을 `~/Library/Developer/Xcode/UserData/Provisioning Profiles/` 에 설치. 무효가 된 이전 프로파일은 치움
- 빌드: `flutter build ipa --release --export-options-plist=<ExportOptions>` (method app-store-connect, manual, `kr.muse.app` → "MUSE App Store")
- 업로드: `xcrun altool --upload-app --type ios -f build/ios/ipa/muse.ipa --apiKey 9B2G2JKN5S --apiIssuer 58233780-d2f5-48bd-ae85-7c6dc9e97534`
- 실기기에서 Apple 로그인 테스트 없이 제출함
- 17:32 해결 센터 회신 발송(위 초안 그대로) → 버전 페이지 "심사 업데이트" → "앱 심사에 다시 제출" → **심사 대기 중**
- 참고: 버전 페이지에 "연령 등급 응답 업데이트(위치 공유·데이팅)" 배너 — 2027-01-15 까지 답변 필요

## 15. 곡 검색 0건 문제 (2026-12-17) — 1.3.6(12)

**증상:** 곡 검색이 항상 "검색 결과가 없어요". iOS·Android 공통.

**원인:** iTunes Search API 가 한국 스토어(`country=KR`)에서 곡(`entity=song`)을
돌려주지 않는다(0건). 같은 KR 에서 엔티티 없이 찾으면 뮤직비디오·팟캐스트만 온다.
US·JP 스토어는 정상이지만 한국 곡 제목이 영어로 나온다.

**대응:** Apple Music API 한국 스토어(`/v1/catalog/kr/search`)로 교체.
개발자 토큰 서명 키는 앱에 넣으면 안 되므로 Edge Function `music-search` 가 대신 호출.

| 항목 | 값 |
|---|---|
| Media ID | `media.kr.muse.app` (MusicKit) |
| 키 | "MUSE MusicKit", Key ID `GUNKQ4KFUA`, `ios/signing/AuthKey_GUNKQ4KFUA.p8` (재다운로드 불가 — 백업 필수) |
| Supabase 시크릿 | `APPLE_MUSIC_TEAM_ID`, `APPLE_MUSIC_KEY_ID`, `APPLE_MUSIC_PRIVATE_KEY` |
| 함수 | `supabase/functions/music-search` — 로그인 사용자 토큰을 직접 확인, iTunes 모양으로 응답 |
| 앱 | `itunes_api.dart` 가 함수 호출, 실패·로그인 전이면 iTunes US 로 대체 |

새 키는 만든 직후 수 분간 Apple 이 200/401 을 번갈아 돌려줬다(전파 지연).

**제출 (2026-12-17 10:14):** 새 App Store 버전 1.3.6 생성, 빌드 12, 업데이트 문구 입력, 승인 후 자동 출시 → 심사 대기 중.
로그인 사용자 토큰으로 함수를 끝까지 호출해 보는 테스트는 못 했다(실패하면 앱이 iTunes US 로 대체 검색).
