package io.github.bijoysarkar19.zordar

import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.StatFs
import android.provider.MediaStore
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder

/** Finishes match videos and puts them in the phone's gallery. */
class VideoStore(private val context: Context) {
    fun freeMegabytes() = (StatFs(context.cacheDir.path).availableBytes / 1_048_576).toInt()

    /** Adds the game's sounds, unless the microphone already recorded them. */
    fun save(file: File, played: List<PlayedSound>?, sounds: SoundBox): String {
        if (played == null) return publish(file)
        val mixed = File(file.path + ".sound.mp4")
        return try {
            addSound(file, mixed, played, sounds)
            publish(mixed)
        } finally {
            mixed.delete()
        }
    }

    private fun publish(file: File): String {
        val name = "ZORDAR-${System.currentTimeMillis()}.mp4"
        val values = ContentValues().apply {
            put(MediaStore.Video.Media.DISPLAY_NAME, name)
            put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
        }
        val resolver = context.contentResolver
        if (Build.VERSION.SDK_INT >= 29) {
            values.put(MediaStore.Video.Media.RELATIVE_PATH, FOLDER)
            values.put(MediaStore.Video.Media.IS_PENDING, 1)
            val uri = resolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, values) ?: error("The gallery refused the video")
            try {
                resolver.openOutputStream(uri)!!.use { out -> file.inputStream().use { it.copyTo(out) } }
            } catch (e: Exception) {
                resolver.delete(uri, null, null)
                throw e
            }
            resolver.update(uri, ContentValues().apply { put(MediaStore.Video.Media.IS_PENDING, 0) }, null, null)
            return uri.toString()
        }
        @Suppress("DEPRECATION")
        val folder = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MOVIES), "ZORDAR").apply { mkdirs() }
        val target = File(folder, name)
        file.copyTo(target)
        @Suppress("DEPRECATION")
        values.put(MediaStore.Video.Media.DATA, target.path)
        val uri = resolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, values)
        MediaScannerConnection.scanFile(context, arrayOf(target.path), arrayOf("video/mp4"), null)
        return (uri ?: Uri.fromFile(target)).toString()
    }

    /** Only the videos this app saved. */
    fun list(): List<Map<String, Any?>> {
        val out = mutableListOf<Map<String, Any?>>()
        val columns = arrayOf(MediaStore.Video.Media._ID, MediaStore.Video.Media.DATE_ADDED, MediaStore.Video.Media.DURATION, MediaStore.Video.Media.SIZE)
        try {
            context.contentResolver.query(
                MediaStore.Video.Media.EXTERNAL_CONTENT_URI, columns,
                "${MediaStore.Video.Media.DISPLAY_NAME} LIKE ?", arrayOf("ZORDAR-%"),
                "${MediaStore.Video.Media.DATE_ADDED} DESC",
            )?.use { c ->
                while (c.moveToNext() && out.size < 100) {
                    out += mapOf(
                        "uri" to Uri.withAppendedPath(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, c.getLong(0).toString()).toString(),
                        "date" to c.getLong(1) * 1000,
                        "length" to c.getLong(2) / 1000,
                        "size" to c.getLong(3),
                    )
                }
            }
        } catch (_: SecurityException) {
            // Older Android without storage permission: there is nothing to list.
        }
        return out
    }

    fun open(uri: String) = context.startActivity(
        Intent(Intent.ACTION_VIEW).setDataAndType(Uri.parse(uri), "video/mp4")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK),
    )

    private fun addSound(from: File, to: File, played: List<PlayedSound>, sounds: SoundBox) {
        val extractor = MediaExtractor()
        val muxer = MediaMuxer(to.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        try {
            extractor.setDataSource(from.path)
            val track = (0 until extractor.trackCount).first {
                extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)!!.startsWith("video/")
            }
            val format = extractor.getTrackFormat(track)
            if (format.containsKey(MediaFormat.KEY_ROTATION)) muxer.setOrientationHint(format.getInteger(MediaFormat.KEY_ROTATION))
            extractor.selectTrack(track)
            val picture = muxer.addTrack(format)
            val length = format.getLong(MediaFormat.KEY_DURATION)

            // The whole sound track is small when compressed, so it is made first.
            val (soundFormat, packets) = encode(Mixer(played, sounds), length)
            val sound = muxer.addTrack(soundFormat)
            muxer.start()
            val info = MediaCodec.BufferInfo()
            val buffer = ByteBuffer.allocate(4 * 1024 * 1024)
            var next = 0
            while (true) {
                val size = extractor.readSampleData(buffer, 0)
                val time = if (size < 0) Long.MAX_VALUE else extractor.sampleTime
                while (next < packets.size && packets[next].first <= time) {
                    val (at, bytes) = packets[next++]
                    info.set(0, bytes.size, at, 0)
                    muxer.writeSampleData(sound, ByteBuffer.wrap(bytes), info)
                }
                if (size < 0) break
                val key = extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC != 0
                info.set(0, size, time, if (key) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0)
                muxer.writeSampleData(picture, buffer, info)
                extractor.advance()
            }
            muxer.stop()
        } finally {
            extractor.release()
            muxer.release()
        }
    }

    private fun encode(mixer: Mixer, micros: Long): Pair<MediaFormat, List<Pair<Long, ByteArray>>> {
        val rate = SoundBox.RATE
        val wanted = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, rate, 1).apply {
            setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
            setInteger(MediaFormat.KEY_BIT_RATE, 64_000)
        }
        val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
        val packets = mutableListOf<Pair<Long, ByteArray>>()
        try {
            codec.configure(wanted, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            codec.start()
            val total = micros * rate / 1_000_000
            var done = 0L
            var ended = false
            var format = codec.outputFormat
            val info = MediaCodec.BufferInfo()
            while (true) {
                if (!ended) {
                    val i = codec.dequeueInputBuffer(5000)
                    if (i >= 0) {
                        val input = codec.getInputBuffer(i)!!
                        val count = minOf(1024L, total - done, (input.capacity() / 2).toLong()).toInt().coerceAtLeast(0)
                        input.clear()
                        input.order(ByteOrder.nativeOrder()).asShortBuffer().put(mixer.next(count))
                        ended = done + count >= total
                        codec.queueInputBuffer(
                            i, 0, count * 2, done * 1_000_000 / rate,
                            if (ended) MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0,
                        )
                        done += count
                    }
                }
                val o = codec.dequeueOutputBuffer(info, 5000)
                if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) format = codec.outputFormat
                if (o < 0) continue
                val setup = info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0
                if (info.size > 0 && !setup) {
                    val bytes = ByteArray(info.size)
                    codec.getOutputBuffer(o)!!.apply { position(info.offset) }.get(bytes)
                    packets += info.presentationTimeUs to bytes
                }
                codec.releaseOutputBuffer(o, false)
                if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return format to packets
            }
        } finally {
            codec.release()
        }
    }

    private companion object {
        const val FOLDER = "Movies/ZORDAR"
    }
}

