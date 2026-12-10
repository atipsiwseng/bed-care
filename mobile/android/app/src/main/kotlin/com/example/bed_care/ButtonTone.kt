package com.example.bed_care

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.sin

object ButtonTone {
    private const val sampleRate = 22050
    private var track: AudioTrack? = null

    fun play(gain: Double) {
        try {
            val audio = track ?: create().also { track = it }
            if (audio.playState == AudioTrack.PLAYSTATE_PLAYING) {
                audio.pause()
                audio.stop()
            }
            audio.reloadStaticData()
            audio.setVolume(gain.toFloat().coerceIn(0f, 1f))
            audio.play()
        } catch (_: RuntimeException) {
        }
    }

    private fun create(): AudioTrack {
        val count = (sampleRate * 0.05).toInt()
        val pcm = ShortArray(count) { index ->
            val time = index.toDouble() / sampleRate
            val envelope = exp(-time * 70.0)
            val sample = sin(2.0 * PI * 1320.0 * time) * envelope
            (sample * 32767.0).toInt().coerceIn(-32767, 32767).toShort()
        }
        val audio = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(sampleRate)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build(),
            )
            .setTransferMode(AudioTrack.MODE_STATIC)
            .setBufferSizeInBytes(count * 2)
            .build()
        audio.write(pcm, 0, pcm.size)
        return audio
    }
}
