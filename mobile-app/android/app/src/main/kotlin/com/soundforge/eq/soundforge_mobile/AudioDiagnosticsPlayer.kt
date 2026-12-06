// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
package com.soundforge.eq.soundforge_mobile

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.Process
import kotlin.math.PI
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.random.Random

/**
 * Self-contained safe-level (-18 dBFS) AudioTrack reference signal generator.
 * Exposes its own legitimate audioSessionId so SoundForge EQ effects attach cleanly
 * without relying on deprecated session 0 or external apps.
 */
class AudioDiagnosticsPlayer(
    private val context: Context,
    private val onSessionStarted: (Int) -> Unit,
    private val onSessionStopped: (Int) -> Unit
) {
    companion object {
        private const val SAMPLE_RATE = 48000
        // -18 dBFS peak amplitude (safe for ears and headphones even with EQ boosts)
        private const val SAFE_AMPLITUDE = 0.1259 * Short.MAX_VALUE
    }

    @Volatile private var running = false
    @Volatile private var mode: String = "pink" // pink | sine | left | right | stereo | sweep | substep | polarity | calib
    @Volatile private var freqHz: Double = 1000.0
    @Volatile private var calibChannel: String = "L" // L | R | C
    @Volatile private var calibLevelDb: Double = -18.0 // -42 .. -12 dBFS safe calibration range
    @Volatile private var track: AudioTrack? = null
    @Volatile private var sessionId: Int = 0

    private var workerThread: Thread? = null
    private var focusRequest: AudioFocusRequest? = null
    private val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        if (change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) {
            stop()
        }
    }

    @Synchronized
    fun start(
        nextMode: String,
        nextFreqHz: Float,
        nextCalibChannel: String = "L",
        nextCalibLevelDb: Float = -18.0f
    ): Int {
        mode = nextMode
        freqHz = nextFreqHz.toDouble().coerceIn(20.0, 20000.0)
        calibChannel = if (nextCalibChannel == "R" || nextCalibChannel == "C") nextCalibChannel else "L"
        calibLevelDb = nextCalibLevelDb.toDouble().coerceIn(-42.0, -12.0)
        DspEngineState.testSignalMode = mode
        DspEngineState.testSignalFreqHz = freqHz.toFloat()

        if (running && track != null) {
            DspEngineState.notifyChanged()
            return sessionId
        }

        if (!requestAudioFocus()) {
            DspEngineState.lastError = "Audio focus denied by system (call or active exclusive audio)."
            DspEngineState.notifyChanged()
            return 0
        }

        val minBuf = AudioTrack.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_OUT_STEREO,
            AudioFormat.ENCODING_PCM_16BIT
        ).coerceAtLeast(4096)

        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()

        val fmt = AudioFormat.Builder()
            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
            .setSampleRate(SAMPLE_RATE)
            .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
            .build()

        val created = try {
            AudioTrack.Builder()
                .setAudioAttributes(attrs)
                .setAudioFormat(fmt)
                .setBufferSizeInBytes(minBuf * 2)
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build()
        } catch (t: Throwable) {
            abandonAudioFocus()
            DspEngineState.lastError = "Diagnostics AudioTrack failed to initialize: ${t.message ?: t.javaClass.simpleName}"
            DspEngineState.notifyChanged()
            return 0
        }

        if (created.state != AudioTrack.STATE_INITIALIZED) {
            try { created.release() } catch (_: Throwable) {}
            abandonAudioFocus()
            DspEngineState.lastError = "Diagnostics AudioTrack returned uninitialized state."
            DspEngineState.notifyChanged()
            return 0
        }

        track = created
        sessionId = created.audioSessionId
        running = true

        DspEngineState.testSignalActive = true
        DspEngineState.testSignalSessionId = sessionId
        onSessionStarted(sessionId)

        try {
            created.play()
        } catch (t: Throwable) {
            stop()
            DspEngineState.lastError = "Diagnostics AudioTrack play failed: ${t.message ?: t.javaClass.simpleName}"
            DspEngineState.notifyChanged()
            return 0
        }

        workerThread = Thread({
            Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO)
            val framesPerChunk = 1024
            val pcm = ShortArray(framesPerChunk * 2)
            var phaseL = 0.0
            var phaseR = 0.0
            var b0 = 0.0; var b1 = 0.0; var b2 = 0.0; var b3 = 0.0; var b4 = 0.0; var b5 = 0.0; var b6 = 0.0
            var sampleClock = 0L

            while (running) {
                val curMode = mode
                val curFreq = freqHz
                val step = 2.0 * PI * curFreq / SAMPLE_RATE

                for (i in 0 until framesPerChunk) {
                    var lVal = 0.0
                    var rVal = 0.0

                    when (curMode) {
                        "pink" -> {
                            val w = Random.nextDouble(-1.0, 1.0)
                            b0 = 0.99886 * b0 + w * 0.0555179
                            b1 = 0.99332 * b1 + w * 0.0750759
                            b2 = 0.96900 * b2 + w * 0.1538520
                            b3 = 0.86650 * b3 + w * 0.3104856
                            b4 = 0.55000 * b4 + w * 0.5329522
                            b5 = -0.7616 * b5 - w * 0.0168980
                            val pink = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362) * 0.14
                            b6 = w * 0.115926
                            lVal = pink
                            rVal = pink
                        }
                        "sine" -> {
                            val s = sin(phaseL)
                            phaseL = (phaseL + step) % (2.0 * PI)
                            lVal = s
                            rVal = s
                        }
                        "left" -> {
                            lVal = sin(phaseL)
                            phaseL = (phaseL + (2.0 * PI * 440.0 / SAMPLE_RATE)) % (2.0 * PI)
                            rVal = 0.0
                        }
                        "right" -> {
                            lVal = 0.0
                            rVal = sin(phaseR)
                            phaseR = (phaseR + (2.0 * PI * 660.0 / SAMPLE_RATE)) % (2.0 * PI)
                        }
                        "stereo" -> {
                            // 1s stereo alternating L/R -> 1s mono center phase check
                            val cycle = (sampleClock / SAMPLE_RATE) % 3L
                            val sL = sin(phaseL)
                            val sR = sin(phaseR)
                            phaseL = (phaseL + (2.0 * PI * 440.0 / SAMPLE_RATE)) % (2.0 * PI)
                            phaseR = (phaseR + (2.0 * PI * 554.37 / SAMPLE_RATE)) % (2.0 * PI)
                            when (cycle) {
                                0L -> { lVal = sL; rVal = 0.0 }
                                1L -> { lVal = 0.0; rVal = sR }
                                else -> { lVal = sL * 0.7; rVal = sL * 0.7 }
                            }
                        }
                        "sweep" -> {
                            // 10s continuous logarithmic sweep 20 Hz -> 20 kHz
                            val sweepFrames = SAMPLE_RATE * 10L
                            val t = (sampleClock % sweepFrames).toDouble() / sweepFrames.toDouble()
                            val instFreq = (20.0 * 1000.0.pow(t)).coerceIn(20.0, 20000.0)
                            phaseL = (phaseL + 2.0 * PI * instFreq / SAMPLE_RATE) % (2.0 * PI)
                            val s = sin(phaseL)
                            lVal = s
                            rVal = s
                            if (i == framesPerChunk - 1) {
                                DspEngineState.testSignalFreqHz = instFreq.toFloat()
                                if (sampleClock % (SAMPLE_RATE / 8L) < framesPerChunk) {
                                    DspEngineState.notifyChanged()
                                }
                            }
                        }
                        "substep" -> {
                            // Stepped bass frequencies (25, 32, 40, 50, 63, 80 Hz) for rattle/resonance checks
                            val bassSteps = doubleArrayOf(25.0, 32.0, 40.0, 50.0, 63.0, 80.0)
                            val segFrames = (SAMPLE_RATE * 1.5).toInt()
                            val segIdx = ((sampleClock / segFrames) % bassSteps.size.toLong()).toInt()
                            val segPos = (sampleClock % segFrames).toDouble() / segFrames.toDouble()
                            val edgeFade = when {
                                segPos < 0.04 -> segPos / 0.04
                                segPos > 0.96 -> (1.0 - segPos) / 0.04
                                else -> 1.0
                            }
                            val targetHz = bassSteps[segIdx]
                            phaseL = (phaseL + 2.0 * PI * targetHz / SAMPLE_RATE) % (2.0 * PI)
                            val s = sin(phaseL) * edgeFade
                            lVal = s
                            rVal = s
                            if (i == framesPerChunk - 1 && sampleClock % (SAMPLE_RATE / 4L) < framesPerChunk) {
                                DspEngineState.testSignalFreqHz = targetHz.toFloat()
                                DspEngineState.notifyChanged()
                            }
                        }
                        "polarity" -> {
                            // Alternates 1.5s In-Phase (+L, +R) vs 1.5s Inverted-Phase (+L, -R) at 250 Hz
                            val segFrames = (SAMPLE_RATE * 1.5).toInt()
                            val inverted = ((sampleClock / segFrames) % 2L) == 1L
                            phaseL = (phaseL + 2.0 * PI * 250.0 / SAMPLE_RATE) % (2.0 * PI)
                            val s = sin(phaseL)
                            lVal = s
                            rVal = if (inverted) -s else s
                            if (i == framesPerChunk - 1 && sampleClock % (SAMPLE_RATE / 4L) < framesPerChunk) {
                                DspEngineState.testSignalFreqHz = if (inverted) -250.0f else 250.0f
                                DspEngineState.notifyChanged()
                            }
                        }
                        "calib" -> {
                            // Pure calibration tone for ear audiogram test, strictly capped <= -12 dBFS
                            phaseL = (phaseL + step) % (2.0 * PI)
                            val relLin = 10.0.pow((calibLevelDb + 18.0) / 20.0).coerceIn(0.05, 1.99)
                            val s = sin(phaseL) * relLin
                            when (calibChannel) {
                                "L" -> { lVal = s; rVal = 0.0 }
                                "R" -> { lVal = 0.0; rVal = s }
                                else -> { lVal = s; rVal = s }
                            }
                        }
                    }

                    pcm[i * 2] = (lVal * SAFE_AMPLITUDE).roundToInt().coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
                    pcm[i * 2 + 1] = (rVal * SAFE_AMPLITUDE).roundToInt().coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
                    sampleClock++
                }

                try {
                    val activeTrack = track ?: break
                    val written = activeTrack.write(pcm, 0, pcm.size)
                    if (written < 0) break
                } catch (_: Throwable) {
                    break
                }
            }
        }, "SoundForge-DiagAudio").apply {
            isDaemon = true
            start()
        }

        DspEngineState.notifyChanged()
        return sessionId
    }

    @Synchronized
    fun updateParameters(nextMode: String, nextFreqHz: Float) {
        mode = nextMode
        freqHz = nextFreqHz.toDouble().coerceIn(20.0, 16000.0)
        DspEngineState.testSignalMode = mode
        DspEngineState.testSignalFreqHz = freqHz.toFloat()
        DspEngineState.notifyChanged()
    }

    @Synchronized
    fun stop() {
        val prevSession = sessionId
        running = false
        try {
            track?.pause()
            track?.flush()
            track?.stop()
        } catch (_: Throwable) {
        }
        try {
            workerThread?.join(350)
        } catch (_: Throwable) {
        }
        workerThread = null
        try {
            track?.release()
        } catch (_: Throwable) {
        }
        track = null
        sessionId = 0
        abandonAudioFocus()

        DspEngineState.testSignalActive = false
        DspEngineState.testSignalMode = "off"
        DspEngineState.testSignalSessionId = 0
        if (prevSession > 0) {
            onSessionStopped(prevSession)
        }
        DspEngineState.notifyChanged()
    }

    private fun requestAudioFocus(): Boolean {
        val am = audioManager ?: return true
        val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            .setOnAudioFocusChangeListener(focusListener)
            .build()
        focusRequest = req
        return am.requestAudioFocus(req) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
    }

    private fun abandonAudioFocus() {
        val req = focusRequest ?: return
        try {
            audioManager?.abandonAudioFocusRequest(req)
        } catch (_: Throwable) {
        }
        focusRequest = null
    }
}
