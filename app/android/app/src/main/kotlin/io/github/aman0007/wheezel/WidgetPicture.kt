package io.github.aman0007.wheezel

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Typeface
import android.text.TextPaint
import android.text.TextUtils
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import kotlin.math.max
import kotlin.math.min

/** One city reading. aqi is null when CPCB's rules give no AQI. */
class Reading(val aqi: Int?, private val time: Date) {
    /** Short enough for a small widget: the hour if it is from today, else the day. Old readings say so. */
    fun age(now: Date = Date()): String {
        val today = text("d MMM yyyy", now) == text("d MMM yyyy", time)
        val shown = if (today) text("h a", time).lowercase(Locale.ENGLISH) else text("d MMM", time)
        return if (now.time - time.time >= 9 * 60 * 60 * 1000) "$shown, old" else shown
    }

    companion object {
        private fun format(pattern: String, zone: String) =
            SimpleDateFormat(pattern, Locale.ENGLISH).apply { timeZone = TimeZone.getTimeZone(zone) }
        private fun text(pattern: String, time: Date) = format(pattern, "Asia/Kolkata").format(time)

        fun from(json: JSONObject) = Reading(
            if (json.isNull("aqi")) null else json.getInt("aqi"),
            format("yyyy-MM-dd'T'HH:mm:ss", "UTC").parse(json.getString("latest"))!!,
        )
    }
}

/** Draws the widget as one picture, because widgets cannot use the app's own font or shapes. */
class WidgetPicture(context: Context, private val dark: Boolean) {
    private val density = context.resources.displayMetrics.density
    private val bold = Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/Fredoka-600.ttf")
    private val medium = Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/Fredoka-500.ttf")
    private val text = if (dark) 0xFFF3F1FF.toInt() else INK
    private val soft = if (dark) 0xFFBDB5EA.toInt() else 0xFF4A4180.toInt()

    private fun ink(size: Float, face: Typeface, color: Int) =
        TextPaint(Paint.ANTI_ALIAS_FLAG).apply { textSize = size; typeface = face; this.color = color }

    fun draw(widthDp: Int, heightDp: Int, city: String?, reading: Reading?): Bitmap {
        val w = widthDp.coerceIn(90, 500).toFloat()
        val h = heightDp.coerceIn(80, 400).toFloat()
        val sharp = min(density, 3f)
        val bitmap = Bitmap.createBitmap((w * sharp).toInt(), (h * sharp).toInt(), Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.scale(sharp, sharp) // from here on, 1 is 1 dp
        val pad = 14f
        val room = w - 2 * pad

        // City and time
        val small = ink(12f, medium, soft)
        val age = reading?.age().orEmpty()
        val name = ink(16f, bold, text)
        val nameRoom = room - if (age.isEmpty()) 0f else small.measureText(age) + 8
        val shownName = TextUtils.ellipsize(city ?: "Wheezel", name, nameRoom, TextUtils.TruncateAt.END).toString()
        canvas.drawText(shownName, pad, pad + 13, name)
        canvas.drawText(age, w - pad - small.measureText(age), pad + 13, small)

        // The weasel stands at the bottom
        val tall = minOf(h * .24f, room * .24f, 44f) // small enough for its length to show the AQI
        canvas.save()
        canvas.translate(pad, h - pad - tall + 2)
        weasel(canvas, room, tall, reading?.aqi)
        canvas.restore()

        // The number, with the level's dot and name
        val top = pad + 20
        val space = h - pad - tall - top
        val level = reading?.let { levelOf(it.aqi) }
        if (city == null || reading == null) {
            val line = ink(14f, medium, text)
            val message = if (city == null) listOf("Tap to choose", "your city") else listOf("Waiting for", "a reading")
            message.forEachIndexed { i, part -> canvas.drawText(part, pad, top + 18 + i * 18, line) }
            return bitmap
        }
        val levelText = ink(15f, medium, text)
        val levelName = level?.let { NAMES[it] } ?: "No data"
        val levelWidth = 17 + levelText.measureText(levelName)
        val number = ink(1f, bold, text)
        val value = reading.aqi?.toString() ?: "–"
        number.textSize = min(space * 1.1f, 84f)
        val beside = number.measureText(value) + 14 + levelWidth <= room
        if (!beside) number.textSize = minOf((space - 28) * 1.25f, room * .5f, 84f)
        val base = if (beside) top + (space + number.textSize * .7f) / 2 - 1 else top + (space - 21 + number.textSize * .7f) / 2
        canvas.drawText(value, pad - 1, base, number)
        val x = if (beside) pad + number.measureText(value) + 14 else pad
        val y = if (beside) base else base + 19
        val color = level?.let { (if (dark) DARK_LEVELS else LEVELS)[it] } ?: 0xFF8A86A8.toInt()
        canvas.drawCircle(x + 6, y - 5, 6.5f, fill(text))
        canvas.drawCircle(x + 6, y - 5, 5f, fill(color))
        canvas.drawText(levelName, x + 17, y, levelText)
        return bitmap
    }

    private fun fill(color: Int) = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }
    private fun line(color: Int, width: Float) = fill(color).apply {
        style = Paint.Style.STROKE
        strokeWidth = width
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
    }

