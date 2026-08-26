# okhttp가 선택적으로 참조하는 보안 라이브러리 — 미포함이어도 안전
-dontwarn org.conscrypt.**
-dontwarn org.openjsse.**
-dontwarn org.bouncycastle.**

# 제네릭 시그니처·애노테이션 메타데이터.
# kotlinx.serialization 은 런타임에 제네릭 타입을 리플렉션으로 읽는데,
# R8 기본값은 Signature 속성을 지운다. 그러면 getGenericSuperclass() 가
# ParameterizedType 이 아닌 Class 를 돌려주고 캐스팅에서 터진다:
#   ClassCastException: java.lang.Class cannot be cast to
#                       java.lang.reflect.ParameterizedType
# 네이버 로그인이 이 경로에서 실패했다.
-keepattributes Signature, InnerClasses, EnclosingMethod, Exceptions, *Annotation*

# 네이버 로그인 SDK (com.navercorp.nid:oauth) 는 consumer-proguard 규칙을
# AAR에 포함하지 않는다. 릴리즈(R8) 빌드에서 리플렉션으로 참조되는
# 클래스가 제거되면 로그인이 조용히 실패하므로 통째로 보존한다.
-keep class com.navercorp.nid.** { *; }
-keep interface com.navercorp.nid.** { *; }
-dontwarn com.navercorp.nid.**

# kotlinx.serialization 이 생성하는 직렬화기(Companion/$serializer)는
# 이름으로 찾아 쓰므로 보존한다.
-keepclassmembers class ** {
    *** Companion;
}
-keepclasseswithmembers class ** {
    kotlinx.serialization.KSerializer serializer(...);
}
-if @kotlinx.serialization.Serializable class **
-keepclassmembers class <1> {
    static <1>$Companion Companion;
    static **$* *;
}

# 네이버 SDK가 사용하는 Lottie(로그인 버튼 애니메이션)
-dontwarn com.airbnb.lottie.**

# ── Retrofit + Gson ──────────────────────────────────────────
# 네이버 로그인 SDK는 내부적으로 Retrofit(+GsonConverterFactory)으로
# 토큰/프로필 API를 호출한다. Retrofit은 동적 프록시에서 메서드의 제네릭
# 반환 타입을 읽는데, suspend 함수는 그 정보가 Continuation<? super T> 의
# 제네릭 파라미터에 들어 있다. R8 이 이를 지우면 다음이 터진다:
#   ClassCastException: java.lang.Class cannot be cast to
#                       java.lang.reflect.ParameterizedType
-keep,allowobfuscation,allowshrinking class kotlin.coroutines.Continuation
-keep,allowobfuscation,allowshrinking interface retrofit2.Call
-keep,allowobfuscation,allowshrinking class retrofit2.Response

# Retrofit 서비스 인터페이스의 애노테이션 달린 메서드 시그니처 보존
-keepclassmembers,allowshrinking,allowobfuscation interface * {
    @retrofit2.http.* <methods>;
}
-dontwarn retrofit2.**
-dontwarn org.codehaus.mojo.animal_sniffer.IgnoreJRERequirement
-dontwarn javax.annotation.**

# Gson: TypeToken 의 제네릭 상속 관계와 @SerializedName 필드명 보존
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keepclassmembers,allowobfuscation class * {
    @com.google.gson.annotations.SerializedName <fields>;
}
-dontwarn com.google.gson.**
