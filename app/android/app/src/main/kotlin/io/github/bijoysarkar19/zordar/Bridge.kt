package io.github.bijoysarkar19.zordar

import android.Manifest
import android.app.Activity
import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Debug
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.Settings
import android.view.WindowManager
import androidx.camera.view.PreviewView
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Everything the Dart code can ask this phone to do. Matches lib/vision/native.dart. */
class Bridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
    preview: () -> PreviewView,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val main = Handler(Looper.getMainLooper())
    private val calls = MethodChannel(messenger, "zordar/native")
    private val stream = EventChannel(messenger, "zordar/events")
    private var sink: EventChannel.EventSink? = null

    private val sensors = SensorHub(activity, ::emit)
    private val sounds = SoundBox(activity)
    private val videos = VideoStore(activity)
    private val camera = CameraEngine(activity, activity as LifecycleOwner, preview, sensors, sounds, videos, ::emit)

    private val waiting = mutableMapOf<Int, Pair<List<String>, MethodChannel.Result>>()
    private var nextRequest = 100
    private var wifiCallback: ConnectivityManager.NetworkCallback? = null
    private var wifiLock: WifiManager.WifiLock? = null

    var volumeFires = false
        private set

    init {
        calls.setMethodCallHandler(this)
        stream.setStreamHandler(this)
    }

    override fun onListen(args: Any?, events: EventChannel.EventSink?) {
        sink = events
    }

    override fun onCancel(args: Any?) {
        sink = null
    }

    private fun emit(event: Map<String, Any?>) {
        main.post { sink?.success(event) }
    }

    fun volumePressed() = emit(mapOf("t" to "volume"))

    fun paused() {
        camera.stopRecording()
        sensors.stop()
        emit(mapOf("t" to "paused"))
    }

    fun close() {
        camera.close()
        sensors.stop()
        sounds.close()
        leaveNetwork()
        calls.setMethodCallHandler(null)
        stream.setStreamHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            handle(call, result)
        } catch (e: Exception) {
            result.error("failed", e.message ?: e.javaClass.simpleName, null)
        }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "info" -> result.success(info())
            "stats" -> result.success(
                mapOf("memory" to Debug.getPss() / 1024, "free" to freeMegabytes(), "heat" to batteryHeat()),
            )
            "permission" -> askPermission(call.arguments as String, result)
            "openSettings" -> {
                activity.startActivity(
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", activity.packageName, null)),
                )
                result.success(null)
            }
            "camera" -> camera.configure(CameraPlan.from(call.arguments as Map<*, *>), result)
            "cameraStop" -> {
                camera.stop()
                result.success(null)
            }
            "zoom" -> result.success(camera.zoom((call.arguments as Double).toFloat()))
            "overlay" -> {
                camera.overlay(call.argument("rgba")!!, call.argument("width")!!, call.argument("height")!!)
                result.success(null)
            }
            "recordStart" -> camera.startRecording(call.argument<Boolean>("mic") == true, result)
            "recordStop" -> {
                camera.stopRecording()
                result.success(null)
            }
            "videos" -> result.success(videos.list())
            "openVideo" -> {
                videos.open(call.arguments as String)
                result.success(null)
            }
            "sensors" -> {
                val on = call.argument<Boolean>("on") == true
                if (on) sensors.start(call.argument<Boolean>("gps") == true) else sensors.stop()
                result.success(null)
            }
            "sound" -> {
                sounds.play(call.argument("id")!!, call.argument<Double>("volume")!!, call.argument<Double>("rate")!!)
                result.success(null)
            }
            "vibrate" -> {
                vibrate((call.arguments as Int).toLong())
                result.success(null)
            }
            "network" -> {
                if (call.arguments == true) joinNetwork(result) else {
                    leaveNetwork()
                    result.success(null)
                }
            }
            "volumeFires" -> {
                volumeFires = call.arguments == true
                result.success(null)
            }
            "awake" -> {
                val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                if (call.arguments == true) activity.window.addFlags(flag) else activity.window.clearFlags(flag)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun info(): Map<String, Any?> {
        val memory = ActivityManager.MemoryInfo()
        (activity.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager).getMemoryInfo(memory)
        val scale = Settings.Global.getFloat(activity.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f)
        return mapOf(
            "folder" to activity.filesDir.path,
            "memory" to (memory.totalMem / 1_048_576).toInt(),
            "model" to "${Build.MANUFACTURER} ${Build.MODEL}",
            "system" to "Android ${Build.VERSION.RELEASE}",
            "cores" to Runtime.getRuntime().availableProcessors(),
            "calm" to (scale == 0f),
            "recording" to true,
            "models" to listOf("lite", "full"),
        )
    }

    private fun freeMegabytes() = (StatFs(activity.filesDir.path).availableBytes / 1_048_576).toInt()

    private fun batteryHeat(): Double {
        val status = activity.registerReceiver(null, android.content.IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        return (status?.getIntExtra("temperature", 0) ?: 0) / 10.0
    }

    // Permissions

    private fun askPermission(name: String, result: MethodChannel.Result) {
        val wanted = when (name) {
            "camera" -> listOf(Manifest.permission.CAMERA)
            "location" -> listOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)
            "mic" -> listOf(Manifest.permission.RECORD_AUDIO)
            // Newer phones let an app save its own videos without asking.
            "gallery" -> if (Build.VERSION.SDK_INT >= 29) emptyList() else listOf(Manifest.permission.WRITE_EXTERNAL_STORAGE)
            else -> return result.error("unknown", name, null)
        }
        if (wanted.isEmpty() || granted(wanted.first())) return result.success("granted")
        val code = nextRequest++
        waiting[code] = wanted to result
        ActivityCompat.requestPermissions(activity, wanted.toTypedArray(), code)
    }

    private fun granted(name: String) =
        ContextCompat.checkSelfPermission(activity, name) == PackageManager.PERMISSION_GRANTED

    fun permissionResult(code: Int, results: IntArray) {
        val (names, result) = waiting.remove(code) ?: return
        result.success(
            when {
                results.any { it == PackageManager.PERMISSION_GRANTED } -> "granted"
                ActivityCompat.shouldShowRequestPermissionRationale(activity, names.first()) -> "denied"
                else -> "blocked"
            },
        )
    }

    // Network

    /**
     * A hotspot has no internet, so Android may send our traffic over mobile
     * data, where the host cannot be reached. This keeps it on Wi-Fi.
     */
    private fun joinNetwork(result: MethodChannel.Result) {
        leaveNetwork()
        val wifi = activity.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
        val mode = if (Build.VERSION.SDK_INT >= 29) WifiManager.WIFI_MODE_FULL_LOW_LATENCY else @Suppress("DEPRECATION") WifiManager.WIFI_MODE_FULL_HIGH_PERF
        wifiLock = wifi.createWifiLock(mode, "zordar:match").apply { acquire() }

        val manager = activity.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        @Suppress("DEPRECATION")
        val onWifi = manager.allNetworks.firstOrNull {
            manager.getNetworkCapabilities(it)?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
        }
        if (onWifi != null) manager.bindProcessToNetwork(onWifi)
        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                manager.bindProcessToNetwork(network)
            }

            override fun onLost(network: Network) {
                if (manager.boundNetworkForProcess == network) manager.bindProcessToNetwork(null)
            }
        }
        val request = android.net.NetworkRequest.Builder()
            .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
            .removeCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .build()
        manager.registerNetworkCallback(request, callback)
        wifiCallback = callback
        result.success(onWifi != null)
    }

    private fun leaveNetwork() {
        val manager = activity.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        wifiCallback?.let { manager.unregisterNetworkCallback(it) }
        wifiCallback = null
        manager.bindProcessToNetwork(null)
        wifiLock?.takeIf { it.isHeld }?.release()
        wifiLock = null
    }

    private fun vibrate(ms: Long) {
        @Suppress("DEPRECATION")
        val vibrator = activity.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        if (vibrator.hasVibrator()) {
            vibrator.vibrate(VibrationEffect.createOneShot(ms.coerceIn(1, 1000), VibrationEffect.DEFAULT_AMPLITUDE))
        }
    }
}
