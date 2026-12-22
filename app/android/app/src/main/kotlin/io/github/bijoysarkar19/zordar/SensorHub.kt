package io.github.bijoysarkar19.zordar

import android.annotation.SuppressLint
import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import kotlin.math.asin
import kotlin.math.atan2

/** Which way the back camera points, how the phone moves, and GPS outdoors. */
class SensorHub(context: Context, private val emit: (Map<String, Any?>) -> Unit) :
    SensorEventListener, LocationListener {
    private val manager = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val locations = context.getSystemService(Context.LOCATION_SERVICE) as LocationManager
    private val matrix = FloatArray(9)

    /** The last second of directions, to know where the phone pointed when a picture was taken. */
    private class Pose(val time: Long, val yaw: Double, val pitch: Double)

    private val history = ArrayDeque<Pose>()
    private var heading = 0.0
    private var running = false
    private var lastSent = 0L

    fun start(gps: Boolean) {
        stop()
        running = true
        // Smooth and quick, for aiming. It does not know where north is.
        listen(Sensor.TYPE_GAME_ROTATION_VECTOR)
        listen(Sensor.TYPE_ROTATION_VECTOR)
        listen(Sensor.TYPE_LINEAR_ACCELERATION)
        if (gps) startGps()
    }

    private fun listen(type: Int) {
        manager.getDefaultSensor(type)?.let { manager.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME) }
    }

    /** Only the satellite receiver. Android's network location would use the internet. */
    @SuppressLint("MissingPermission")
    private fun startGps() {
        try {
            if (locations.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                locations.requestLocationUpdates(LocationManager.GPS_PROVIDER, 500, 0f, this)
            }
        } catch (_: SecurityException) {
            // No permission: the map works without it, less accurately.
        }
    }

    fun stop() {
        if (!running) return
        running = false
        manager.unregisterListener(this)
        locations.removeUpdates(this)
        synchronized(history) { history.clear() }
    }

    override fun onSensorChanged(e: SensorEvent) {
        when (e.sensor.type) {
            Sensor.TYPE_LINEAR_ACCELERATION -> {
                val (x, y, z) = e.values
                emit(mapOf("t" to "move", "ms" to e.timestamp / 1_000_000, "a" to Math.sqrt((x * x + y * y + z * z).toDouble())))
            }
            Sensor.TYPE_ROTATION_VECTOR -> heading = direction(e.values).first
            Sensor.TYPE_GAME_ROTATION_VECTOR -> {
                val (yaw, pitch) = direction(e.values)
                synchronized(history) {
                    history.addLast(Pose(e.timestamp, yaw, pitch))
                    while (history.size > 100) history.removeFirst()
                }
                if (e.timestamp - lastSent > 15_000_000) {
                    lastSent = e.timestamp
                    emit(mapOf("t" to "aim", "yaw" to yaw, "pitch" to pitch, "heading" to heading))
                }
            }
        }
    }

    /** Direction and height of the back camera, in degrees. Screen rotation does not matter. */
    private fun direction(values: FloatArray): Pair<Double, Double> {
        SensorManager.getRotationMatrixFromVector(matrix, values)
        val east = -matrix[2].toDouble()
        val north = -matrix[5].toDouble()
        val up = -matrix[8].toDouble().coerceIn(-1.0, 1.0)
        val yaw = (Math.toDegrees(atan2(east, north)) + 360) % 360
        return yaw to Math.toDegrees(asin(up.coerceIn(-1.0, 1.0)))
    }

    /** Where the phone pointed at [nanos], on the clock since the phone started. */
    fun at(nanos: Long): Pair<Double, Double>? = synchronized(history) {
        history.minByOrNull { Math.abs(it.time - nanos) }?.let { it.yaw to it.pitch }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    override fun onLocationChanged(l: Location) = emit(
        mapOf(
            "t" to "gps",
            "lat" to l.latitude,
            "lon" to l.longitude,
            "acc" to (if (l.hasAccuracy()) l.accuracy.toDouble() else 50.0),
        ),
    )

    override fun onProviderDisabled(provider: String) = Unit
    override fun onProviderEnabled(provider: String) = Unit

    @Deprecated("Needed on Android 9 and earlier")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) = Unit
}
