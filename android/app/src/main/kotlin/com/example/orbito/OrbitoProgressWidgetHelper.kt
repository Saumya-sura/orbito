package com.example.orbito

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.DashPathEffect
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.util.Log
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

enum class ProgressWidgetKind {
    MOMENTUM,
    RADAR,
    GOAL,
    WORKLOAD,
    DAYFLOW,
    RINGS,
    HUB
}

/**
 * Renders anti-aliased Spatial Dark progress charts onto lightweight 480x190 ARGB_8888
 * bitmaps (~365 KB, safely below Android Binder Parcel limits) for all 7 Progress widgets.
 */
object OrbitoProgressWidgetHelper {
    private const val BITMAP_W = 480
    private const val BITMAP_H = 190

    private val C_CYAN = Color.parseColor("#38BDF8")
    private val C_INDIGO = Color.parseColor("#818CF8")
    private val C_EMERALD = Color.parseColor("#34D399")
    private val C_AMBER = Color.parseColor("#FBBF24")
    private val C_VIOLET = Color.parseColor("#C084FC")
    private val C_ROSE = Color.parseColor("#FB7185")
    private val C_GRID = Color.argb(42, 148, 163, 184)
    private val C_MUTED = Color.parseColor("#94A3B8")
    private val C_TEXT = Color.parseColor("#F8FAFC")

