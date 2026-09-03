package kr.muse.app

import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

/**
 * 알림 리스너 서비스에서 Supabase 로 재생 정보를 올린다.
 *
 * Flutter 의 supabase_flutter 를 쓸 수 없는 자리(앱이 죽은 뒤에도 도는 서비스)
 * 라서 REST 를 직접 호출한다. 액세스 토큰이 만료되면 401 이 오므로,
 * 리프레시 토큰으로 한 번 갱신하고 재시도한다.
 *
 * 모든 메서드는 네트워크를 타므로 반드시 백그라운드 스레드에서 부를 것.
 */
class SupabaseUploader(private val session: MuseSession) {

    /**
     * now_playing 갱신 + (재생 중이고 곡이 바뀌었으면) listening_history 기록.
     *
     * @return 업로드를 실제로 수행했으면 true
     */
    fun upload(title: String, artist: String, source: String, isPlaying: Boolean): Boolean {
        if (!session.isReady) return false

        // 같은 상태를 반복해서 올리지 않는다. 미디어 세션 콜백은 자주 울린다.
        val uploadKey = "$title|$artist|$isPlaying"
        if (uploadKey == session.lastUploadKey) return false

        val uid = session.userId ?: return false
        val now = iso8601(Date())

        val nowPlaying = JSONObject()
            .put("user_id", uid)
            .put("title", title)
            .put("artist", artist)
            .put("source", source)
            .put("is_playing", isPlaying)
            .put("updated_at", now)

        val ok = post(
            path = "/rest/v1/now_playing",
            body = JSONArray().put(nowPlaying).toString(),
            // user_id 가 기본키이므로 upsert 로 동작시킨다
            extraHeaders = mapOf("Prefer" to "resolution=merge-duplicates"),
        )
        if (!ok) return false
        session.lastUploadKey = uploadKey

        // 감상 기록은 재생 중일 때, 곡이 바뀐 경우에만 남긴다.
        val historyKey = "$title|$artist"
        if (isPlaying && historyKey != session.lastHistoryKey) {
            val history = JSONObject()
                .put("user_id", uid)
                .put("title", title)
                .put("artist", artist)
                .put("source", source)
            if (post("/rest/v1/listening_history", JSONArray().put(history).toString())) {
                session.lastHistoryKey = historyKey
            }
        }
        return true
    }

    /** 로그아웃/앱 종료 시 "재생 중 아님"으로 내려 둔다 */
    fun markStopped() {
        if (!session.isReady) return
        val uid = session.userId ?: return
        val body = JSONArray().put(
            JSONObject()
                .put("user_id", uid)
                .put("is_playing", false)
                .put("updated_at", iso8601(Date()))
        )
        post(
            path = "/rest/v1/now_playing",
            body = body.toString(),
            extraHeaders = mapOf("Prefer" to "resolution=merge-duplicates"),
        )
        session.lastUploadKey = null
    }

    // ── 내부 ────────────────────────────────────────────────

    private fun post(
        path: String,
        body: String,
        extraHeaders: Map<String, String> = emptyMap(),
        allowRetry: Boolean = true,
    ): Boolean {
        val code = request(path, body, extraHeaders)
        if (code in 200..299) return true

        // 액세스 토큰 만료 → 한 번만 갱신 후 재시도
        if (code == 401 && allowRetry && refreshAccessToken()) {
            return post(path, body, extraHeaders, allowRetry = false)
        }
        Log.w(TAG, "업로드 실패 ($path): HTTP $code")
        return false
    }

    private fun request(
        path: String,
        body: String,
        extraHeaders: Map<String, String>,
    ): Int {
        val base = session.supabaseUrl ?: return -1
        val anon = session.anonKey ?: return -1
        val token = session.accessToken ?: return -1

        var conn: HttpURLConnection? = null
        return try {
            conn = (URL(base + path).openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                connectTimeout = 10_000
                readTimeout = 10_000
                doOutput = true
                setRequestProperty("Content-Type", "application/json")
                setRequestProperty("apikey", anon)
                setRequestProperty("Authorization", "Bearer $token")
                extraHeaders.forEach { (k, v) -> setRequestProperty(k, v) }
            }
            conn.outputStream.use { it.write(body.toByteArray()) }
            conn.responseCode
        } catch (e: Exception) {
            Log.w(TAG, "요청 실패 ($path): ${e.message}")
            -1
        } finally {
            conn?.disconnect()
        }
    }

    /** 리프레시 토큰으로 액세스 토큰을 새로 받아 저장한다 */
    private fun refreshAccessToken(): Boolean {
        val base = session.supabaseUrl ?: return false
        val anon = session.anonKey ?: return false
        val refresh = session.refreshToken ?: return false

        var conn: HttpURLConnection? = null
        return try {
            val url = URL("$base/auth/v1/token?grant_type=refresh_token")
            conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                connectTimeout = 10_000
                readTimeout = 10_000
                doOutput = true
                setRequestProperty("Content-Type", "application/json")
                setRequestProperty("apikey", anon)
            }
            val payload = JSONObject().put("refresh_token", refresh).toString()
            conn.outputStream.use { it.write(payload.toByteArray()) }

            if (conn.responseCode !in 200..299) {
                Log.w(TAG, "토큰 갱신 실패: HTTP ${conn.responseCode}")
                return false
            }
            val text = conn.inputStream.bufferedReader().use(BufferedReader::readText)
            val json = JSONObject(text)
            val newAccess = json.optString("access_token").takeIf { it.isNotBlank() }
                ?: return false
            session.accessToken = newAccess
            json.optString("refresh_token").takeIf { it.isNotBlank() }?.let {
                session.refreshToken = it
            }
            true
        } catch (e: Exception) {
            Log.w(TAG, "토큰 갱신 오류: ${e.message}")
            false
        } finally {
            conn?.disconnect()
        }
    }

    private fun iso8601(date: Date): String =
        SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }.format(date)

    companion object {
        private const val TAG = "MuseUploader"
    }
}
