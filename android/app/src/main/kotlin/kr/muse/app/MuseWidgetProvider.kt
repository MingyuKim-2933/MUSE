package kr.muse.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.StyleSpan
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

/// 홈 화면 위젯: 친구들의 "지금 듣는 중"을 보여준다.
/// 데이터는 Flutter(home_widget 패키지)가 SharedPreferences에 저장한 값을 읽는다.
class MuseWidgetProvider : AppWidgetProvider() {

    private val accentGreen = Color.parseColor("#3DDC84")
    private val dimGray = Color.parseColor("#4D4661")
    private val nameWhite = Color.WHITE
    private val songDim = Color.parseColor("#B3ABC9")

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val data = HomeWidgetPlugin.getData(context)
        val rowIds = listOf(R.id.widget_row1, R.id.widget_row2, R.id.widget_row3)
        val dotIds = listOf(R.id.widget_dot1, R.id.widget_dot2, R.id.widget_dot3)
        val lineIds = listOf(R.id.widget_line1, R.id.widget_line2, R.id.widget_line3)

        for (widgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.muse_widget)
            var visibleRows = 0

            for (i in 0..2) {
                val name = data.getString("name${i + 1}", null)
                val song = data.getString("song${i + 1}", null)
                if (name.isNullOrEmpty() || song.isNullOrEmpty()) {
                    views.setViewVisibility(rowIds[i], android.view.View.GONE)
                    continue
                }
                visibleRows++
                views.setViewVisibility(rowIds[i], android.view.View.VISIBLE)

                val playing = data.getString("playing${i + 1}", "false") == "true"
                views.setTextColor(dotIds[i], if (playing) accentGreen else dimGray)

                // "이름  곡 — 아티스트" : 이름은 흰색 볼드, 곡 정보는 은은하게
                val text = SpannableStringBuilder()
                text.append(name)
                text.setSpan(StyleSpan(Typeface.BOLD), 0, name.length,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                text.setSpan(ForegroundColorSpan(nameWhite), 0, name.length,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                val start = text.length
                text.append("   $song")
                text.setSpan(ForegroundColorSpan(songDim), start, text.length,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                views.setTextViewText(lineIds[i], text)
            }

            views.setViewVisibility(
                R.id.widget_empty,
                if (visibleRows == 0) android.view.View.VISIBLE else android.view.View.GONE
            )

            val updated = data.getString("updated", "") ?: ""
            views.setTextViewText(
                R.id.widget_updated,
                if (updated.isEmpty()) "🎧" else "🎧 $updated"
            )

            // 위젯 탭 → 앱 실행
            val intent = Intent(context, MainActivity::class.java)
            val pending = PendingIntent.getActivity(
                context, 0, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)

            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
