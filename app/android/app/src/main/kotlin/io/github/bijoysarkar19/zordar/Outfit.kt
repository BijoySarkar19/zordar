package io.github.bijoysarkar19.zordar

import android.graphics.Bitmap
import android.graphics.Color

/**
 * A small colour description of clothes: 12 numbers for the top and 12 for the
 * legs. Nine are colours around the wheel, then black, grey and white. The
 * face is never looked at.
 */
object Outfit {
    private const val BINS = 12

    /** [k] holds x, y and score for each of the 17 points, from 0 to 1. */
    fun describe(image: Bitmap, k: FloatArray): DoubleArray {
        val out = DoubleArray(BINS * 2)
        // Shoulders 5 and 6, hips 11 and 12, knees 13 and 14, ankles 15 and 16.
        if (seen(k, 5) && seen(k, 6) && seen(k, 11) && seen(k, 12)) {
            for (row in 1..9) for (column in 1..7) {
                val down = row / 10f
                val across = .1f + column / 10f
                val left = mix(k, 5, 11, down)
                val right = mix(k, 6, 12, down)
                add(image, left.first + (right.first - left.first) * across, left.second + (right.second - left.second) * across, out, 0)
            }
        }
        for ((from, to) in listOf(11 to 13, 12 to 14, 13 to 15, 14 to 16)) {
            if (!seen(k, from) || !seen(k, to)) continue
            for (step in 1..8) mix(k, from, to, step / 9f).let { add(image, it.first, it.second, out, BINS) }
        }
        scale(out, 0)
        scale(out, BINS)
        return out
    }

    private fun seen(k: FloatArray, i: Int) = k[i * 3 + 2] > .4f

    private fun mix(k: FloatArray, a: Int, b: Int, t: Float) =
        (k[a * 3] + (k[b * 3] - k[a * 3]) * t) to (k[a * 3 + 1] + (k[b * 3 + 1] - k[a * 3 + 1]) * t)

    private fun add(image: Bitmap, x: Float, y: Float, out: DoubleArray, from: Int) {
        val px = (x * image.width).toInt()
        val py = (y * image.height).toInt()
        if (px < 0 || py < 0 || px >= image.width || py >= image.height) return
        val hsv = FloatArray(3)
        Color.colorToHSV(image.getPixel(px, py), hsv)
        // Shared between neighbours, so a small change of light is a small change here.
        val colourful = ((hsv[1] - .15f) / .2f).coerceIn(0f, 1f) * ((hsv[2] - .12f) / .15f).coerceIn(0f, 1f)
        val place = hsv[0] / 40f
        val first = place.toInt() % 9
        val next = place - place.toInt()
        out[from + first] += (colourful * (1 - next)).toDouble()
        out[from + (first + 1) % 9] += (colourful * next).toDouble()
        val plain = (1 - colourful).toDouble()
        val dark = ((.4 - hsv[2]) / .2).coerceIn(0.0, 1.0)
        val light = ((hsv[2] - .6) / .2).coerceIn(0.0, 1.0)
        out[from + 9] += plain * dark
        out[from + 10] += plain * (1 - dark - light)
        out[from + 11] += plain * light
    }

    private fun scale(out: DoubleArray, from: Int) {
        val sum = (from until from + BINS).sumOf { out[it] }
        if (sum > 0) for (i in from until from + BINS) out[i] = (out[i] / sum).coerceIn(0.0, 1.0)
    }
}