/** Plays the remembered sounds again, into numbers instead of a speaker. */
class Mixer(played: List<PlayedSound>, private val sounds: SoundBox) {
    private class Voice(val samples: ShortArray, val start: Long, val volume: Float, val rate: Float)

    private val cache = mutableMapOf<String, ShortArray>()
    private val coming = ArrayDeque(
        played.sortedBy { it.atMillis }.map {
            Voice(cache.getOrPut(it.id) { sounds.samples(it.id) }, it.atMillis * SoundBox.RATE / 1000, it.volume, it.rate)
        },
    )
    private val active = mutableListOf<Voice>()
    private var position = 0L

    fun next(count: Int): ShortArray {
        val sum = FloatArray(count)
        while (coming.isNotEmpty() && coming.first().start < position + count) active += coming.removeFirst()
        val voices = active.iterator()
        while (voices.hasNext()) {
            val v = voices.next()
            var finished = false
            for (i in 0 until count) {
                val t = position + i - v.start
                if (t < 0) continue
                val at = (t * v.rate).toInt()
                if (at >= v.samples.size) {
                    finished = true
                    break
                }
                sum[i] += v.samples[at] * v.volume
            }
            if (finished) voices.remove()
        }
        position += count
        return ShortArray(count) { sum[it].coerceIn(-32768f, 32767f).toInt().toShort() }
    }
}
