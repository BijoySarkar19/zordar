package io.github.bijoysarkar19.zordar

import android.content.Context
import android.media.AudioAttributes
import android.media.SoundPool
import android.os.SystemClock
import io.flutter.FlutterInjector
import java.nio.ByteBuffer
import java.nio.ByteOrder

class PlayedSound(val id: String, val atMillis: Long, val volume: Float, val rate: Float)

/** Plays short sounds without delay, and remembers them for a video's sound. */
class SoundBox(private val context: Context) {
    private val pool = SoundPool.Builder()
        .setMaxStreams(12)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build(),
        )
        .build()
    private val loader = FlutterInjector.instance().flutterLoader()
    private val loaded = mutableMapOf<String, Int>()
    private var log: MutableList<PlayedSound>? = null
    private var logStart = 0L

    private fun path(id: String) = loader.getLookupKeyForAsset("assets/sounds/$id.wav")

    init {
        val folder = loader.getLookupKeyForAsset("assets/sounds")
        for (name in context.assets.list(folder).orEmpty()) {
            if (name.endsWith(".wav")) context.assets.openFd("$folder/$name").use {
                loaded[name.removeSuffix(".wav")] = pool.load(it, 1)
            }
        }
    }

    fun play(id: String, volume: Double, rate: Double) {
        val sound = loaded[id] ?: return
        val v = volume.toFloat().coerceIn(0f, 1f)
        val r = rate.toFloat().coerceIn(.5f, 2f)
        pool.play(sound, v, v, 1, 0, r)
        log?.add(PlayedSound(id, SystemClock.elapsedRealtime() - logStart, v, r))
    }

    fun startLog() {
        logStart = SystemClock.elapsedRealtime()
        log = mutableListOf()
    }

    fun endLog(): List<PlayedSound> = log.orEmpty().also { log = null }

    /** The samples of one sound, for mixing into a video. */
    fun samples(id: String): ShortArray {
        val bytes = context.assets.open(path(id)).use { it.readBytes() }
        val data = ByteBuffer.wrap(bytes, WAV_HEADER, bytes.size - WAV_HEADER).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
        return ShortArray(data.remaining()).also { data.get(it) }
    }

    fun close() = pool.release()

    companion object {
        /** Every sound is 16-bit mono at this rate. See scripts/make_sounds.py. */
        const val RATE = 22050
        private const val WAV_HEADER = 44
    }
}
