package com.example.orbito

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import kotlin.concurrent.thread
import kotlin.math.PI
import kotlin.math.sin
import kotlin.random.Random

/**
 * Lightweight zero-asset offline ambient soundscape synthesizer for Android Focus sessions.
 * Generates seamless PCM buffers for Brown Noise, Soft Rain, and Deep Pulse.
 */
object OrbitoAmbientAudio {
    private const val SAMPLE_RATE = 22050
    private var track: AudioTrack? = null
    @Volatile
    private var currentVolume: Float = 0.45f

    fun start(kind: String, volume: Float = 0.45f) {
        stop()
        if (kind == "off") return
        currentVolume = volume.coerceIn(0.05f, 1.0f)

        thread(isDaemon = true, name = "OrbitoAmbientSynth") {
            try {
                val samplesCount = SAMPLE_RATE * 4 // 4-second seamless loop buffer
                val pcm = ShortArray(samplesCount)
                val rng = Random(42)
                var brown = 0.0
                var rainLp = 0.0

                for (i in 0 until samplesCount) {
                    val sample: Double = when (kind) {
                        "brown_noise" -> {
                            val white = rng.nextDouble(-1.0, 1.0)
                            brown = (brown + 0.025 * white) / 1.025
                            (brown * 2.6).coerceIn(-0.95, 0.95)
                        }
                        "soft_rain" -> {
                            val white = rng.nextDouble(-1.0, 1.0)
                            rainLp = rainLp * 0.84 + white * 0.16
                            val drop = if (rng.nextInt(140) == 0) rng.nextDouble(-0.22, 0.22) else 0.0
                            ((rainLp * 1.45) + drop).coerceIn(-0.95, 0.95)
                        }
                        "deep_pulse" -> {
                            val t = i.toDouble() / SAMPLE_RATE
                            val carrier = sin(2.0 * PI * 110.0 * t) * 0.35 +
                                sin(2.0 * PI * 164.81 * t) * 0.22 +
                                sin(2.0 * PI * 220.0 * t) * 0.12
                            val swell = 0.55 + 0.45 * sin(2.0 * PI * 0.25 * t)
                            (carrier * swell).coerceIn(-0.95, 0.95)
                        }
                        else -> 0.0
                    }
                    pcm[i] = (sample * Short.MAX_VALUE * 0.45).toInt().toShort()
                }

                // Crossfade buffer seam (first/last 512 samples) so looping is click-free
                val fadeLen = 512
                for (i in 0 until fadeLen) {
                    val alpha = i.toDouble() / fadeLen
                    val endIdx = samplesCount - fadeLen + i
                    val blended = (pcm[i] * alpha + pcm[endIdx] * (1.0 - alpha)).toInt().toShort()
                    pcm[i] = blended
                    pcm[endIdx] = blended
                }

                val attrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
                val format = AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(SAMPLE_RATE)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build()

                val audioTrack = AudioTrack.Builder()
                    .setAudioAttributes(attrs)
                    .setAudioFormat(format)
                    .setBufferSizeInBytes(pcm.size * 2)
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .build()

                audioTrack.write(pcm, 0, pcm.size)
                audioTrack.setLoopPoints(0, pcm.size, -1)
                audioTrack.setVolume(currentVolume)
                audioTrack.play()
                track = audioTrack
            } catch (_: Exception) {
                stop()
            }
        }
    }

    fun setVolume(volume: Float) {
        currentVolume = volume.coerceIn(0.05f, 1.0f)
        try {
            track?.setVolume(currentVolume)
        } catch (_: Exception) {
        }
    }

    fun stop() {
        try {
            track?.let {
                if (it.playState == AudioTrack.PLAYSTATE_PLAYING) {
                    it.stop()
                }
                it.release()
            }
            track = null
        } catch (_: Exception) {
        }
    }
}
