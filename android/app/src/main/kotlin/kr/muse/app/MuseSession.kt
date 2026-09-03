package kr.muse.app

import android.content.Context

/**
 * 네이티브 서비스가 서버에 업로드할 때 필요한 인증 정보를 보관한다.
 *
 * 알림 리스너 서비스는 앱(Activity)이 죽은 뒤에도 살아 있으므로, Flutter 쪽
 * Supabase 세션을 그대로 쓸 수 없다. 로그인/세션 복원 시점에 Flutter 가
 * 토큰을 여기에 넣어 주고, 서비스는 이 값으로 직접 REST 를 호출한다.
 *
 * 액세스 토큰은 만료되므로 리프레시 토큰도 함께 저장해 두고,
 * 401 이 오면 [SupabaseUploader] 가 갱신한 뒤 여기에 다시 써 넣는다.
 */
class MuseSession(context: Context) {

    private val prefs =
        context.applicationContext.getSharedPreferences(FILE, Context.MODE_PRIVATE)

    var accessToken: String?
        get() = prefs.getString(KEY_ACCESS, null)
        set(v) = prefs.edit().putString(KEY_ACCESS, v).apply()

    var refreshToken: String?
        get() = prefs.getString(KEY_REFRESH, null)
        set(v) = prefs.edit().putString(KEY_REFRESH, v).apply()

    val userId: String? get() = prefs.getString(KEY_USER, null)
    val supabaseUrl: String? get() = prefs.getString(KEY_URL, null)
    val anonKey: String? get() = prefs.getString(KEY_ANON, null)

    /** 업로드에 필요한 값이 모두 있는지 */
    val isReady: Boolean
        get() = !accessToken.isNullOrBlank() &&
            !userId.isNullOrBlank() &&
            !supabaseUrl.isNullOrBlank() &&
            !anonKey.isNullOrBlank()

    fun save(
        accessToken: String,
        refreshToken: String?,
        userId: String,
        supabaseUrl: String,
        anonKey: String,
    ) {
        prefs.edit()
            .putString(KEY_ACCESS, accessToken)
            .putString(KEY_REFRESH, refreshToken)
            .putString(KEY_USER, userId)
            .putString(KEY_URL, supabaseUrl.trimEnd('/'))
            .putString(KEY_ANON, anonKey)
            .apply()
    }

    fun clear() {
        prefs.edit().clear().apply()
    }

    // ── 감상 기록 중복 방지 ────────────────────────────────
    // 같은 곡의 일시정지/재개를 매번 기록하지 않는다. 서비스가 재시작돼도
    // 유지돼야 하므로 메모리가 아니라 여기에 둔다.

    var lastHistoryKey: String?
        get() = prefs.getString(KEY_LAST_HISTORY, null)
        set(v) = prefs.edit().putString(KEY_LAST_HISTORY, v).apply()

    /** 마지막으로 서버에 올린 재생 상태 (title|artist|isPlaying) */
    var lastUploadKey: String?
        get() = prefs.getString(KEY_LAST_UPLOAD, null)
        set(v) = prefs.edit().putString(KEY_LAST_UPLOAD, v).apply()

    companion object {
        private const val FILE = "muse_session"
        private const val KEY_ACCESS = "access_token"
        private const val KEY_REFRESH = "refresh_token"
        private const val KEY_USER = "user_id"
        private const val KEY_URL = "supabase_url"
        private const val KEY_ANON = "anon_key"
        private const val KEY_LAST_HISTORY = "last_history_key"
        private const val KEY_LAST_UPLOAD = "last_upload_key"
    }
}
