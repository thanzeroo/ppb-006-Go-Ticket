package com.goticket.user

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.goticket.user/device"
        private const val REQ_LOCATION = 4012
    }

    private var pendingLocationResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "openMaps" -> {
                    val query = call.argument<String>("query") ?: ""
                    val lat = call.argument<Double>("lat")
                    val lng = call.argument<Double>("lng")
                    openGoogleMaps(query, lat, lng, result)
                }
                "getCurrentLocation" -> {
                    requestAndFetchLocation(result)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun openGoogleMaps(query: String, lat: Double?, lng: Double?, result: MethodChannel.Result) {
        try {
            val encodedQuery = Uri.encode(query)
            val geoUri = if (lat != null && lng != null && (lat != 0.0 || lng != 0.0)) {
                Uri.parse("geo:$lat,$lng?q=$lat,$lng($encodedQuery)")
            } else {
                Uri.parse("geo:0,0?q=$encodedQuery")
            }

            val mapsIntent = Intent(Intent.ACTION_VIEW, geoUri).apply {
                setPackage("com.google.android.apps.maps")
            }
            if (mapsIntent.resolveActivity(packageManager) != null) {
                startActivity(mapsIntent)
                result.success(true)
                return
            }

            val webQuery = if (lat != null && lng != null && (lat != 0.0 || lng != 0.0)) {
                "$lat,$lng"
            } else {
                query
            }
            val webIntent = Intent(
                Intent.ACTION_VIEW,
                Uri.parse("https://www.google.com/maps/search/?api=1&query=${Uri.encode(webQuery)}")
            )
            startActivity(webIntent)
            result.success(true)
        } catch (e: Exception) {
            result.error("MAPS_ERROR", e.localizedMessage ?: "Gagal membuka Google Maps", null)
        }
    }

    private fun hasLocationPermission(): Boolean {
        val fine = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        val coarse = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
        return fine || coarse
    }

    private fun requestAndFetchLocation(result: MethodChannel.Result) {
        if (!hasLocationPermission()) {
            pendingLocationResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION),
                REQ_LOCATION
            )
            return
        }
        fetchCurrentLocation(result)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_LOCATION) {
            val pending = pendingLocationResult
            pendingLocationResult = null
            if (pending != null) {
                if (hasLocationPermission()) {
                    fetchCurrentLocation(pending)
                } else {
                    pending.error("PERMISSION_DENIED", "Izin lokasi ditolak", null)
                }
            }
        }
    }

    private fun fetchCurrentLocation(result: MethodChannel.Result) {
        try {
            val lm = getSystemService(LOCATION_SERVICE) as LocationManager
            val providers = listOf(
                LocationManager.GPS_PROVIDER,
                LocationManager.NETWORK_PROVIDER,
                LocationManager.PASSIVE_PROVIDER
            )

            var best: Location? = null
            for (provider in providers) {
                try {
                    val loc = lm.getLastKnownLocation(provider)
                    if (loc != null && (best == null || loc.time > best.time)) {
                        best = loc
                    }
                } catch (_: SecurityException) {}
            }

            if (best != null && (System.currentTimeMillis() - best.time) < 120_000) {
                resolveAndReply(best, result)
                return
            }

            val activeProvider = providers.firstOrNull { p ->
                try { lm.isProviderEnabled(p) } catch (_: Exception) { false }
            }

            if (activeProvider == null) {
                if (best != null) {
                    resolveAndReply(best, result)
                } else {
                    result.error("GPS_OFF", "Aktifkan GPS / Lokasi di HP Anda", null)
                }
                return
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                lm.getCurrentLocation(activeProvider, null, mainExecutor) { loc ->
                    if (loc != null) {
                        resolveAndReply(loc, result)
                    } else if (best != null) {
                        resolveAndReply(best, result)
                    } else {
                        result.error("NO_LOCATION", "Lokasi tidak ditemukan, coba lagi", null)
                    }
                }
            } else {
                var replied = false
                val listener = object : LocationListener {
                    override fun onLocationChanged(location: Location) {
                        if (!replied) {
                            replied = true
                            lm.removeUpdates(this)
                            resolveAndReply(location, result)
                        }
                    }
                    @Deprecated("Deprecated")
                    override fun onStatusChanged(p: String?, s: Int, b: Bundle?) {}
                }
                @Suppress("DEPRECATION")
                lm.requestSingleUpdate(activeProvider, listener, Looper.getMainLooper())
            }
        } catch (e: SecurityException) {
            result.error("PERMISSION_DENIED", "Izin lokasi diperlukan", null)
        } catch (e: Exception) {
            result.error("LOCATION_ERROR", e.localizedMessage ?: "Gagal mengambil lokasi", null)
        }
    }

    private fun resolveAndReply(loc: Location, result: MethodChannel.Result) {
        Thread {
            var addressText = "${String.format(Locale.US, "%.5f", loc.latitude)}, ${String.format(Locale.US, "%.5f", loc.longitude)}"
            try {
                val geocoder = Geocoder(this, Locale("id", "ID"))
                @Suppress("DEPRECATION")
                val list = geocoder.getFromLocation(loc.latitude, loc.longitude, 1)
                if (!list.isNullOrEmpty()) {
                    val a = list[0]
                    val line = a.getAddressLine(0)
                    if (!line.isNullOrBlank()) {
                        addressText = line
                    } else {
                        val parts = listOfNotNull(
                            a.subLocality,
                            a.locality,
                            a.subAdminArea,
                            a.adminArea
                        ).filter { it.isNotBlank() }
                        if (parts.isNotEmpty()) {
                            addressText = parts.joinToString(", ")
                        }
                    }
                }
            } catch (_: Exception) {}

            runOnUiThread {
                result.success(
                    mapOf(
                        "latitude" to loc.latitude,
                        "longitude" to loc.longitude,
                        "address" to addressText
                    )
                )
            }
        }.start()
    }
}