    /** The same bar weasel as in the app: 60 units tall, and its nose marks the AQI. */
    private fun weasel(canvas: Canvas, width: Float, tall: Float, aqi: Int?) {
        val scale = tall / 60
        canvas.scale(scale, scale)
        canvas.translate(41f, 0f)
        val end = when { (aqi ?: 0) <= 300 -> 300; aqi!! <= 400 -> 400; else -> 500 }
        val nose = max((width / scale - 62) * (aqi ?: 0) / end, 69f)
        val level = levelOf(aqi) ?: 0
        val tail = Path().apply { moveTo(8f, 34f); cubicTo(-12f, 36f, -18f, 22f, -34f, 22f) }
        canvas.drawPath(tail, line(FUR, 13f))
        canvas.drawLine(-28f, 22.2f, -34f, 22f, line(if (dark) PINK else INK, 13f))
        for (x in listOf(7.8f, 24f, nose - 61.2f, nose - 45)) canvas.drawRoundRect(x, 40f, x + 10, 57f, 5f, 5f, fill(FUR))
        canvas.drawRoundRect(0f, 16f, nose - 21.6f, 47f, 15.5f, 15.5f, fill(FUR))
        canvas.translate(nose, 26f)
        face(canvas, level)
        if (level >= 3) {
            val wheeze = line(text, 3f)
            canvas.drawLine(8f, -6f, 17f, -11f, wheeze)
            canvas.drawLine(10f, 2f, 17f, 2f, wheeze)
            canvas.drawLine(8f, 10f, 17f, 15f, wheeze)
        }
    }

    private fun face(canvas: Canvas, level: Int) {
        for (x in listOf(-39f, -24f)) {
            canvas.drawCircle(x, -20f, 7.5f, fill(FUR))
            canvas.drawCircle(x, -23f, 3.2f, fill(PINK))
        }
        canvas.drawPath(Path().apply {
            moveTo(-30f, -20f)
            cubicTo(-14f, -20f, 0f, -8f, 0f, 2f)
            cubicTo(0f, 12f, -12f, 17f, -30f, 17f)
            cubicTo(-44f, 17f, -50f, 8f, -50f, -2f)
            cubicTo(-50f, -13f, -42f, -20f, -30f, -20f)
            close()
        }, fill(FUR))
        val eye = line(INK, 3.4f)
        when (level) {
            0, 1 -> canvas.drawCircle(-17f, -4f, 3.4f, fill(INK))
            2 -> canvas.drawLine(-22f, -4f, -13f, -4f, eye)
            3 -> {
                canvas.drawLine(-23f, -5f, -14f, -8.5f, eye)
                canvas.drawCircle(-17f, 0f, 2.6f, fill(INK))
            }
            else -> canvas.drawPath(Path().apply { moveTo(-22f, -8f); lineTo(-14f, -4f); lineTo(-22f, 0f) }, eye)
        }
        canvas.drawCircle(-2f, 1f, 4.4f, fill(PINK))
    }

    companion object {
        private const val INK = 0xFF20174F.toInt()
        private const val FUR = 0xFFFFFFFF.toInt()
        private const val PINK = 0xFFFF86B8.toInt()
        private val NAMES = listOf("Good", "Satisfactory", "Moderate", "Poor", "Very poor", "Severe")
        private val LIMITS = listOf(50, 100, 200, 300, 400)
        private val LEVELS = listOf(0xFF1E9E5A, 0xFF8DBF3F, 0xFFF0C419, 0xFFF08A24, 0xFFD93A2B, 0xFF7E1F2F).map { it.toInt() }
        private val DARK_LEVELS = listOf(0xFF3CC47C, 0xFFA9D65C, 0xFFF5D04A, 0xFFF79D45, 0xFFF0604F, 0xFFB8475A).map { it.toInt() }

        fun levelOf(aqi: Int?) = aqi?.let { value -> LIMITS.count { value > it } }

        /** What a screen reader says. */
        fun words(city: String?, reading: Reading?) = when {
            city == null -> "Wheezel. Tap to choose your city"
            reading == null -> "$city. Waiting for a reading"
            else -> "$city. AQI ${reading.aqi ?: "not known"}, ${levelOf(reading.aqi)?.let { NAMES[it] } ?: "no data"}, ${reading.age()}"
        }
    }
}
