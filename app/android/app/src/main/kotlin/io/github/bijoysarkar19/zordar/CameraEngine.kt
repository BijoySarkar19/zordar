package io.github.bijoysarkar19.zordar

import android.annotation.SuppressLint
import android.app.Activity
import android.graphics.Bitmap
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.RectF
import android.hardware.camera2.CameraCharacteristics
import android.os.Handler
import android.os.HandlerThread
import android.os.SystemClock
import android.util.Log
import android.util.Size
import android.view.Surface
import androidx.camera.camera2.interop.Camera2CameraInfo
import androidx.camera.camera2.interop.ExperimentalCamera2Interop
import androidx.camera.core.CameraEffect
import androidx.camera.core.CameraInfo
import androidx.camera.core.CameraSelector
import androidx.camera.core.ConcurrentCamera.SingleCameraConfig
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.UseCaseGroup
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.effects.OverlayEffect
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.video.FallbackStrategy
import androidx.camera.video.FileOutputOptions
import androidx.camera.video.Quality
import androidx.camera.video.QualitySelector
import androidx.camera.video.Recorder
import androidx.camera.video.Recording
import androidx.camera.video.VideoCapture
import androidx.camera.video.VideoRecordEvent
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import com.google.zxing.BarcodeFormat
import com.google.zxing.BinaryBitmap
import com.google.zxing.DecodeHintType
import com.google.zxing.MultiFormatReader
import com.google.zxing.NotFoundException
import com.google.zxing.RGBLuminanceSource
import com.google.zxing.common.HybridBinarizer
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.atan

/** What the game needs from the cameras right now. */
data class CameraPlan(
    /** "pose" to find players, "qr" to read a code, or "none". */
    val back: String,
    /** "off", "both" for both cameras at once, "only" for the respawn wait, or "scan" to look for people in it. */
    val front: String,
    val record: Boolean,
    val hd: Boolean,
    /** "lite", "full", or "auto" to let the phone's own speed decide. */
    val model: String,
    /** Looks at the middle twice, for people far away. */
    val far: Boolean,
    val width: Int,
    val people: Int,
    /** Shortest time between two detections, in milliseconds. */
    val gap: Int,
) {
    companion object {
        fun from(m: Map<*, *>) = CameraPlan(
            back = m["back"] as String,
            front = m["front"] as String,
            record = m["record"] == true,
            hd = m["hd"] == true,
            model = m["model"] as String,
            far = m["far"] == true,
            width = m["width"] as Int,
            people = m["people"] as Int,
            gap = m["gap"] as Int,
        )
    }
}

