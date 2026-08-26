# okhttp가 선택적으로 참조하는 보안 라이브러리 — 미포함이어도 안전
-dontwarn org.conscrypt.**
-dontwarn org.openjsse.**
-dontwarn org.bouncycastle.**

# 네이버 로그인 SDK (com.navercorp.nid:oauth) 는 consumer-proguard 규칙을
# AAR에 포함하지 않는다. 릴리즈(R8) 빌드에서 리플렉션으로 참조되는
# 클래스가 제거되면 로그인이 조용히 실패하므로 통째로 보존한다.
-keep class com.navercorp.nid.** { *; }
-keep interface com.navercorp.nid.** { *; }
-dontwarn com.navercorp.nid.**

# 네이버 SDK가 사용하는 Lottie(로그인 버튼 애니메이션)
-dontwarn com.airbnb.lottie.**
