package kr.muse.app

import android.content.ComponentName
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.service.notification.NotificationListenerService
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * 음악 감지 자체는 [MediaNotificationListener] 가 한다. 앱이 죽어도 계속
 * 돌아야 하기 때문이다. 여기서는 화면에 보여줄 값만 받아 Flutter 로 넘기고,
 * 서비스가 업로드에 쓸 인증 정보를 저장해 준다.
 */
class MainActivity : FlutterActivity() {

    private val mainHandler = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val session = MuseSession(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "muse/media")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasNotificationAccess" -> result.success(hasNotificationAccess())

                    "openNotificationAccessSettings" -> {
                        startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                        result.success(null)
                    }

                    // 서비스가 앱과 무관하게 업로드할 수 있도록 세션을 넘겨 둔다
                    "saveSession" -> {
                        val accessToken = call.argument<String>("accessToken")
                        val userId = call.argument<String>("userId")
                        val supabaseUrl = call.argument<String>("supabaseUrl")
                        val anonKey = call.argument<String>("anonKey")
                        if (accessToken == null || userId == null ||
                            supabaseUrl == null || anonKey == null
                        ) {
                            result.error("bad_args", "세션 정보가 부족합니다", null)
                        } else {
                            session.save(
                                accessToken = accessToken,
                                refreshToken = call.argument<String>("refreshToken"),
                                userId = userId,
                                supabaseUrl = supabaseUrl,
                                anonKey = anonKey,
                            )
                            result.success(true)
                        }
                    }

                    "clearSession" -> {
                        // 로그아웃 시 마지막 상태를 내려 두고 토큰을 지운다
                        val uploader = SupabaseUploader(session)
                        io.execute {
                            runCatching { uploader.markStopped() }
                            session.clear()
                        }
                        result.success(true)
                    }

                    // 서비스가 실제로 붙어 있는지 (권한만 켜고 재부팅 전인 경우 대비)
                    "isServiceRunning" -> {
                        // 권한은 있는데 서비스가 안 붙어 있으면 재바인딩을 요청한다.
                        // 앱 업데이트 직후 시스템이 리스너를 다시 붙이지 않는
                        // 경우가 있어, 그대로 두면 감지가 통째로 멈춘다.
                        if (hasNotificationAccess() && !MediaNotificationListener.isRunning()) {
                            runCatching {
                                NotificationListenerService.requestRebind(
                                    ComponentName(this, MediaNotificationListener::class.java)
                                )
                            }
                        }
                        result.success(MediaNotificationListener.isRunning())
                    }

                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "muse/media_events")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    MediaNotificationListener.uiListener = { track ->
                        mainHandler.post {
                            events.success(
                                mapOf(
                                    "title" to track.title,
                                    "artist" to track.artist,
                                    "package" to track.packageName,
                                    "isPlaying" to track.isPlaying,
                                )
                            )
                        }
                    }
                    // 앱을 새로 열었을 때 이미 재생 중이던 곡을 바로 보여준다
                    MediaNotificationListener.requestCurrent()
                }

                override fun onCancel(arguments: Any?) {
                    MediaNotificationListener.uiListener = null
                }
            })
    }

    private fun hasNotificationAccess(): Boolean {
        val component = ComponentName(this, MediaNotificationListener::class.java)
        val enabled = Settings.Secure.getString(
            contentResolver, "enabled_notification_listeners"
        ) ?: return false
        return enabled.split(":").any {
            ComponentName.unflattenFromString(it) == component
        }
    }

    override fun onDestroy() {
        MediaNotificationListener.uiListener = null
        io.shutdown()
        super.onDestroy()
    }
}
