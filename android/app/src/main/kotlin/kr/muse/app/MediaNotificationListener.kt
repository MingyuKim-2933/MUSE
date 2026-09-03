package kr.muse.app

import android.service.notification.NotificationListenerService
import android.util.Log
import java.util.concurrent.Executors

/**
 * 음악 감지와 서버 업로드를 모두 맡는 서비스.
 *
 * 원래는 MediaSessionManager.getActiveSessions() 호출 자격을 얻기 위한 빈
 * 껍데기였고, 실제 로직은 MainActivity 안의 MediaSessionTracker 에 있었다.
 * 그러다 보니 사용자가 앱을 밀어서 닫으면 감지가 멈췄다. 음악 앱은 보통
 * 켜두고 쓰지 않으므로 실제로는 거의 아무것도 공유되지 않았다.
 *
 * 이 서비스는 사용자가 "알림 접근"을 허용하면 시스템이 살려 두므로,
 * 앱이 죽은 뒤에도 감지와 업로드가 이어진다.
 *
 * 앱이 떠 있을 때는 [uiListener] 로 화면에도 같은 정보를 흘려보낸다.
 */
class MediaNotificationListener : NotificationListenerService() {

    private var tracker: MediaSessionTracker? = null
    private lateinit var session: MuseSession
    private lateinit var uploader: SupabaseUploader

    // 업로드는 네트워크를 타므로 시스템 콜백 스레드에서 하면 안 된다.
    private val io = Executors.newSingleThreadExecutor()

    override fun onListenerConnected() {
        super.onListenerConnected()
        session = MuseSession(this)
        uploader = SupabaseUploader(session)

        instance = this
        tracker = MediaSessionTracker(this) { track -> onTrack(track) }.also {
            runCatching { it.start() }
                .onFailure { e -> Log.w(TAG, "트래커 시작 실패: ${e.message}") }
        }
        Log.i(TAG, "알림 리스너 연결됨 — 감지 시작")
    }

    override fun onListenerDisconnected() {
        tracker?.stop()
        tracker = null
        instance = null
        Log.i(TAG, "알림 리스너 연결 해제됨")
        super.onListenerDisconnected()
    }

    override fun onDestroy() {
        tracker?.stop()
        tracker = null
        instance = null
        io.shutdown()
        super.onDestroy()
    }

    private fun onTrack(track: MediaSessionTracker.Track) {
        // 화면이 떠 있으면 즉시 반영 (업로드 성공 여부와 무관하게)
        uiListener?.invoke(track)

        // 로그인 전이면 올릴 곳이 없다. 로그인 후 다시 재생하면 그때 올라간다.
        if (!session.isReady) return

        io.execute {
            runCatching {
                uploader.upload(
                    title = track.title,
                    artist = track.artist,
                    source = sourceOf(track.packageName),
                    isPlaying = track.isPlaying,
                )
            }.onFailure { e -> Log.w(TAG, "업로드 중 오류: ${e.message}") }
        }
    }

    /** 서버의 now_playing.source 값과 맞춘다 (Dart MusicSource.name) */
    private fun sourceOf(packageName: String): String = when (packageName) {
        "com.iloen.melon" -> "melon"
        "com.ktmusic.geniemusic" -> "genie"
        "skplanet.musicmate" -> "flo"
        "com.google.android.apps.youtube.music" -> "youtubeMusic"
        "com.spotify.music" -> "spotify"
        "com.naver.vibe" -> "vibe"
        "com.neowiz.android.bugs" -> "bugs"
        "com.apple.android.music" -> "appleMusic"
        else -> "unknown"
    }

    companion object {
        private const val TAG = "MuseListener"

        /** 현재 살아 있는 서비스 인스턴스 (앱이 상태를 물어볼 때 사용) */
        @Volatile
        private var instance: MediaNotificationListener? = null

        /**
         * 앱이 떠 있는 동안 화면 갱신용 콜백.
         * MainActivity 가 EventChannel 을 열면 붙이고, 닫으면 뗀다.
         */
        @Volatile
        var uiListener: ((MediaSessionTracker.Track) -> Unit)? = null

        /** 서비스가 붙어 있는지 (권한 허용 + 시스템 바인딩 완료) */
        fun isRunning(): Boolean = instance != null

        /** 앱이 새로 열렸을 때 현재 재생 중인 곡을 한 번 받아온다 */
        fun requestCurrent() {
            instance?.tracker?.emitCurrent()
        }
    }
}
