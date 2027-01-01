package io.github.aman0007.wheezel

import android.Manifest.permission.ACCESS_COARSE_LOCATION
import android.annotation.SuppressLint
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager.PERMISSION_GRANTED
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Does the few things that only Android can do: the widget and the phone's location. */
class MainActivity : FlutterActivity() {
    private lateinit var channel: MethodChannel
    private var opened: Map<String, String>? = null // the city of a tapped widget
    private var locationAnswer: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        opened = cityOf(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "wheezel/phone")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "savedCity" -> result.success(WidgetCity.load(this)?.toMap())
                "saveCity" -> {
                    WidgetCity.save(this, call.arguments<Map<String, Any>>()!!)
                    AqiWidget.refresh(this)
                    result.success(null)
                }
                "widgetStyle" -> result.success(WidgetStyle.load(this).name)
                "setWidgetStyle" -> {
                    WidgetStyle.save(this, call.arguments<String>()!!)
                    AqiWidget.refresh(this)
                    result.success(null)
                }
                "refreshWidget" -> { AqiWidget.refresh(this); result.success(null) }
                "addWidget" -> result.success(addWidget())
                "openedCity" -> { result.success(opened); opened = null }
                "location" -> findLocation(call.argument<Boolean>("ask") == true, result)
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        cityOf(intent)?.let { channel.invokeMethod("openCity", it) }
    }

    private fun cityOf(intent: Intent?): Map<String, String>? {
        val slug = intent?.getStringExtra("slug") ?: return null
        return mapOf("slug" to slug, "name" to intent.getStringExtra("name")!!, "state" to intent.getStringExtra("state")!!)
    }

    /** "there" when a widget is already on the home screen, "asked" when Android now offers to add one. */
    private fun addWidget(): String {
        val manager = AppWidgetManager.getInstance(this)
        val widget = ComponentName(this, AqiWidget::class.java)
        if (manager.getAppWidgetIds(widget).isNotEmpty()) return "there"
        if (Build.VERSION.SDK_INT >= 26 && manager.isRequestPinAppWidgetSupported &&
            manager.requestPinAppWidget(widget, null, null as PendingIntent?)
        ) return "asked"
        return "by hand"
    }

    private fun findLocation(ask: Boolean, result: MethodChannel.Result) {
        if (checkSelfPermission(ACCESS_COARSE_LOCATION) == PERMISSION_GRANTED) return readLocation(result)
        if (!ask) return result.success(null)
        locationAnswer?.success(null)
        locationAnswer = result
        requestPermissions(arrayOf(ACCESS_COARSE_LOCATION), 1)
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<String>, granted: IntArray) {
        super.onRequestPermissionsResult(code, permissions, granted)
        val result = locationAnswer ?: return
        locationAnswer = null
        if (granted.firstOrNull() == PERMISSION_GRANTED) readLocation(result) else result.error("denied", null, null)
    }

    /** A rough place is enough to find the city. The newest known one is used before asking for a new one. */
    @SuppressLint("MissingPermission") // checked by both callers
    private fun readLocation(result: MethodChannel.Result) {
        val manager = getSystemService(LOCATION_SERVICE) as LocationManager
        // Before Android 12, the GPS may not be read with permission for a rough place only.
        val providers = manager.getProviders(true).filter { it != LocationManager.GPS_PROVIDER || Build.VERSION.SDK_INT >= 31 }
        val recent = providers.mapNotNull { manager.getLastKnownLocation(it) }.maxByOrNull { it.time }
        if (recent != null && System.currentTimeMillis() - recent.time < 60 * 60 * 1000) return result.success(pair(recent))
        // Ask every source at once and take the first answer.
        val sources = providers - LocationManager.PASSIVE_PROVIDER
        if (sources.isEmpty()) return result.success(recent?.let(::pair))

        val handler = Handler(Looper.getMainLooper())
        var answered = false
        lateinit var listener: LocationListener
        fun answer(place: Location?) {
            if (answered) return
            answered = true
            manager.removeUpdates(listener)
            result.success(place?.let(::pair))
        }
        listener = object : LocationListener {
            override fun onLocationChanged(place: Location) = answer(place)
            // Android 10 and older call these three.
            @Deprecated("Deprecated in Java") override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
        }
        for (source in sources) manager.requestLocationUpdates(source, 0L, 0f, listener, Looper.getMainLooper())
        handler.postDelayed({ answer(recent) }, 12_000)
    }

    private fun pair(place: Location) = listOf(place.latitude, place.longitude)
}