    fun updateWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
        kind: ProgressWidgetKind
    ) {
        OrbitoWidgetSafe.runGuarded("Progress_$kind") {
            OrbitoWidgetSafe.updateIdsSafely("Progress_$kind", appWidgetIds) { appWidgetId ->
                val surface = OrbitoWidgetSafe.readString(
                    widgetData,
                    "prog_surface_$appWidgetId",
                    "spatial"
                )
                val windowDays = OrbitoWidgetSafe.readString(
                    widgetData,
                    "prog_window_$appWidgetId",
                    "30"
                )
                val selectedGoalId = OrbitoWidgetSafe.readString(
                    widgetData,
                    "prog_goal_id_$appWidgetId",
                    ""
                )

                val render = buildRenderData(
                    prefs = widgetData,
                    kind = kind,
                    windowDays = windowDays,
                    selectedGoalId = selectedGoalId
                )
                val bitmap = try {
                    renderChartBitmap(kind, render.json)
                } catch (t: Throwable) {
                    Log.w("OrbitoWidgets", "Chart bitmap fallback for $kind", t)
                    null
                }

                val isLight = surface == "light"
                val bgRes = when (surface) {
                    "oled" -> R.drawable.widget_card_dark
                    "light" -> R.drawable.widget_card_light
                    else -> R.drawable.widget_card_spatial
                }
                val titleColor = if (isLight) Color.parseColor("#0F172A") else C_TEXT
                val footerColor = if (isLight) Color.parseColor("#64748B") else C_MUTED

                val views = RemoteViews(context.packageName, R.layout.orbito_progress_chart_widget).apply {
                    setInt(R.id.widget_prog_container, "setBackgroundResource", bgRes)
                    setTextViewText(R.id.widget_prog_tag, render.tag)
                    setTextViewText(R.id.widget_prog_badge, render.badge)
                    setTextColor(R.id.widget_prog_badge, render.badgeColor)
                    setTextViewText(R.id.widget_prog_title, render.title)
                    setTextColor(R.id.widget_prog_title, titleColor)
                    setTextViewText(R.id.widget_prog_metric, render.metric)
                    setTextColor(R.id.widget_prog_metric, render.metricColor)
                    setTextViewText(R.id.widget_prog_footer, render.footer)
                    setTextColor(R.id.widget_prog_footer, footerColor)

                    if (bitmap != null) {
                        setImageViewBitmap(R.id.widget_prog_chart_img, bitmap)
                    }

                    OrbitoWidgetIntents.activity(context, render.openUri)
                        ?.let { setOnClickPendingIntent(R.id.widget_prog_container, it) }

                    OrbitoWidgetIntents.background(context, "orbito://bg/refresh")
                        ?.let { setOnClickPendingIntent(R.id.widget_prog_refresh, it) }
                }
                appWidgetManager.updateAppWidget(appWidgetId, views)
            }
        }
    }

    private data class RenderMeta(
        val tag: String,
        val badge: String,
        val badgeColor: Int,
        val title: String,
        val metric: String,
        val metricColor: Int,
        val footer: String,
        val openUri: String,
        val json: JSONObject
    )

    private fun parseJson(raw: String): JSONObject {
        return try {
            if (raw.isBlank()) JSONObject() else JSONObject(raw)
        } catch (_: Throwable) {
            JSONObject()
        }
    }

    private fun buildRenderData(
        prefs: SharedPreferences,
        kind: ProgressWidgetKind,
        windowDays: String = "30",
        selectedGoalId: String = ""
    ): RenderMeta {
        return when (kind) {
            ProgressWidgetKind.MOMENTUM -> {
                val json = parseJson(OrbitoWidgetSafe.readString(prefs, "progress_momentum_json", ""))
                val effectiveJson = if (windowDays == "7") {
                    val copy = JSONObject(json.toString())
                    val orig = json.optJSONArray("scores")
                    if (orig != null && orig.length() > 7) {
                        val sliced = JSONArray()
                        for (i in max(0, orig.length() - 7) until orig.length()) {
                            sliced.put(orig.optDouble(i))
                        }
                        copy.put("scores", sliced)
                    }
                    copy
                } else {
                    json
                }
                val score = effectiveJson.optInt("score", 72)
                val delta = effectiveJson.optInt("delta", 8)
                val sub = effectiveJson.optString("subtitle", "30D avg 68 • +8% vs last wk")
                val sign = if (delta >= 0) "+" else ""
                RenderMeta(
                    tag = "ORBITO • MOMENTUM",
                    badge = "$sign$delta%",
                    badgeColor = if (delta >= 0) C_EMERALD else C_AMBER,
                    title = if (windowDays == "7") "Unified Momentum (7D)" else "Unified Momentum (30D)",
                    metric = "$score/100",
                    metricColor = C_CYAN,
                    footer = sub,
                    openUri = "orbito://insights?tab=progress",
                    json = effectiveJson
                )
            }
            ProgressWidgetKind.RADAR -> {
                val json = parseJson(OrbitoWidgetSafe.readString(prefs, "progress_radar_json", ""))
                val score = json.optInt("score", 78)
                val delta = json.optInt("delta", 9)
                val sign = if (delta >= 0) "+" else ""
                RenderMeta(
                    tag = "ORBITO • BALANCE RADAR",
                    badge = "$sign$delta vs prev",
                    badgeColor = if (delta >= 0) C_EMERALD else C_AMBER,
                    title = "6-Axis Life Orbit",
                    metric = "$score%",
                    metricColor = C_INDIGO,
                    footer = "Focus • Habits • Tasks • Goals • Routines • Notes",
                    openUri = "orbito://insights?tab=progress",
                    json = json
                )
            }
            ProgressWidgetKind.GOAL -> {
                val rootJson = parseJson(OrbitoWidgetSafe.readString(prefs, "progress_goal_burnup_json", ""))
                var json = rootJson
                if (selectedGoalId.isNotBlank()) {
                    val goalsArr = rootJson.optJSONArray("goals")
                    if (goalsArr != null) {
                        for (i in 0 until goalsArr.length()) {
                            val item = goalsArr.optJSONObject(i) ?: continue
                            if (item.optString("id") == selectedGoalId) {
                                json = item
                                break
                            }
                        }
                    }
                }
                val title = json.optString("title", "Strategic Goal Burnup")
                val actual = json.optInt("actual", 64)
                val ideal = json.optInt("ideal", 58)
                val status = json.optString("status", "On Track")
                val ahead = json.optBoolean("ahead", true)
                val horizon = json.optString("horizon", "Tap Goals to update milestones")
                RenderMeta(
                    tag = "ORBITO • GOAL BURNUP",
                    badge = status,
                    badgeColor = if (ahead) C_EMERALD else C_AMBER,
                    title = title,
                    metric = "$actual%",
                    metricColor = if (ahead) C_EMERALD else C_AMBER,
                    footer = "$horizon • Ideal $ideal%",
                    openUri = "orbito://planner?tab=goals",
                    json = json
                )
            }
            ProgressWidgetKind.WORKLOAD -> {
                val json = parseJson(OrbitoWidgetSafe.readString(prefs, "progress_workload_json", ""))
                val reality = json.optInt("reality", 84)
                RenderMeta(
                    tag = "ORBITO • WORKLOAD REALITY",
                    badge = "7 DAYS",
                    badgeColor = C_CYAN,
                    title = "Planned vs. Completed",
                    metric = "$reality%",
                    metricColor = C_CYAN,
                    footer = "Grey = Planned • Cyan = Done • Amber = Heavy day",
                    openUri = "orbito://insights?tab=progress",
                    json = json
                )
            }
            ProgressWidgetKind.DAYFLOW -> {
                val json = parseJson(OrbitoWidgetSafe.readString(prefs, "progress_dayflow_json", ""))
                val peak = json.optString("peak", "Morning (48%)")
                RenderMeta(
                    tag = "ORBITO • DAY-FLOW",
                    badge = "14D STREAM",
                    badgeColor = C_AMBER,
                    title = "Energy by Time of Day",
                    metric = peak,
                    metricColor = C_AMBER,
                    footer = "Gold Morning • Cyan Afternoon • Indigo Eve • Purple Night",
                    openUri = "orbito://insights?tab=progress",
                    json = json
                )
            }
            ProgressWidgetKind.RINGS -> {
                val json = parseJson(OrbitoWidgetSafe.readString(prefs, "progress_rings_json", ""))
                val closedCount = json.optInt("closedCount", 0)
                val streak = json.optInt("streak", 0)
                val focus = json.optInt("focus", 0)
                val fQuota = max(15, json.optInt("focusQuota", 60))
                val habits = json.optInt("habits", 0)
                val hTotal = json.optInt("habitsTotal", 0)
                val tasks = json.optInt("tasks", 0)
                val tTarget = json.optInt("tasksTarget", 3)
                RenderMeta(
                    tag = "ORBITO • ORBIT RINGS",
                    badge = "${streak}d streak",
                    badgeColor = C_EMERALD,
                    title = "$closedCount/7 Full Orbits",
                    metric = "${focus}m/${fQuota}m",
                    metricColor = C_CYAN,
                    footer = "Habits $habits/$hTotal • Tasks $tasks/$tTarget",
                    openUri = "orbito://action/open",
                    json = json
                )
            }
            ProgressWidgetKind.HUB -> {
                val json = parseJson(OrbitoWidgetSafe.readString(prefs, "progress_hub_json", ""))
                val mom = json.optInt("momentum", 72)
                val delta = json.optInt("delta", 8)
                val bal = json.optInt("balance", 78)
                val streak = json.optInt("streak", 0)
                val lead = json.optString("goalLead", "Active")
                val sign = if (delta >= 0) "+" else ""
                RenderMeta(
                    tag = "ORBITO • PROGRESS HUB",
                    badge = "$sign$delta% • ${streak}d",
                    badgeColor = C_EMERALD,
                    title = "Rings + Momentum + Balance",
                    metric = "$mom",
                    metricColor = C_CYAN,
                    footer = "Balance $bal% • Goal: $lead",
                    openUri = "orbito://insights?tab=progress",
                    json = json
                )
            }
        }
    }

    private fun renderChartBitmap(kind: ProgressWidgetKind, json: JSONObject): Bitmap {
        val bmp = Bitmap.createBitmap(BITMAP_W, BITMAP_H, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        when (kind) {
            ProgressWidgetKind.MOMENTUM -> drawMomentumCurve(canvas, json)
            ProgressWidgetKind.RADAR -> drawRadar(canvas, json)
            ProgressWidgetKind.GOAL -> drawGoalBurnup(canvas, json)
            ProgressWidgetKind.WORKLOAD -> drawWorkloadBars(canvas, json)
            ProgressWidgetKind.DAYFLOW -> drawDayFlowBars(canvas, json)
            ProgressWidgetKind.RINGS -> drawOrbitRings(canvas, json)
            ProgressWidgetKind.HUB -> drawHubCombo(canvas, json)
        }
        return bmp
    }

    private fun drawMomentumCurve(canvas: Canvas, json: JSONObject) {
        val arr = json.optJSONArray("scores")
        val pts = mutableListOf<Float>()
        if (arr != null && arr.length() >= 2) {
            for (i in 0 until arr.length()) {
                pts.add(arr.optDouble(i, 50.0).toFloat().coerceIn(0f, 100f))
            }
        } else {
            pts.addAll(listOf(42f, 48f, 45f, 56f, 61f, 58f, 68f, 74f, 70f, 79f, 84f))
        }

        val padL = 16f
        val padR = 16f
        val padT = 14f
        val padB = 14f
        val w = BITMAP_W - padL - padR
        val h = BITMAP_H - padT - padB

        val gridPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = C_GRID
            strokeWidth = 1.5f
            pathEffect = DashPathEffect(floatArrayOf(6f, 6f), 0f)
        }
        for (f in listOf(0.25f, 0.5f, 0.75f)) {
            val y = padT + h * f
            canvas.drawLine(padL, y, BITMAP_W - padR, y, gridPaint)
        }

        val linePath = Path()
        val areaPath = Path()
        var lastX = padL
        var lastY = padT + h
        for (i in pts.indices) {
            val x = padL + (i.toFloat() / max(1, pts.size - 1)) * w
            val y = padT + h - (pts[i] / 100f) * h
            if (i == 0) {
                linePath.moveTo(x, y)
                areaPath.moveTo(x, padT + h)
                areaPath.lineTo(x, y)
            } else {
                val cx = (lastX + x) / 2f
                linePath.quadTo(cx, lastY, x, y)
                areaPath.quadTo(cx, lastY, x, y)
            }
            lastX = x
            lastY = y
        }
        areaPath.lineTo(lastX, padT + h)
        areaPath.close()

        val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, padT, 0f, padT + h,
                Color.argb(95, 56, 189, 248),
                Color.argb(5, 56, 189, 248),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawPath(areaPath, fillPaint)

        val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = C_CYAN
            style = Paint.Style.STROKE
            strokeWidth = 4.2f
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        canvas.drawPath(linePath, strokePaint)

        val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = C_CYAN }
        canvas.drawCircle(lastX, lastY, 6.5f, dotPaint)
    }

    private fun drawRadar(canvas: Canvas, json: JSONObject) {
        val cx = 115f
        val cy = BITMAP_H / 2f
        val maxR = 66f
        val labels = mutableListOf<String>()
        val curr = mutableListOf<Float>()
        val prev = mutableListOf<Float>()

        val arr = json.optJSONArray("axes")
        if (arr != null && arr.length() >= 3) {
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                labels.add(o.optString("label", ""))
                curr.add(o.optDouble("curr", 60.0).toFloat().coerceIn(0f, 100f))
                prev.add(o.optDouble("prev", 45.0).toFloat().coerceIn(0f, 100f))
            }
        }
        if (labels.size < 3) {
            labels.addAll(listOf("Focus", "Habits", "Tasks", "Goals", "Routines", "Notes"))
            curr.addAll(listOf(84f, 88f, 76f, 82f, 72f, 65f))
            prev.addAll(listOf(66f, 78f, 70f, 60f, 64f, 48f))
        }

        val n = labels.size
        fun pt(idx: Int, pct: Float): Pair<Float, Float> {
            val ang = (-Math.PI / 2.0) + (idx * 2.0 * Math.PI / n)
            val r = (pct / 100f) * maxR
            return Pair(cx + (cos(ang) * r).toFloat(), cy + (sin(ang) * r).toFloat())
        }

        val gridPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = C_GRID
            style = Paint.Style.STROKE
            strokeWidth = 1.5f
        }
        for (lvl in listOf(33f, 66f, 100f)) {
            val p = Path()
            for (i in 0 until n) {
                val (x, y) = pt(i, lvl)
                if (i == 0) p.moveTo(x, y) else p.lineTo(x, y)
            }
            p.close()
            canvas.drawPath(p, gridPaint)
        }
        for (i in 0 until n) {
            val (x, y) = pt(i, 100f)
            canvas.drawLine(cx, cy, x, y, gridPaint)
        }

        val prevPath = Path()
        val currPath = Path()
        for (i in 0 until n) {
            val (px, py) = pt(i, prev[i])
            val (qx, qy) = pt(i, curr[i])
            if (i == 0) {
                prevPath.moveTo(px, py)
                currPath.moveTo(qx, qy)
            } else {
                prevPath.lineTo(px, py)
                currPath.lineTo(qx, qy)
            }
        }
        prevPath.close()
        currPath.close()

        canvas.drawPath(prevPath, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(30, 129, 140, 248)
            style = Paint.Style.FILL
        })
        canvas.drawPath(prevPath, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = C_INDIGO
            style = Paint.Style.STROKE
            strokeWidth = 2.2f
            pathEffect = DashPathEffect(floatArrayOf(5f, 4f), 0f)
        })

        canvas.drawPath(currPath, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(65, 56, 189, 248)
            style = Paint.Style.FILL
        })
        canvas.drawPath(currPath, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = C_CYAN
            style = Paint.Style.STROKE
            strokeWidth = 3.2f
        })

        // Right-side clean legend rows
        val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = C_TEXT
            textSize = 18f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val valPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = C_CYAN
            textSize = 18f
            textAlign = Paint.Align.RIGHT
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        var rowY = 30f
        for (i in 0 until min(6, n)) {
            canvas.drawText(labels[i], 228f, rowY, textPaint)
            canvas.drawText("${curr[i].toInt()}%", 464f, rowY, valPaint)
            rowY += 29f
        }
    }

    private fun drawGoalBurnup(canvas: Canvas, json: JSONObject) {
        val arr = json.optJSONArray("steps")
        val steps = mutableListOf<Float>()
        if (arr != null && arr.length() >= 2) {
            for (i in 0 until arr.length()) {
                steps.add(arr.optDouble(i, 0.0).toFloat().coerceIn(0f, 100f))
            }
        } else {
            steps.addAll(listOf(0f, 12f, 22f, 34f, 46f, 55f, 64f, 72f))
        }
        val idealEnd = json.optDouble("ideal", 60.0).toFloat().coerceIn(0f, 100f)
        val ahead = json.optBoolean("ahead", true)
        val accent = if (ahead) C_EMERALD else C_AMBER

        val padL = 22f
        val padR = 22f
        val padT = 16f
        val padB = 18f
        val w = BITMAP_W - padL - padR
        val h = BITMAP_H - padT - padB

        val gridPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = C_GRID
            strokeWidth = 1.5f
        }
        for (f in listOf(0.25f, 0.5f, 0.75f, 1.0f)) {
            val y = padT + h * f
            canvas.drawLine(padL, y, BITMAP_W - padR, y, gridPaint)
        }

        // Ideal diagonal dashed line
        val idealYEnd = padT + h - (idealEnd / 100f) * h
        canvas.drawLine(padL, padT + h, padL + w, idealYEnd, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = C_MUTED
            strokeWidth = 2.6f
            pathEffect = DashPathEffect(floatArrayOf(8f, 6f), 0f)
        })

        // Actual progress path
        val linePath = Path()
        val areaPath = Path()
        var lx = padL
        var ly = padT + h
        for (i in steps.indices) {
            val x = padL + (i.toFloat() / max(1, steps.size - 1)) * w
            val y = padT + h - (steps[i] / 100f) * h
            if (i == 0) {
                linePath.moveTo(x, y)
                areaPath.moveTo(x, padT + h)
                areaPath.lineTo(x, y)
            } else {
                linePath.lineTo(x, y)
                areaPath.lineTo(x, y)
            }
            lx = x
            ly = y
        }
        areaPath.lineTo(lx, padT + h)
        areaPath.close()

        canvas.drawPath(areaPath, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, padT, 0f, padT + h,
                Color.argb(80, Color.red(accent), Color.green(accent), Color.blue(accent)),
                Color.argb(5, Color.red(accent), Color.green(accent), Color.blue(accent)),
                Shader.TileMode.CLAMP
            )
        })
        canvas.drawPath(linePath, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = accent
            style = Paint.Style.STROKE
            strokeWidth = 4.2f
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        })

        val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = accent }
        for (i in steps.indices) {
            val x = padL + (i.toFloat() / max(1, steps.size - 1)) * w
            val y = padT + h - (steps[i] / 100f) * h
            canvas.drawCircle(x, y, if (i == steps.lastIndex) 7f else 4f, dotPaint)
        }
    }

    private fun drawWorkloadBars(canvas: Canvas, json: JSONObject) {
        val arr = json.optJSONArray("days")
        val items = mutableListOf<Triple<String, Float, Pair<Float, Boolean>>>()
        if (arr != null && arr.length() > 0) {
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                items.add(
                    Triple(
                        o.optString("d", ""),
                        o.optDouble("p", 0.0).toFloat(),
                        Pair(o.optDouble("c", 0.0).toFloat(), o.optInt("o", 0) == 1)
                    )
                )
            }
        }
        if (items.isEmpty()) {
            listOf("M", "T", "W", "T", "F", "S", "S").forEachIndexed { i, d ->
                items.add(Triple(d, 150f, Pair(125f - i * 5f, i == 2)))
            }
        }

        var maxM = 120f
        for (it in items) {
            maxM = max(maxM, max(it.second, it.third.first))
        }

        val padL = 18f
        val padR = 18f
        val padT = 14f
        val padB = 30f
        val w = BITMAP_W - padL - padR
        val h = BITMAP_H - padT - padB
        val step = w / items.size

        val plannedPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(85, 148, 163, 184)
        }
        val labelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = C_MUTED
            textSize = 18f
            textAlign = Paint.Align.CENTER
        }

        items.forEachIndexed { idx, it ->
            val cx = padL + idx * step + step / 2f
            val ph = (it.second / maxM) * h
            val ch = (it.third.first / maxM) * h
            val barW = 18f

            canvas.drawRoundRect(
                RectF(cx - barW - 2f, padT + h - ph, cx - 2f, padT + h),
                5f, 5f, plannedPaint
            )
            val donePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = if (it.third.second) C_AMBER else C_CYAN
            }
            canvas.drawRoundRect(
                RectF(cx + 2f, padT + h - ch, cx + barW + 2f, padT + h),
                5f, 5f, donePaint
            )
            canvas.drawText(it.first, cx, BITMAP_H - 6f, labelPaint)
        }
    }

    private fun drawDayFlowBars(canvas: Canvas, json: JSONObject) {
        val arr = json.optJSONArray("days")
        val rows = mutableListOf<FloatArray>()
        if (arr != null && arr.length() > 0) {
            for (i in 0 until arr.length()) {
                val inner = arr.optJSONArray(i) ?: continue
                rows.add(
                    floatArrayOf(
                        inner.optDouble(0, 0.0).toFloat(),
                        inner.optDouble(1, 0.0).toFloat(),
                        inner.optDouble(2, 0.0).toFloat(),
                        inner.optDouble(3, 0.0).toFloat()
                    )
                )
            }
        }
        if (rows.isEmpty()) {
            repeat(14) { i ->
                rows.add(floatArrayOf(45f + (i % 3) * 8f, 25f, 18f, 8f))
            }
        }

        var maxSum = 60f
        for (r in rows) maxSum = max(maxSum, r.sum())

        val padL = 14f
        val padR = 14f
        val padT = 12f
        val padB = 14f
        val w = BITMAP_W - padL - padR
        val h = BITMAP_H - padT - padB
        val step = w / rows.size
        val barW = max(14f, step - 8f)
        val palette = intArrayOf(C_AMBER, C_CYAN, C_INDIGO, C_VIOLET)

        rows.forEachIndexed { idx, r ->
            val x = padL + idx * step + (step - barW) / 2f
            var curY = padT + h
            for (seg in 0..3) {
                val segH = (r[seg] / maxSum) * h
                if (segH <= 0.5f) continue
                val top = curY - segH
                canvas.drawRoundRect(
                    RectF(x, top, x + barW, curY - 1.5f),
                    3f, 3f,
                    Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette[seg] }
                )
                curY = top
            }
        }
    }

    private fun drawOrbitRings(canvas: Canvas, json: JSONObject) {
        val focus = json.optDouble("focus", 0.0).toFloat()
        val fQuota = max(15f, json.optDouble("focusQuota", 60.0).toFloat())
        val habits = json.optDouble("habits", 0.0).toFloat()
        val hTotal = max(1f, json.optDouble("habitsTotal", 1.0).toFloat())
        val tasks = json.optDouble("tasks", 0.0).toFloat()
        val tTarget = max(1f, json.optDouble("tasksTarget", 3.0).toFloat())

        drawRingsGroup(
            canvas,
            cx = 92f,
            cy = BITMAP_H / 2f,
            maxR = 68f,
            strokeW = 14f,
            outerP = (focus / fQuota).coerceIn(0f, 1f),
            midP = (habits / hTotal).coerceIn(0f, 1f),
            innerP = (tasks / tTarget).coerceIn(0f, 1f)
        )

        val week = json.optJSONArray("week")
        val dayLblPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = C_MUTED
            textSize = 18f
            textAlign = Paint.Align.CENTER
        }
        val startX = 205f
        val stepX = 39f
        for (i in 0..6) {
            val o = week?.optJSONObject(i)
            val dLbl = o?.optString("d", "MTWTFSS"[i].toString()) ?: "MTWTFSS"[i].toString()
            val f = (o?.optDouble("f", 0.0)?.toFloat() ?: 0f) / 100f
            val h = (o?.optDouble("h", 0.0)?.toFloat() ?: 0f) / 100f
            val t = (o?.optDouble("t", 0.0)?.toFloat() ?: 0f) / 100f
            val x = startX + i * stepX
            drawRingsGroup(
                canvas,
                cx = x,
                cy = 82f,
                maxR = 14f,
                strokeW = 3.2f,
                outerP = f,
                midP = h,
                innerP = t
            )
            canvas.drawText(dLbl, x, 134f, dayLblPaint)
        }
    }

    private fun drawHubCombo(canvas: Canvas, json: JSONObject) {
        val focus = json.optDouble("focus", 0.0).toFloat()
        val fQuota = max(15f, json.optDouble("focusQuota", 60.0).toFloat())
        val habits = json.optDouble("habits", 0.0).toFloat()
        val hTotal = max(1f, json.optDouble("habitsTotal", 1.0).toFloat())
        val tasks = json.optDouble("tasks", 0.0).toFloat()
        val tTarget = max(1f, json.optDouble("tasksTarget", 3.0).toFloat())

        drawRingsGroup(
            canvas,
            cx = 86f,
            cy = BITMAP_H / 2f,
            maxR = 64f,
            strokeW = 13f,
            outerP = (focus / fQuota).coerceIn(0f, 1f),
            midP = (habits / hTotal).coerceIn(0f, 1f),
            innerP = (tasks / tTarget).coerceIn(0f, 1f)
        )

        // Right side mini momentum spline
        val arr = json.optJSONArray("curve")
        val pts = mutableListOf<Float>()
        if (arr != null && arr.length() >= 2) {
            for (i in 0 until arr.length()) {
                pts.add(arr.optDouble(i, 50.0).toFloat().coerceIn(0f, 100f))
            }
        } else {
            pts.addAll(listOf(45f, 55f, 50f, 64f, 70f, 68f, 78f, 84f))
        }

        val left = 185f
        val right = 464f
        val top = 26f
        val bottom = 158f
        val w = right - left
        val h = bottom - top

        val line = Path()
        val area = Path()
        var lx = left
        var ly = bottom
        for (i in pts.indices) {
            val x = left + (i.toFloat() / max(1, pts.size - 1)) * w
            val y = bottom - (pts[i] / 100f) * h
            if (i == 0) {
                line.moveTo(x, y)
                area.moveTo(x, bottom)
                area.lineTo(x, y)
            } else {
                val cx = (lx + x) / 2f
                line.quadTo(cx, ly, x, y)
                area.quadTo(cx, ly, x, y)
            }
            lx = x
            ly = y
        }
        area.lineTo(lx, bottom)
        area.close()

        canvas.drawPath(area, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, top, 0f, bottom,
                Color.argb(85, 56, 189, 248),
                Color.argb(5, 56, 189, 248),
                Shader.TileMode.CLAMP
            )
        })
        canvas.drawPath(line, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = C_CYAN
            style = Paint.Style.STROKE
            strokeWidth = 3.6f
            strokeCap = Paint.Cap.ROUND
        })
        canvas.drawCircle(lx, ly, 5.5f, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = C_EMERALD })
    }

    private fun drawRingsGroup(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        maxR: Float,
        strokeW: Float,
        outerP: Float,
        midP: Float,
        innerP: Float
    ) {
        val gap = strokeW * 1.25f
        val rings = listOf(
            Triple(maxR, outerP.coerceIn(0f, 1f), C_CYAN),
            Triple(maxR - gap, midP.coerceIn(0f, 1f), C_EMERALD),
            Triple(maxR - gap * 2f, innerP.coerceIn(0f, 1f), C_INDIGO)
        )
        for ((r, p, col) in rings) {
            if (r <= 2f) continue
            val track = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(40, Color.red(col), Color.green(col), Color.blue(col))
                style = Paint.Style.STROKE
                strokeWidth = strokeW
            }
            canvas.drawCircle(cx, cy, r, track)
            if (p > 0f) {
                val arc = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = col
                    style = Paint.Style.STROKE
                    strokeWidth = strokeW
                    strokeCap = Paint.Cap.ROUND
                }
                canvas.drawArc(
                    RectF(cx - r, cy - r, cx + r, cy + r),
                    -90f,
                    360f * p,
                    false,
                    arc
                )
            }
        }
    }
}