class CameraEngine(
    private val activity: Activity,
    private val owner: LifecycleOwner,
    private val preview: () -> PreviewView,
    private val sensors: SensorHub,
    private val sounds: SoundBox,
    private val videos: VideoStore,
    private val emit: (Map<String, Any?>) -> Unit,
) {
    private val mainThread = ContextCompat.getMainExecutor(activity)
    private val detecting = Executors.newSingleThreadExecutor()
    private val facing = Executors.newSingleThreadExecutor()
    private val saving = Executors.newSingleThreadExecutor()
    private val overlayThread = HandlerThread("overlay").apply { start() }
    private var provider: ProcessCameraProvider? = null
    private var plan: CameraPlan? = null
    private var finder: PoseFinder? = null
    private var closeFinder: PoseFinder? = null
    private var finderKey = ""
    private var video: VideoCapture<Recorder>? = null
    private var effect: OverlayEffect? = null
    private var recording: Recording? = null

    private var backCamera: androidx.camera.core.Camera? = null

    @Volatile private var overlay: Bitmap? = null
    @Volatile private var clockShift = 0L

    private val codes = MultiFormatReader().apply {
        setHints(mapOf(DecodeHintType.POSSIBLE_FORMATS to listOf(BarcodeFormat.QR_CODE), DecodeHintType.TRY_HARDER to true))
    }

    fun configure(wanted: CameraPlan, result: MethodChannel.Result) {
        val future = ProcessCameraProvider.getInstance(activity)
        future.addListener({
            try {
                val p = future.get()
                provider = p
                result.success(bind(p, wanted))
            } catch (e: Exception) {
                Log.w(TAG, "camera failed", e)
                stop()
                result.error("camera", e.message ?: "The camera did not start", null)
            }
        }, mainThread)
    }

    private fun bind(p: ProcessCameraProvider, wanted: CameraPlan): Map<String, Any?> {
        if (recording != null && plan != null && !wanted.record) stopRecording()
        p.unbindAll()
        backCamera = null
        effect?.close()
        effect = null
        video = null
        plan = wanted
        broken = false
        val pair = frontAndBack(p)
        var facts: Map<String, Any?> = emptyMap()

        var both = wanted.front == "both" && pair != null && wanted.back != "none"
        if (both && wanted.record) {
            // Few phones can film with both. Without it, the video matters more.
            both = !cannotFilmBoth && try {
                facts = bindBoth(p, pair!!, wanted, film = true)
                true
            } catch (e: RuntimeException) {
                Log.w(TAG, "cannot film with both cameras", e)
                forget(p)
                false
            }
        } else if (both) {
            facts = bindBoth(p, pair!!, wanted, film = false)
        }
        if (!both) {
            if (wanted.front == "scan") {
                facts = lens(p.bindToLifecycle(owner, CameraSelector.DEFAULT_FRONT_CAMERA, seeing(wanted).build()).cameraInfo)
            } else if (wanted.front == "only") {
                p.bindToLifecycle(owner, CameraSelector.DEFAULT_FRONT_CAMERA, faceAnalysis())
            } else if (wanted.back != "none") {
                facts = lens(bindBack(p, seeing(wanted), wanted))
            }
        }
        return facts + mapOf(
            "both" to (pair != null),
            "front" to (both || wanted.front == "only"),
            "record" to (video != null),
        )
    }

    /** The picture on the screen, and the search for people or codes. */
    private fun seeing(wanted: CameraPlan) = UseCaseGroup.Builder()
        .addUseCase(preview4by3())
        .addUseCase(analysis(wanted.width).apply {
            val run = if (wanted.back == "qr") ::readCode else ::findPeople
            setAnalyzer(detecting) { image -> guarded(image, run) }
        })

    private fun forget(p: ProcessCameraProvider) {
        p.unbindAll()
        effect?.close()
        effect = null
        video = null
        backCamera = null
    }

    /** Found out only after both cameras had started. */
    private var cannotFilmBoth = false

    private fun bindBoth(
        p: ProcessCameraProvider, pair: Pair<CameraInfo, CameraInfo>, wanted: CameraPlan, film: Boolean,
    ): Map<String, Any?> {
        val back = seeing(wanted)
        if (film) {
            // Two cameras leave less room, so this video is at most 720p.
            val recorder = Recorder.Builder()
                .setQualitySelector(QualitySelector.from(Quality.HD, FallbackStrategy.lowerQualityOrHigherThan(Quality.SD)))
                .setTargetVideoEncodingBitRate(4_500_000)
                .build()
            val capture = VideoCapture.withOutput(recorder)
            val drawing = overlayEffect()
            effect = drawing
            back.addUseCase(capture).addEffect(drawing)
            video = capture
        }
        val face = UseCaseGroup.Builder().addUseCase(faceAnalysis()).build()
        val cameras = p.bindToLifecycle(
            listOf(
                SingleCameraConfig(pair.second.cameraSelector, back.build(), owner),
                SingleCameraConfig(pair.first.cameraSelector, face, owner),
            ),
        )
        val camera = cameras.cameras.first { it.cameraInfo.lensFacing == CameraSelector.LENS_FACING_BACK }
        backCamera = camera
        if (film) watch(cameras.cameras)
        return lens(camera.cameraInfo)
    }

    /** Some phones agree at first and fail when the cameras start. */
    private fun watch(cameras: List<androidx.camera.core.Camera>) {
        val mine = plan
        for (c in cameras) c.cameraInfo.cameraState.observe(owner) { state ->
            val error = state.error ?: return@observe
            if (plan !== mine || cannotFilmBoth) return@observe
            Log.w(TAG, "both cameras failed, code ${error.code}", error.cause)
            if (error.code == androidx.camera.core.CameraState.ERROR_STREAM_CONFIG) {
                cannotFilmBoth = true
                emit(mapOf("t" to "bothFailed"))
            }
        }
    }

    /** Tries with recording first. Some phones cannot run all three uses at once. */
    private fun bindBack(p: ProcessCameraProvider, group: UseCaseGroup.Builder, wanted: CameraPlan): CameraInfo {
        if (wanted.record) {
            try {
                val best = if (wanted.hd) Quality.FHD else Quality.HD
                val recorder = Recorder.Builder()
                    .setQualitySelector(QualitySelector.from(best, FallbackStrategy.lowerQualityOrHigherThan(Quality.HD)))
                    .setTargetVideoEncodingBitRate(if (wanted.hd) 8_000_000 else 4_500_000)
                    .build()
                val capture = VideoCapture.Builder(recorder).setTargetFrameRate(android.util.Range(24, 30)).build()
                val drawing = overlayEffect()
                val all = group.addUseCase(capture).addEffect(drawing).build()
                val camera = p.bindToLifecycle(owner, CameraSelector.DEFAULT_BACK_CAMERA, all)
                video = capture
                effect = drawing
                backCamera = camera
                return camera.cameraInfo
            } catch (e: IllegalArgumentException) {
                Log.w(TAG, "no recording on this phone", e)
                p.unbindAll()
            }
            val plain = UseCaseGroup.Builder().addUseCase(preview4by3()).addUseCase(
                analysis(wanted.width).apply { setAnalyzer(detecting) { image -> guarded(image, ::findPeople) } },
            )
            return p.bindToLifecycle(owner, CameraSelector.DEFAULT_BACK_CAMERA, plain.build()).also { backCamera = it }.cameraInfo
        }
        return p.bindToLifecycle(owner, CameraSelector.DEFAULT_BACK_CAMERA, group.build()).also { backCamera = it }.cameraInfo
    }

    /** Returns the zoom the phone really used. */
    fun zoom(times: Float): Double {
        val camera = backCamera ?: return 1.0
        val most = camera.cameraInfo.zoomState.value?.maxZoomRatio ?: 1f
        val used = times.coerceIn(1f, maxOf(1f, most))
        camera.cameraControl.setZoomRatio(used)
        return used.toDouble()
    }

    /** How bright the room looks, from 0 to 1. */
    private fun brightness(b: Bitmap): Double {
        var sum = 0L
        for (row in 1..8) for (column in 1..8) {
            val c = b.getPixel(b.width * column / 9, b.height * row / 9)
            sum += (c shr 16 and 255) * 3 + (c shr 8 and 255) * 6 + (c and 255)
        }
        return sum / (64 * 2550.0)
    }

    private fun frontAndBack(p: ProcessCameraProvider): Pair<CameraInfo, CameraInfo>? {
        for (set in p.availableConcurrentCameraInfos) {
            val front = set.firstOrNull { it.lensFacing == CameraSelector.LENS_FACING_FRONT }
            val back = set.firstOrNull { it.lensFacing == CameraSelector.LENS_FACING_BACK }
            if (front != null && back != null) return front to back
        }
        return null
    }

    @Suppress("DEPRECATION")
    private fun rotation() = activity.windowManager.defaultDisplay?.rotation ?: Surface.ROTATION_90

    private fun preview4by3() = Preview.Builder()
        .setResolutionSelector(
            ResolutionSelector.Builder().setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY).build(),
        )
        .setTargetRotation(rotation())
        .build()
        .apply { surfaceProvider = preview().surfaceProvider }

    private fun analysis(width: Int) = ImageAnalysis.Builder()
        .setResolutionSelector(
            ResolutionSelector.Builder()
                .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
                .setResolutionStrategy(
                    ResolutionStrategy(Size(width, width * 3 / 4), ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER),
                )
                .build(),
        )
        .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
        .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_RGBA_8888)
        .setOutputImageRotationEnabled(true)
        .setTargetRotation(rotation())
        .build()

    private fun faceAnalysis() = analysis(320).apply { setAnalyzer(facing) { image -> guarded(image, ::sendFace) } }

    /** How wide the camera sees, to turn degrees into places in the picture. */
    @SuppressLint("UnsafeOptInUsageError")
    @androidx.annotation.OptIn(ExperimentalCamera2Interop::class)
    private fun lens(info: CameraInfo): Map<String, Any?> {
        val c = Camera2CameraInfo.from(info)
        val size = c.getCameraCharacteristic(CameraCharacteristics.SENSOR_INFO_PHYSICAL_SIZE)
        val focal = c.getCameraCharacteristic(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS)?.firstOrNull()
        val sameClock = c.getCameraCharacteristic(CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE) ==
            CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE_REALTIME
        clockShift = if (sameClock) 0 else SystemClock.elapsedRealtimeNanos() - System.nanoTime()
        if (size == null || focal == null || focal <= 0f) return mapOf("across" to 66.0, "down" to 52.0)
        // The analysis picture is 4:3. A wider sensor has its sides cut off.
        val height = minOf(size.height, size.width * 3 / 4)
        val width = minOf(size.width, size.height * 4 / 3)
        return mapOf("across" to angle(width, focal), "down" to angle(height, focal))
    }

    private fun angle(size: Float, focal: Float) = Math.toDegrees(2.0 * atan(size / (2.0 * focal)))

    /** The detector could not start. Trying again for each picture would not help. */
    @Volatile private var broken = false

    private fun guarded(image: ImageProxy, run: (ImageProxy) -> Unit) {
        try {
            if (!broken) run(image)
        } catch (e: Exception) {
            Log.w(TAG, "frame skipped", e)
        } catch (e: LinkageError) {
            // Part of a library is missing on this phone. Say so instead of closing the game.
            Log.e(TAG, "detector failed", e)
            broken = true
            emit(mapOf("t" to "broken"))
        } finally {
            image.close()
        }
    }

    // Finding people

    private var lastFound = 0L

    private fun findPeople(image: ImageProxy) {
        val wanted = plan ?: return
        val began = SystemClock.elapsedRealtime()
        if (began - lastFound < wanted.gap) return
        lastFound = began
        val model = if (wanted.model == "auto") paced else wanted.model
        val key = "$model ${wanted.people}"
        if (finderKey != key) {
            closeFinders()
            finder = PoseFinder(activity, model, wanted.people)
            finderKey = key
        }
        val taken = image.imageInfo.timestamp + clockShift
        val aim = sensors.at(taken)
        val picture = image.toBitmap()
        val people = find(picture, taken / 1_000_000, model, wanted.far)
        val done = SystemClock.elapsedRealtime()
        if (wanted.model == "auto") pace((done - began).toInt())
        emit(
            mapOf(
                "t" to "people",
                "people" to people.map { k ->
                    mapOf("points" to DoubleArray(k.size) { k[it].toDouble() }, "outfit" to Outfit.describe(picture, k))
                },
                "yaw" to aim?.first,
                "pitch" to aim?.second,
                "light" to brightness(picture),
                "model" to model,
                "aspect" to picture.width.toDouble() / picture.height,
                "took" to (done - began).toInt(),
                "age" to ((SystemClock.elapsedRealtimeNanos() - taken) / 1_000_000).toInt(),
            ),
        )
    }

    /**
     * The detector shrinks every picture to 224 points, so somebody across a
     * room is only a few points high. When nobody large is near the crosshair,
     * the middle of the picture is searched again at twice the size.
     */
    private fun find(picture: Bitmap, millis: Long, model: String, far: Boolean): List<FloatArray> {
        val wide = finder!!.find(picture, millis)
        if (!far || wide.any { trunk(it) > .17f && mid(it, 5, 12).first in 0.25f..0.75f }) return wide
        val eye = closeFinder ?: PoseFinder(activity, model, 2, still = true).also { closeFinder = it }
        val middle = Bitmap.createBitmap(picture, picture.width / 4, picture.height / 4, picture.width / 2, picture.height / 2)
        val close = eye.find(middle, millis)
            // Only people whose whole trunk is in the smaller picture are sure.
            .filter(::whole)
            .onEach { k ->
                for (i in 0 until k.size / 3) {
                    k[i * 3] = .25f + k[i * 3] / 2
                    k[i * 3 + 1] = .25f + k[i * 3 + 1] / 2
                }
            }
        // The closer look is more exact, so it replaces the same people.
        return close + wide.filter { w -> close.none { same(it, w) } }
    }

    private fun mid(k: FloatArray, a: Int, b: Int) =
        (k[a * 3] + k[b * 3]) / 2 to (k[a * 3 + 1] + k[b * 3 + 1]) / 2

    /** Shoulders to hips, as a share of the picture's height. */
    private fun trunk(k: FloatArray): Float {
        val top = mid(k, 5, 6)
        val bottom = mid(k, 11, 12)
        return Math.hypot((top.first - bottom.first) * 4.0 / 3, (top.second - bottom.second).toDouble()).toFloat()
    }

    /** Whether the shoulders and hips are all in the picture. */
    private fun whole(k: FloatArray) =
        intArrayOf(5, 6, 11, 12).all { k[it * 3] in 0f..1f && k[it * 3 + 1] in 0f..1f }

    private fun same(a: FloatArray, b: FloatArray): Boolean {
        val p = mid(a, 5, 12)
        val q = mid(b, 5, 12)
        val apart = Math.hypot((p.first - q.first) * 4.0 / 3, (p.second - q.second).toDouble())
        return apart < maxOf(trunk(a), trunk(b)) * .8
    }

    /** The model that "auto" uses now, and how it has been doing. */
    private var paced = "lite"
    private val times = ArrayList<Int>()
    private var settled = false

    /** Moves up to the full model on a fast phone, and back if it was too much. */
    private fun pace(took: Int) {
        if (settled && paced == "lite") return
        // The first pictures include loading the model.
        times += took
        if (times.size < 40) return
        val middle = times.drop(10).sorted()[15]
        times.clear()
        if (paced == "lite") {
            if (middle < 45) paced = "full" else settled = true
        } else if (middle > 90) {
            paced = "lite"
            settled = true
        }
    }

    private fun closeFinders() {
        finder?.close()
        finder = null
        closeFinder?.close()
        closeFinder = null
        finderKey = ""
    }

    // Reading a code

    private fun readCode(image: ImageProxy) {
        val b = image.toBitmap()
        val pixels = IntArray(b.width * b.height)
        b.getPixels(pixels, 0, b.width, 0, 0, b.width, b.height)
        try {
            val found = codes.decodeWithState(BinaryBitmap(HybridBinarizer(RGBLuminanceSource(b.width, b.height, pixels))))
            emit(mapOf("t" to "code", "text" to found.text))
        } catch (_: NotFoundException) {
            // Most pictures have no code in them.
        } finally {
            codes.reset()
        }
    }

    // Face box

    private var lastFace = 0L

    private fun sendFace(image: ImageProxy) {
        val now = SystemClock.elapsedRealtime()
        if (now - lastFace < 110) return
        lastFace = now
        val whole = image.toBitmap()
        val height = 120
        val width = 160
        val mirrored = Matrix().apply { setScale(-width.toFloat() / whole.width, height.toFloat() / whole.height) }
        val small = Bitmap.createBitmap(whole, 0, 0, whole.width, whole.height, mirrored, true)
        val out = ByteArrayOutputStream()
        small.compress(Bitmap.CompressFormat.JPEG, 55, out)
        emit(mapOf("t" to "face", "jpeg" to out.toByteArray()))
    }

    // Recording

    fun overlay(rgba: ByteArray, width: Int, height: Int) {
        if (rgba.size != width * height * 4) return
        // Drawn on another thread, so a new picture is made instead of changing the old one.
        val b = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        b.copyPixelsFromBuffer(java.nio.ByteBuffer.wrap(rgba))
        overlay = b
    }

    /** Puts the match screen on top of the camera picture, in the video only. */
    private fun overlayEffect(): OverlayEffect {
        val paint = Paint(Paint.FILTER_BITMAP_FLAG)
        return OverlayEffect(CameraEffect.VIDEO_CAPTURE, 0, Handler(overlayThread.looper)) {
            Log.w(TAG, "overlay failed", it)
        }.apply {
            setOnDrawListener { frame ->
                val canvas = frame.overlayCanvas
                canvas.drawColor(0, PorterDuff.Mode.CLEAR)
                val b = overlay
                if (b != null) {
                    val area = RectF(frame.cropRect)
                    val turned = frame.rotationDegrees % 180 != 0
                    val w = if (turned) area.height() else area.width()
                    val h = if (turned) area.width() else area.height()
                    // Fill the video, keep the shape, and undo the sensor's rotation.
                    val scale = minOf(w / b.width, h / b.height)
                    val m = Matrix()
                    m.postTranslate(-b.width / 2f, -b.height / 2f)
                    m.postScale(scale, scale)
                    m.postRotate(-frame.rotationDegrees.toFloat())
                    m.postTranslate(area.centerX(), area.centerY())
                    canvas.drawBitmap(b, m, paint)
                }
                true
            }
        }
    }

    @SuppressLint("MissingPermission")
    fun startRecording(mic: Boolean, result: MethodChannel.Result) {
        val capture = video ?: return result.error("record", "This phone cannot record while playing", null)
        if (recording != null) return result.success(null)
        if (videos.freeMegabytes() < 700) return result.error("record", "There is not enough free storage", null)
        val file = File(activity.cacheDir, "match-${System.currentTimeMillis()}.mp4")
        // Leaves room for the finished copy. The video stops by itself at the limit.
        val limit = (videos.freeMegabytes() - 300L) * 1_048_576 / 2
        val options = FileOutputOptions.Builder(file).setFileSizeLimit(limit).build()
        var pending = capture.output.prepareRecording(activity, options)
        if (mic) pending = pending.withAudioEnabled()
        recording = pending.start(mainThread) { event ->
            when (event) {
                is VideoRecordEvent.Start -> sounds.startLog()
                is VideoRecordEvent.Finalize -> {
                    recording = null
                    val played = sounds.endLog()
                    val saved = file.length() > 0 && event.recordingStats.numBytesRecorded > 0
                    emit(mapOf("t" to "recorded", "state" to "saving"))
                    saving.execute { save(file, saved, if (mic) null else played) }
                }
            }
        }
        result.success(null)
    }

    private fun save(file: File, saved: Boolean, played: List<PlayedSound>?) {
        try {
            check(saved) { "Nothing was recorded" }
            val uri = videos.save(file, played, sounds)
            emit(mapOf("t" to "recorded", "state" to "saved", "uri" to uri))
        } catch (e: Exception) {
            Log.w(TAG, "video not saved", e)
            emit(mapOf("t" to "recorded", "state" to "failed", "why" to e.message))
        } finally {
            file.delete()
        }
    }

    fun stopRecording() {
        recording?.stop()
        recording = null
    }

    fun stop() {
        stopRecording()
        provider?.unbindAll()
        effect?.close()
        effect = null
        video = null
        plan = null
        overlay = null
        // The model uses a lot of memory, so it is not kept outside a match.
        if (!detecting.isShutdown) detecting.execute { closeFinders() }
    }

    fun close() {
        stop()
        detecting.shutdown()
        facing.shutdown()
        saving.shutdown()
        overlayThread.quitSafely()
    }

    private companion object {
        const val TAG = "ZORDAR"
    }
}
