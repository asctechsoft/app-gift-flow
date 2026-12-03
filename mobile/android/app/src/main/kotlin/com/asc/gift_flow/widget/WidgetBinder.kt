package com.asc.gift_flow.widget

import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import com.asc.gift_flow.MainActivity
import com.asc.gift_flow.R
import es.antonborri.home_widget.HomeWidgetLaunchIntent

/** Gắn dữ liệu (Flutter lưu qua home_widget) và hành động chạm vào RemoteViews. */
object WidgetBinder {
    private fun launch(ctx: Context, route: String) =
        HomeWidgetLaunchIntent.getActivity(ctx, MainActivity::class.java, Uri.parse("giftflow://$route"))

    private fun text(v: RemoteViews, id: Int, s: String?, hideIfEmpty: Boolean = false) {
        v.setTextViewText(id, s ?: "")
        v.setViewVisibility(id, if (hideIfEmpty && s.isNullOrEmpty()) View.GONE else View.VISIBLE)
    }

    /** Đếm ngược sự kiện: chạm mở Trang chủ. */
    fun countdown(ctx: Context, d: SharedPreferences, medium: Boolean): RemoteViews {
        val v = RemoteViews(
            ctx.packageName,
            if (medium) R.layout.widget_countdown_medium else R.layout.widget_countdown_small,
        )
        text(v, R.id.w_cd_days, d.getString("w_cd_days", "—"))
        text(v, R.id.w_cd_unit, d.getString("w_cd_unit", ""), true)
        if (medium) {
            text(v, R.id.w_cd_title, d.getString("w_cd_title", "GiftFlow AI"))
            text(v, R.id.w_cd_date, d.getString("w_cd_date", ""), true)
        }
        v.setOnClickPendingIntent(R.id.widget_root, launch(ctx, "home"))
        return v
    }

    /** Công việc hôm nay: chạm mở kế hoạch. */
    fun tasks(ctx: Context, d: SharedPreferences, medium: Boolean): RemoteViews {
        val v = RemoteViews(
            ctx.packageName,
            if (medium) R.layout.widget_tasks_medium else R.layout.widget_tasks_small,
        )
        if (medium) {
            text(v, R.id.w_tk_title, d.getString("w_tk_title", ""))
            text(v, R.id.w_tk_sub, d.getString("w_tk_sub", ""))
            val rows = intArrayOf(R.id.w_tk1_row, R.id.w_tk2_row, R.id.w_tk3_row)
            val marks = intArrayOf(R.id.w_tk1_mark, R.id.w_tk2_mark, R.id.w_tk3_mark)
            val labels = intArrayOf(R.id.w_tk1, R.id.w_tk2, R.id.w_tk3)
            for (i in 0..2) {
                val title = d.getString("w_tk${i + 1}", "") ?: ""
                val done = d.getString("w_tk${i + 1}_done", "0") == "1"
                v.setViewVisibility(rows[i], if (title.isEmpty()) View.GONE else View.VISIBLE)
                v.setTextViewText(labels[i], title)
                v.setTextViewText(marks[i], if (done) "✔" else "○")
            }
        } else {
            text(v, R.id.w_tk_count, d.getString("w_tk_count", "0"))
            text(v, R.id.w_tk_unit, d.getString("w_tk_unit", ""))
        }
        v.setOnClickPendingIntent(R.id.widget_root, launch(ctx, "plan"))
        return v
    }

    /** Thống kê tiền mừng: chạm mở màn thống kê. */
    fun stats(ctx: Context, d: SharedPreferences, medium: Boolean): RemoteViews {
        val v = RemoteViews(
            ctx.packageName,
            if (medium) R.layout.widget_stats_medium else R.layout.widget_stats_small,
        )
        text(v, R.id.w_st_bal_label, d.getString("w_st_bal_label", ""))
        if (medium) {
            text(v, R.id.w_st_title, d.getString("w_st_title", ""))
            text(v, R.id.w_st_in_label, d.getString("w_st_in_label", ""))
            text(v, R.id.w_st_in, d.getString("w_st_in", "0 đ"))
            text(v, R.id.w_st_out_label, d.getString("w_st_out_label", ""))
            text(v, R.id.w_st_out, d.getString("w_st_out", "0 đ"))
            text(v, R.id.w_st_bal, d.getString("w_st_bal", "0 đ"))
        } else {
            text(v, R.id.w_st_bal_short, d.getString("w_st_bal_short", "0 đ"))
        }
        v.setOnClickPendingIntent(R.id.widget_root, launch(ctx, "stats"))
        return v
    }
}
