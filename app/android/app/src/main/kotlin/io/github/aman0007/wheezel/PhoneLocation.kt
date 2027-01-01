package io.github.aman0007.wheezel

import android.Manifest.permission.ACCESS_BACKGROUND_LOCATION
import android.Manifest.permission.ACCESS_COARSE_LOCATION
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager.PERMISSION_GRANTED
import android.location.Location
import android.location.LocationManager
import android.os.Build
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

fun readPage(address: String): String {
    val link = URL(address).openConnection() as HttpURLConnection
    link.connectTimeout = 4000
    link.readTimeout = 4000
    return link.inputStream.use { it.reader().readText() }
}

/** The phone's rough location. It never leaves the phone: it is only compared with the list of cities. */
object PhoneLocation {
    fun allowed(context: Context) = context.checkSelfPermission(ACCESS_COARSE_LOCATION) == PERMISSION_GRANTED

    /** Whether the widget may look while the app is closed. Before Android 10 there was only one permission. */
    fun allowedAlways(context: Context) = allowed(context) &&
        (Build.VERSION.SDK_INT < 29 || context.checkSelfPermission(ACCESS_BACKGROUND_LOCATION) == PERMISSION_GRANTED)

    fun manager(context: Context) = context.getSystemService(Context.LOCATION_SERVICE) as LocationManager

    /** Before Android 12, the GPS may not be read with permission for a rough place only. */
    fun sources(context: Context) =
        manager(context).getProviders(true).filter { it != LocationManager.GPS_PROVIDER || Build.VERSION.SDK_INT >= 31 }

    @SuppressLint("MissingPermission") // callers check first
    fun lastKnown(context: Context): Location? =
        sources(context).mapNotNull { manager(context).getLastKnownLocation(it) }.maxByOrNull { it.time }

    fun isRecent(place: Location) = System.currentTimeMillis() - place.time < 60 * 60 * 1000

    /** Waits up to 3 seconds for a new place when the last one is old. Never call it on the main thread. */
    @SuppressLint("MissingPermission")
    private fun now(context: Context): Location? {
        val last = lastKnown(context)
        if (last != null && isRecent(last) || Build.VERSION.SDK_INT < 30) return last
        var found: Location? = null
        val done = CountDownLatch(1)
        for (source in sources(context) - LocationManager.PASSIVE_PROVIDER) {
            manager(context).getCurrentLocation(source, null, Runnable::run) { if (it != null) { found = it; done.countDown() } }
        }
        done.await(3, TimeUnit.SECONDS)
        return found ?: last
    }

    /** Gives the widget the nearest city after the phone has moved more than 3 km, if the person allowed that. */
    fun followCity(context: Context) {
        val city = WidgetCity.load(context) ?: return
        if (!city.follow || !allowedAlways(context)) return
        val store = WidgetCity.store(context)
        try {
            val place = now(context) ?: return
            if (store.contains("lat") && away(place, store.getFloat("lat", 0f).toDouble(), store.getFloat("lon", 0f).toDouble()) < 3) return
            val cities = JSONObject(readPage("${city.address}/home.json")).getJSONArray("cities")
            val near = (0 until cities.length()).map(cities::getJSONObject)
                .filterNot { it.isNull("aqi") || it.isNull("lat") || it.isNull("lon") }
                .map { it to away(place, it.getDouble("lat"), it.getDouble("lon")) }
                .filter { it.second < 100 }.minByOrNull { it.second }?.first ?: return
            if (WidgetCity.load(context)?.follow != true) return // a fixed city was chosen meanwhile
            WidgetCity.save(context, mapOf(
                "slug" to near.getString("slug"), "name" to near.getString("city"), "state" to near.optString("state"),
                "address" to city.address, "follow" to true,
            ))
            store.edit().putFloat("lat", place.latitude.toFloat()).putFloat("lon", place.longitude.toFloat()).commit()
        } catch (_: Exception) {
            // No connection: keep the city, and try again at the next update.
        }
    }

    /** In kilometres. */
    private fun away(place: Location, lat: Double, lon: Double) =
        FloatArray(1).also { Location.distanceBetween(place.latitude, place.longitude, lat, lon, it) }[0] / 1000
}
