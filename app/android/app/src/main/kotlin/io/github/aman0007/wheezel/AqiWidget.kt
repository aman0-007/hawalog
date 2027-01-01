package io.github.aman0007.wheezel

import android.app.PendingIntent
import android.app.WallpaperColors
import android.app.WallpaperManager
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import android.widget.RemoteViews
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import kotlin.concurrent.thread

/** The city that the person chose in the app, kept where the widget can read it. */
data class WidgetCity(val slug: String, val name: String, val state: String, val follow: Boolean, val address: String) {
    fun toMap() = mapOf("slug" to slug, "name" to name, "state" to state, "follow" to follow)

    companion object {
        fun store(context: Context) = context.getSharedPreferences("widget", Context.MODE_PRIVATE)

        fun load(context: Context): WidgetCity? = store(context).run {
            val slug = getString("slug", null) ?: return null
            WidgetCity(slug, getString("name", "")!!, getString("state", "")!!, getBoolean("follow", false), getString("address", "")!!)
        }

        fun save(context: Context, city: Map<String, Any>) {
            val changed = load(context)?.slug != city["slug"]
            store(context).edit().apply {
                for (key in listOf("slug", "name", "state", "address")) putString(key, city[key] as String)
                putBoolean("follow", city["follow"] as Boolean)
                if (changed) remove("reading") // never show one city's number under another's name
            }.commit()
        }
    }
}

/** What is behind the widget: only the wallpaper, a see-through tint of it, or a plain colour. */
enum class WidgetStyle {
    CLEAR, TINTED, SOLID;

    companion object {
        fun load(context: Context) =
            entries.firstOrNull { it.name == WidgetCity.store(context).getString("style", null) } ?: CLEAR

        fun save(context: Context, name: String) = WidgetCity.store(context).edit().putString("style", name).commit()
    }
}

/** The home-screen widget. Android wakes it once an hour, and the app wakes it when something changes. */
class AqiWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { show(context, manager, it) }
        val wait = goAsync() // the download must not block the phone
        thread {
            try {
                if (download(context)) ids.forEach { show(context, manager, it) }
            } finally {
                wait.finish()
            }
        }
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) =
        show(context, manager, id)

    /** Saves the newest reading. Without a connection the last one stays, with its time. */
    private fun download(context: Context): Boolean {
        val city = WidgetCity.load(context) ?: return false
        return try {
            val link = URL("${city.address}/city/${city.slug}.json").openConnection() as HttpURLConnection
            link.connectTimeout = 4000
            link.readTimeout = 4000
            val file = JSONObject(link.inputStream.use { it.reader().readText() })
            val reading = JSONObject().put("aqi", file.opt("aqi")).put("latest", file.getString("latest"))
            if (WidgetCity.load(context)?.slug != city.slug) return false // another city was chosen meanwhile
            WidgetCity.store(context).edit().putString("reading", reading.toString()).commit()
        } catch (_: Exception) {
            false
        }
    }

    private fun show(context: Context, manager: AppWidgetManager, id: Int) {
        val city = WidgetCity.load(context)
        val reading = WidgetCity.store(context).getString("reading", null)?.let { Reading.from(JSONObject(it)) }
        val options = manager.getAppWidgetOptions(id)
        val portrait = context.resources.configuration.orientation == Configuration.ORIENTATION_PORTRAIT
        fun side(upright: String, sideways: String, usual: Int) =
            options.getInt(if (portrait) upright else sideways).takeIf { it > 0 } ?: usual
        val width = side(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 160)
        val height = side(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 160)
        val style = WidgetStyle.load(context)
        fun picture(dark: Boolean) = WidgetPicture(context, dark, style).draw(width, height, city?.name, reading)

        val views = RemoteViews(context.packageName, R.layout.aqi_widget)
        // A solid widget is light or dark like the app, or like the phone when nothing is chosen there.
        val saved = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val chosen = if (saved.contains("flutter.dark")) saved.getBoolean("flutter.dark", false) else null
        val phoneDark = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES
        if (style != WidgetStyle.SOLID) {
            // With the wallpaper showing through, the wallpaper decides.
            val dark = darkWallpaper(context) ?: phoneDark
            views.setImageViewBitmap(R.id.picture, picture(dark))
            val back = when {
                style == WidgetStyle.CLEAR -> android.R.color.transparent
                dark -> R.drawable.widget_tint_dark
                else -> R.drawable.widget_tint_light
            }
            views.setInt(R.id.widget, "setBackgroundResource", back)
        } else if (chosen == null && Build.VERSION.SDK_INT >= 31) {
            views.setIcon(R.id.picture, "setImageIcon", Icon.createWithBitmap(picture(false)), Icon.createWithBitmap(picture(true)))
            views.setInt(R.id.widget, "setBackgroundResource", R.drawable.widget_auto)
        } else {
            val dark = chosen ?: phoneDark
            views.setImageViewBitmap(R.id.picture, picture(dark))
            views.setInt(R.id.widget, "setBackgroundResource", if (dark) R.drawable.widget_dark else R.drawable.widget_light)
        }
        views.setContentDescription(R.id.picture, WidgetPicture.words(city?.name, reading))

        val open = Intent(context, MainActivity::class.java)
        if (city != null) open.putExtra("slug", city.slug).putExtra("name", city.name).putExtra("state", city.state)
        views.setOnClickPendingIntent(
            R.id.widget,
            PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE),
        )
        manager.updateAppWidget(id, views)
    }

    /** Null when Android does not say. */
    private fun darkWallpaper(context: Context): Boolean? {
        if (Build.VERSION.SDK_INT < 27) return null
        val colors = runCatching {
            WallpaperManager.getInstance(context).getWallpaperColors(WallpaperManager.FLAG_SYSTEM)
        }.getOrNull() ?: return null
        if (Build.VERSION.SDK_INT >= 31) return colors.colorHints and WallpaperColors.HINT_SUPPORTS_DARK_TEXT == 0
        return Color.luminance(colors.primaryColor.toArgb()) < .4f
    }

    companion object {
        fun refresh(context: Context) {
            val ids = AppWidgetManager.getInstance(context).getAppWidgetIds(ComponentName(context, AqiWidget::class.java))
            if (ids.isEmpty()) return
            context.sendBroadcast(
                Intent(context, AqiWidget::class.java)
                    .setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                    .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids),
            )
        }
    }
}
