package com.example.mystory

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import com.example.mystory.R
import android.util.Log // Log 임포트 추가

class MyWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_layout).apply {
                // Flutter에서 보낼 데이터 키 읽기
                val title = widgetData.getString("app_title", "일정")
                val content = widgetData.getString("app_content", "데이터 로딩 중...")

                // ★ 로그 찍기: 받은 데이터가 무엇인지 안드로이드 스튜디오 Logcat에 출력합니다.
                Log.d("WIDGET_DEBUG", "전달받은 타이틀: $title")
                Log.d("WIDGET_DEBUG", "전달받은 내용: $content")

                // 위젯 화면에 텍스트 적용
                setTextViewText(R.id.widget_title_text, title)
                setTextViewText(R.id.widget_content_text, content)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}