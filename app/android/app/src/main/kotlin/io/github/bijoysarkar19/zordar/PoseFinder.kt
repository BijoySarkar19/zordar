package io.github.bijoysarkar19.zordar

import android.content.Context
import android.graphics.Bitmap
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.poselandmarker.PoseLandmarker

/** Finds people and their joints, entirely on this phone. */
class PoseFinder(context: Context, model: String, people: Int, private val still: Boolean = false) {
    private val finder: PoseLandmarker = PoseLandmarker.createFromOptions(
        context,
        PoseLandmarker.PoseLandmarkerOptions.builder()
            .setBaseOptions(BaseOptions.builder().setModelAssetPath("pose_landmarker_$model.task").build())
            .setRunningMode(if (still) RunningMode.IMAGE else RunningMode.VIDEO)
            .setNumPoses(people)
            .setMinPoseDetectionConfidence(.4f)
            .setMinPosePresenceConfidence(.4f)
            .setMinTrackingConfidence(.4f)
            .build(),
    )
    private var last = 0L

    /** One array for each person: x, y and score for each of 17 points. */
    fun find(image: Bitmap, millis: Long): List<FloatArray> {
        last = maxOf(last + 1, millis)
        val picture = BitmapImageBuilder(image).build()
        val result = if (still) finder.detect(picture) else finder.detectForVideo(picture, last)
        return result.landmarks().map { points ->
            FloatArray(POINTS.size * 3).also { out ->
                POINTS.forEachIndexed { i, p ->
                    val mark = points[p]
                    out[i * 3] = mark.x()
                    out[i * 3 + 1] = mark.y()
                    out[i * 3 + 2] = mark.visibility().orElse(1f)
                }
            }
        }
    }

    fun close() = finder.close()

    private companion object {
        /** Nose, eyes, ears, shoulders, elbows, wrists, hips, knees and ankles, out of 33. */
        val POINTS = intArrayOf(0, 2, 5, 7, 8, 11, 12, 13, 14, 15, 16, 23, 24, 25, 26, 27, 28)
    }
}
