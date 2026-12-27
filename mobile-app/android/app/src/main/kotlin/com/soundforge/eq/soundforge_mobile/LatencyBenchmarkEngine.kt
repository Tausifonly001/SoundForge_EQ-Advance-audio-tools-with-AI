// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
package com.soundforge.eq.soundforge_mobile

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.AudioTimestamp
import android.media.AudioTrack
import android.media.MediaRecorder
import android.media.audiofx.DynamicsProcessing
import android.os.Build
import android.os.Process
import androidx.core.content.ContextCompat
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.log10
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * Truthful, hardware-based audio latency measurement engine with TWO distinct methods:
 *
 * 1. Pipeline Stack Benchmark (`measurePipelineLatency`):
 *    Uses AudioTrack.getTimestamp() on a real USAGE_GAME AudioTrack (comparing standard
 *    buffer vs PERFORMANCE_MODE_LOW_LATENCY buffer) and reports the actual live
 *    DynamicsProcessing variant/frame duration. Explicitly marks that Bluetooth wireless
 *    transmission and earbud DAC buffers are EXCLUDED from AudioTrack.getTimestamp().
 *
 * 2. Acoustic Loopback Benchmark (`startAcousticLoopback`):
 *    Opt-in microphone + speaker/earbud measurement. Plays a safe -15 dBFS linear
 *    chirp burst (1.4–6.0 kHz, 28 ms Hann-windowed) 5 times while recording via
 *    UNPROCESSED (if supported) or VOICE_RECOGNITION. Performs normalized cross-correlation
 *    against the exact reference chirp and computes median round-trip latency, jitter,
 *    and SNR confidence. Rejects noisy/unreliable captures instead of fabricating numbers.
 */
object LatencyBenchmarkEngine {

    private const val CHIRP_DURATION_MS = 28
    private const val CHIRP_START_HZ = 1400.0
    private const val CHIRP_END_HZ = 6000.0
    // Safe -15 dBFS peak amplitude
    private const val CHIRP_AMPLITUDE = 0.1778
    private const val TRIAL_COUNT = 5
    private const val MAX_EXPECTED_LATENCY_MS = 850
    private const val MIN_VALID_LATENCY_MS = 10
    private const val MIN_CONFIDENT_PEAK_RATIO = 4.0 // peak / RMS noise floor

    private val acousticRunning = AtomicBoolean(false)
    private val acousticCancelled = AtomicBoolean(false)
    @Volatile
    private var acousticThread: Thread? = null

    fun isAcousticTestRunning(): Boolean = acousticRunning.get()

    fun cancelAcousticTest() {
        acousticCancelled.set(true)
        try {
            acousticThread?.join(500)
        } catch (_: Throwable) {
        }
        acousticThread = null
        acousticRunning.set(false)
    }

    /**
     * Synchronous fast pipeline latency probe (~1.1 s on worker thread).
     * Never invents numbers: returns valid=false if AudioTrack.getTimestamp() never advances.
     */
    fun measurePipelineLatency(context: Context): Map<String, Any?> {
        val am = context.applicationContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        SoundForgeService.resolveCurrentOutputRoute(am)
        val sr = (am?.getProperty(AudioManager.PROPERTY_OUTPUT_SAMPLE_RATE)?.toIntOrNull() ?: 48000)
            .coerceIn(16000, 96000)
        val nativeFrames = (am?.getProperty(AudioManager.PROPERTY_OUTPUT_FRAMES_PER_BUFFER)?.toIntOrNull() ?: 256)
            .coerceIn(64, 4096)

        val useLowLatencyPath = DspEngineState.gamingModeActive ||
            DspEngineState.dspDetachedForGaming ||
            DspEngineState.bypassed

        val minBufBytes = AudioTrack.getMinBufferSize(
            sr,
            AudioFormat.CHANNEL_OUT_STEREO,
            AudioFormat.ENCODING_PCM_16BIT
        ).coerceAtLeast(nativeFrames * 4)

        val targetBufBytes = if (useLowLatencyPath) {
            (nativeFrames * 2 * 4).coerceAtLeast(minBufBytes)
        } else {
            minBufBytes * 2
        }

        val attrs = AudioAttributes.Builder()
            .setUsage(if (useLowLatencyPath) AudioAttributes.USAGE_GAME else AudioAttributes.USAGE_MEDIA)
            .setContentType(if (useLowLatencyPath) AudioAttributes.CONTENT_TYPE_SONIFICATION else AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()

        val fmt = AudioFormat.Builder()
            .setSampleRate(sr)
            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
            .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
            .build()

        val perfMode = if (useLowLatencyPath) {
            AudioTrack.PERFORMANCE_MODE_LOW_LATENCY
        } else {
            AudioTrack.PERFORMANCE_MODE_NONE
        }

        val track = try {
            AudioTrack.Builder()
                .setAudioAttributes(attrs)
                .setAudioFormat(fmt)
                .setBufferSizeInBytes(targetBufBytes)
                .setTransferMode(AudioTrack.MODE_STREAM)
                .setPerformanceMode(perfMode)
                .build()
        } catch (t: Throwable) {
            return mapOf(
                "valid" to false,
                "method" to "pipeline_timestamp",
                "error" to "AudioTrack init failed: ${t.message ?: t.javaClass.simpleName}"
            )
        }

        if (track.state != AudioTrack.STATE_INITIALIZED) {
            try { track.release() } catch (_: Throwable) {}
            return mapOf(
                "valid" to false,
                "method" to "pipeline_timestamp",
                "error" to "AudioTrack returned uninitialized state."
            )
        }

        var probeDp: DynamicsProcessing? = null
        var probeDpAppliedDesc = "Detached (0 ms app DSP)"
        var probeDpFrameMs = 0.0

        try {
            // Attach a matching temporary DynamicsProcessing effect to measure the REAL
            // configured DSP path (skipped when in Direct Pass-Through or bypassed!)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
                DspEngineState.hasDynamicsProcessing &&
                !DspEngineState.dspDetachedForGaming &&
                !DspEngineState.bypassed
            ) {
                val isGamingLowLat = DspEngineState.gamingModeActive &&
                    DspEngineState.gamingModeProfile == "low_latency_dsp"
                val variants = if (isGamingLowLat) {
                    listOf(
                        DynamicsProcessing.VARIANT_FAVOR_TIME_RESOLUTION,
                        DynamicsProcessing.VARIANT_FAVOR_FREQUENCY_RESOLUTION
                    )
                } else {
                    listOf(DynamicsProcessing.VARIANT_FAVOR_FREQUENCY_RESOLUTION)
                }
                val frames = if (isGamingLowLat) {
                    listOf(DspEngineState.gamingPreferredFrameMs.coerceIn(5.0f, 20.0f), 10.0f, 20.0f).distinct()
                } else {
                    listOf(20.0f)
                }
                var initErr: Throwable? = null
                outer@ for (v in variants) {
                    for (f in frames) {
                        try {
                            val cfgTuple = SoundForgeService.buildDynamicsConfigForCurrentMode(2, v, f)
                            val inst = DynamicsProcessing(Int.MAX_VALUE / 4, track.audioSessionId, cfgTuple.config)
                            inst.enabled = true
                            probeDp = inst
                            val readBack = inst.config
                            probeDpFrameMs = readBack.preferredFrameDuration.toDouble()
                            val vLabel = if (readBack.variant == DynamicsProcessing.VARIANT_FAVOR_TIME_RESOLUTION) "Time-Res" else "Freq-Res"
                            probeDpAppliedDesc = "$vLabel @ ${probeDpFrameMs.roundToInt()} ms (${cfgTuple.stagesSummary})"
                            break@outer
                        } catch (t: Throwable) {
                            initErr = t
                        }
                    }
                }
                if (probeDp == null) {
                    probeDpAppliedDesc = "HAL blocked DP on fast/low-lat track (${initErr?.javaClass?.simpleName ?: "err"})"
                }
            }

            val actualBufFrames = track.bufferSizeInFrames
            val bufferDurationMs = (actualBufFrames.toDouble() * 1000.0) / sr.toDouble()
            val actualPerfMode = track.performanceMode
            val actualPerfLabel = when (actualPerfMode) {
                AudioTrack.PERFORMANCE_MODE_LOW_LATENCY -> "LOW_LATENCY"
                AudioTrack.PERFORMANCE_MODE_POWER_SAVING -> "POWER_SAVING"
                else -> "STANDARD"
            }

            val chunkFrames = nativeFrames.coerceIn(128, 512)
            val silence = ShortArray(chunkFrames * 2)
            var totalFramesWritten = 0L
            val samplesMs = mutableListOf<Double>()
            val ts = AudioTimestamp()

            track.play()
            val startNs = System.nanoTime()
            val maxRunNs = 1_150_000_000L

            while (System.nanoTime() - startNs < maxRunNs) {
                val written = track.write(silence, 0, silence.size, AudioTrack.WRITE_BLOCKING)
                if (written <= 0) break
                totalFramesWritten += (written / 2)

                // Ignore first ~180 ms warmup
                if (System.nanoTime() - startNs > 180_000_000L && track.getTimestamp(ts)) {
                    if (ts.framePosition > 0 && ts.nanoTime > 0) {
                        val nowNs = System.nanoTime()
                        val deltaNs = (nowNs - ts.nanoTime).coerceIn(-50_000_000L, 250_000_000L)
                        val estPlayed = ts.framePosition + (deltaNs.toDouble() * sr.toDouble()) / 1_000_000_000.0
                        val latencyFrames = totalFramesWritten.toDouble() - estPlayed
                        val latMs = (latencyFrames * 1000.0) / sr.toDouble()
                        if (latMs.isFinite() && latMs in 0.5..500.0) {
                            samplesMs.add(latMs)
                        }
                    }
                }
            }

            val isBtRoute = DspEngineState.routeCategory == "bluetooth"
            if (samplesMs.isEmpty()) {
                return mapOf(
                    "valid" to false,
                    "method" to "pipeline_timestamp",
                    "sampleRateHz" to sr,
                    "bufferFrames" to actualBufFrames,
                    "bufferDurationMs" to round2(bufferDurationMs),
                    "performanceMode" to actualPerfLabel,
                    "dspStateLabel" to probeDpAppliedDesc,
                    "dspFrameDurationMs" to round2(probeDpFrameMs),
                    "routeLabel" to DspEngineState.routeLabel,
                    "routeCategory" to DspEngineState.routeCategory,
                    "includesBluetoothRadio" to false,
                    "timestampMs" to System.currentTimeMillis(),
                    "error" to "Hardware did not report advancing AudioTrack timestamps on this route."
                )
            }

            val sorted = samplesMs.sorted()
            val median = percentile(sorted, 0.5)
            val minMs = sorted.first()
            val maxMs = sorted.last()
            val dspAlgoNote = if (!DspEngineState.dspDetachedForGaming && !DspEngineState.bypassed && probeDpFrameMs > 0) {
                "Includes AudioTrack stack latency; DynamicsProcessing adds ~${probeDpFrameMs.roundToInt()} ms block processing hint ($probeDpAppliedDesc)."
            } else {
                "Zero SoundForge DSP nodes attached (direct pass-through)."
            }

            return mapOf(
                "valid" to true,
                "method" to "pipeline_timestamp",
                "medianMs" to round2(median),
                "minMs" to round2(minMs),
                "maxMs" to round2(maxMs),
                "sampleCount" to sorted.size,
                "confidence" to if (sorted.size >= 15) "high" else if (sorted.size >= 5) "medium" else "low",
                "sampleRateHz" to sr,
                "bufferFrames" to actualBufFrames,
                "bufferDurationMs" to round2(bufferDurationMs),
                "performanceMode" to actualPerfLabel,
                "dspStateLabel" to probeDpAppliedDesc,
                "dspFrameDurationMs" to round2(probeDpFrameMs),
                "gamingModeActive" to DspEngineState.gamingModeActive,
                "gamingModeProfile" to DspEngineState.gamingModeProfile,
                "routeLabel" to DspEngineState.routeLabel,
                "routeCategory" to DspEngineState.routeCategory,
                "includesBluetoothRadio" to false,
                "timestampMs" to System.currentTimeMillis(),
                "note" to (if (isBtRoute) "App/pipeline stack latency only — EXCLUDES Bluetooth radio & earbud DAC buffering. Use Acoustic Loopback for true end-to-end wireless latency. " else "App/pipeline stack latency measured via AudioTrack.getTimestamp(). ") + dspAlgoNote
            )
        } finally {
            try { probeDp?.enabled = false } catch (_: Throwable) {}
            try { probeDp?.release() } catch (_: Throwable) {}
            try { track.pause(); track.flush(); track.stop() } catch (_: Throwable) {}
            try { track.release() } catch (_: Throwable) {}
        }
    }

    /**
     * Opt-in acoustic loopback measurement. Must run on a background thread.
     */
    fun startAcousticLoopback(
        context: Context,
        onComplete: (Map<String, Any?>) -> Unit
    ) {
        if (ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.RECORD_AUDIO
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            onComplete(
                mapOf(
                    "valid" to false,
                    "method" to "acoustic_loopback",
                    "error" to "Microphone permission (RECORD_AUDIO) is required for acoustic loopback measurement."
                )
            )
            return
        }

        if (!acousticRunning.compareAndSet(false, true)) {
            onComplete(
                mapOf(
                    "valid" to false,
                    "method" to "acoustic_loopback",
                    "error" to "An acoustic latency test is already running."
                )
            )
            return
        }
        acousticCancelled.set(false)

        val appCtx = context.applicationContext
        acousticThread = Thread({
            Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO)
            try {
                val res = runAcousticLoopbackInternal(appCtx)
                onComplete(res)
            } catch (t: Throwable) {
                onComplete(
                    mapOf(
                        "valid" to false,
                        "method" to "acoustic_loopback",
                        "error" to "Acoustic test failed: ${t.message ?: t.javaClass.simpleName}"
                    )
                )
            } finally {
                acousticRunning.set(false)
                acousticThread = null
            }
        }, "SoundForge-AcousticLat").apply {
            isDaemon = true
            start()
        }
    }

    private fun runAcousticLoopbackInternal(context: Context): Map<String, Any?> {
        val am = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        SoundForgeService.resolveCurrentOutputRoute(am)
        val sr = (am?.getProperty(AudioManager.PROPERTY_OUTPUT_SAMPLE_RATE)?.toIntOrNull() ?: 48000)
            .coerceIn(16000, 48000)
        val supportsUnprocessed = am?.getProperty(AudioManager.PROPERTY_SUPPORT_AUDIO_SOURCE_UNPROCESSED) == "true"
        val nativeFrames = (am?.getProperty(AudioManager.PROPERTY_OUTPUT_FRAMES_PER_BUFFER)?.toIntOrNull() ?: 256)
            .coerceIn(64, 2048)

        val recSource = if (supportsUnprocessed) {
            MediaRecorder.AudioSource.UNPROCESSED
        } else {
            MediaRecorder.AudioSource.VOICE_RECOGNITION
        }
        val recSourceLabel = if (supportsUnprocessed) "UNPROCESSED" else "VOICE_RECOGNITION"

        val minRecBuf = AudioRecord.getMinBufferSize(
            sr,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        if (minRecBuf <= 0) {
            return mapOf(
                "valid" to false,
                "method" to "acoustic_loopback",
                "error" to "Device microphone rejected $sr Hz mono capture."
            )
        }

        val minPlayBuf = AudioTrack.getMinBufferSize(
            sr,
            AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        ).coerceAtLeast(nativeFrames * 2)

        val useLowLatencyPath = DspEngineState.gamingModeActive || DspEngineState.dspDetachedForGaming
        val playBufBytes = if (useLowLatencyPath) (nativeFrames * 2 * 2).coerceAtLeast(minPlayBuf) else minPlayBuf * 2

        val recorder = AudioRecord(
            recSource,
            sr,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
            minRecBuf.coerceAtLeast(sr) // ~0.5s buffer headroom to avoid drops
        )

        val player = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(if (useLowLatencyPath) AudioAttributes.USAGE_GAME else AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setSampleRate(sr)
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build()
            )
            .setBufferSizeInBytes(playBufBytes)
            .setTransferMode(AudioTrack.MODE_STREAM)
            .setPerformanceMode(
                if (useLowLatencyPath) AudioTrack.PERFORMANCE_MODE_LOW_LATENCY
                else AudioTrack.PERFORMANCE_MODE_NONE
            )
            .build()

        if (recorder.state != AudioRecord.STATE_INITIALIZED || player.state != AudioTrack.STATE_INITIALIZED) {
            try { recorder.release() } catch (_: Throwable) {}
            try { player.release() } catch (_: Throwable) {}
            return mapOf(
                "valid" to false,
                "method" to "acoustic_loopback",
                "error" to "Unable to initialize simultaneous playback & microphone streams."
            )
        }

        var probeDp: DynamicsProcessing? = null
        var dspLabel = if (DspEngineState.dspDetachedForGaming || DspEngineState.bypassed) {
            "Detached (0 ms app DSP)"
        } else {
            DspEngineState.activeDpStagesSummary
        }
        var dspFrameMs = 0.0

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
                DspEngineState.hasDynamicsProcessing &&
                !DspEngineState.dspDetachedForGaming &&
                !DspEngineState.bypassed
            ) {
                val cfgTuple = SoundForgeService.buildDynamicsConfigForCurrentMode(1)
                try {
                    probeDp = DynamicsProcessing(Int.MAX_VALUE / 4, player.audioSessionId, cfgTuple.config)
                    probeDp.enabled = true
                    val readBack = probeDp.config
                    dspFrameMs = readBack.preferredFrameDuration.toDouble()
                    val vLabel = if (readBack.variant == DynamicsProcessing.VARIANT_FAVOR_TIME_RESOLUTION) "Time-Res" else "Freq-Res"
                    dspLabel = "$vLabel @ ${dspFrameMs.roundToInt()} ms (${cfgTuple.stagesSummary})"
                } catch (_: Throwable) {
                }
            }

            // Build Hann-windowed linear chirp reference
            val chirpLen = (sr * CHIRP_DURATION_MS) / 1000
            val chirpFloat = DoubleArray(chirpLen)
            val chirpPcm = ShortArray(chirpLen)
            val tSec = chirpLen.toDouble() / sr.toDouble()
            for (i in 0 until chirpLen) {
                val t = i.toDouble() / sr.toDouble()
                val phase = 2.0 * PI * (CHIRP_START_HZ * t + ((CHIRP_END_HZ - CHIRP_START_HZ) / (2.0 * tSec)) * t * t)
                val hann = 0.5 * (1.0 - cos((2.0 * PI * i) / (chirpLen - 1)))
                val s = sin(phase) * hann
                chirpFloat[i] = s
                chirpPcm[i] = (s * CHIRP_AMPLITUDE * Short.MAX_VALUE).roundToInt()
                    .coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
            }

            val captureSamples = (sr * MAX_EXPECTED_LATENCY_MS) / 1000
            val minLag = ((sr * MIN_VALID_LATENCY_MS) / 1000).coerceAtLeast(1)
            val maxLag = (captureSamples - chirpLen - 1).coerceAtLeast(minLag + 1)

            val trialsMs = mutableListOf<Double>()
            val trialSnrs = mutableListOf<Double>()
            val recBuf = ShortArray(captureSamples)
            val warmSilence = ShortArray(nativeFrames.coerceIn(128, 512))

            recorder.startRecording()
            player.play()
            // Warm up output path briefly with silence so cold-start doesn't bias trial 1
            for (w in 0 until 4) {
                if (acousticCancelled.get()) break
                player.write(warmSilence, 0, warmSilence.size, AudioTrack.WRITE_BLOCKING)
            }
            // Flush any pre-buffered ambient frames
            val flushBuf = ShortArray(512)
            recorder.read(flushBuf, 0, flushBuf.size, AudioRecord.READ_NON_BLOCKING)

            for (trial in 0 until TRIAL_COUNT) {
                if (acousticCancelled.get()) {
                    return mapOf(
                        "valid" to false,
                        "method" to "acoustic_loopback",
                        "cancelled" to true,
                        "error" to "Acoustic latency test cancelled."
                    )
                }

                // Clear stale input samples right before firing the chirp
                var drained = 0
                while (drained < 4) {
                    val n = recorder.read(flushBuf, 0, flushBuf.size, AudioRecord.READ_NON_BLOCKING)
                    if (n <= 0) break
                    drained++
                }

                val emitStartNs = System.nanoTime()
                player.write(chirpPcm, 0, chirpPcm.size, AudioTrack.WRITE_BLOCKING)

                var totalRead = 0
                val readChunk = 512
                val tmp = ShortArray(readChunk)
                while (totalRead < captureSamples && !acousticCancelled.get()) {
                    val toRead = minOf(readChunk, captureSamples - totalRead)
                    val got = recorder.read(tmp, 0, toRead, AudioRecord.READ_BLOCKING)
                    if (got <= 0) break
                    System.arraycopy(tmp, 0, recBuf, totalRead, got)
                    totalRead += got
                    // Guard against stuck capture
                    if (System.nanoTime() - emitStartNs > (MAX_EXPECTED_LATENCY_MS + 350) * 1_000_000L) break
                }

                if (totalRead > minLag + chirpLen + 64) {
                    val effectiveMaxLag = minOf(maxLag, totalRead - chirpLen - 1)
                    val result = detectChirpLag(recBuf, totalRead, chirpFloat, minLag, effectiveMaxLag)
                    if (result != null && result.peakToNoiseRatio >= MIN_CONFIDENT_PEAK_RATIO) {
                        val latMs = (result.lagSamples.toDouble() * 1000.0) / sr.toDouble()
                        trialsMs.add(latMs)
                        val snrDb = 20.0 * log10(result.peakToNoiseRatio.coerceAtLeast(1.0))
                        trialSnrs.add(snrDb)
                    }
                }

                // Short quiet gap between chirps so reflections decay
                Thread.sleep(160)
            }

            if (trialsMs.isEmpty()) {
                return mapOf(
                    "valid" to false,
                    "method" to "acoustic_loopback",
                    "sampleRateHz" to sr,
                    "recordingSource" to recSourceLabel,
                    "routeLabel" to DspEngineState.routeLabel,
                    "routeCategory" to DspEngineState.routeCategory,
                    "includesBluetoothRadio" to (DspEngineState.routeCategory == "bluetooth"),
                    "timestampMs" to System.currentTimeMillis(),
                    "error" to "Could not reliably detect the chirp echo. Hold the earbud/speaker right next to the phone microphone, raise media volume moderately, and retry in a quiet room."
                )
            }

            val sorted = trialsMs.sorted()
            val median = percentile(sorted, 0.5)
            val minMs = sorted.first()
            val maxMs = sorted.last()
            val spreadMs = maxMs - minMs
            val medianSnrDb = percentile(trialSnrs.sorted(), 0.5)

            val confidence = when {
                sorted.size >= 3 && spreadMs <= 22.0 && medianSnrDb >= 16.0 -> "high"
                sorted.size >= 2 && spreadMs <= 45.0 -> "medium"
                else -> "low"
            }

            return mapOf(
                "valid" to true,
                "method" to "acoustic_loopback",
                "medianMs" to round2(median),
                "minMs" to round2(minMs),
                "maxMs" to round2(maxMs),
                "jitterMs" to round2(spreadMs),
                "snrDb" to round2(medianSnrDb),
                "sampleCount" to sorted.size,
                "trialsAttempted" to TRIAL_COUNT,
                "confidence" to confidence,
                "sampleRateHz" to sr,
                "recordingSource" to recSourceLabel,
                "bufferFrames" to player.bufferSizeInFrames,
                "bufferDurationMs" to round2((player.bufferSizeInFrames.toDouble() * 1000.0) / sr.toDouble()),
                "performanceMode" to if (player.performanceMode == AudioTrack.PERFORMANCE_MODE_LOW_LATENCY) "LOW_LATENCY" else "STANDARD",
                "dspStateLabel" to dspLabel,
                "dspFrameDurationMs" to round2(dspFrameMs),
                "gamingModeActive" to DspEngineState.gamingModeActive,
                "gamingModeProfile" to DspEngineState.gamingModeProfile,
                "routeLabel" to DspEngineState.routeLabel,
                "routeCategory" to DspEngineState.routeCategory,
                "includesBluetoothRadio" to (DspEngineState.routeCategory == "bluetooth"),
                "timestampMs" to System.currentTimeMillis(),
                "note" to "True acoustic round-trip latency (includes phone output, Bluetooth/wire transport, earbud decode/DAC, air gap, and phone mic capture)."
            )
        } finally {
            try { probeDp?.enabled = false } catch (_: Throwable) {}
            try { probeDp?.release() } catch (_: Throwable) {}
            try { recorder.stop() } catch (_: Throwable) {}
            try { recorder.release() } catch (_: Throwable) {}
            try { player.pause(); player.flush(); player.stop() } catch (_: Throwable) {}
            try { player.release() } catch (_: Throwable) {}
        }
    }

    private data class ChirpMatch(val lagSamples: Int, val peakToNoiseRatio: Double)

    /**
     * Normalized cross-correlation with RMS noise floor ratio.
     * Step=2 coarse scan followed by full-resolution refinement around peak for fast,
     * deterministic execution on mobile CPUs (~10 ms per trial).
     */
    private fun detectChirpLag(
        recorded: ShortArray,
        recLen: Int,
        ref: DoubleArray,
        minLag: Int,
        maxLag: Int
    ): ChirpMatch? {
        if (maxLag <= minLag || recLen < minLag + ref.size) return null

        val normRec = DoubleArray(recLen) { recorded[it].toDouble() / 32768.0 }
        var refEnergy = 0.0
        for (v in ref) refEnergy += v * v
        if (refEnergy <= 1e-9) return null

        val step = 2
        val coarseCount = ((maxLag - minLag) / step) + 1
        var bestCoarseLag = minLag
        var bestCoarseCorr = 0.0
        var sumSq = 0.0
        var nVals = 0

        var lag = minLag
        while (lag <= maxLag) {
            var acc = 0.0
            var k = 0
            while (k < ref.size) {
                acc += normRec[lag + k] * ref[k]
                k += 2
            }
            val mag = abs(acc)
            if (mag > bestCoarseCorr) {
                bestCoarseCorr = mag
                bestCoarseLag = lag
            }
            sumSq += mag * mag
            nVals++
            lag += step
        }
        if (nVals <= 2 || coarseCount <= 2) return null

        // Refine ±16 samples at 1-sample precision
        val refineStart = (bestCoarseLag - 16).coerceAtLeast(minLag)
        val refineEnd = (bestCoarseLag + 16).coerceAtMost(maxLag)
        var bestLag = bestCoarseLag
        var bestMag = 0.0
        var bestFullCorr = 0.0
        for (l in refineStart..refineEnd) {
            var acc = 0.0
            for (k in ref.indices) {
                acc += normRec[l + k] * ref[k]
            }
            val mag = abs(acc)
            if (mag > bestMag) {
                bestMag = mag
                bestFullCorr = acc
                bestLag = l
            }
        }
        // Compute noise floor RMS excluding a ±64-sample guard window around the peak
        val noiseSqList = ArrayList<Double>(nVals)
        var idxLag = minLag
        while (idxLag <= maxLag) {
            if (abs(idxLag - bestLag) > ref.size) {
                var acc = 0.0
                var k = 0
                while (k < ref.size) {
                    acc += normRec[idxLag + k] * ref[k]
                    k += 2
                }
                noiseSqList.add(acc * acc)
            }
            idxLag += step
        }
        val noiseRms = if (noiseSqList.isNotEmpty()) {
            sqrt(noiseSqList.average()).coerceAtLeast(1e-7)
        } else {
            sqrt(sumSq / nVals).coerceAtLeast(1e-7)
        }
        // Scale coarse-decimated noise RMS by 2 to match full-resolution correlation magnitude
        val scaledPeakRatio = if (bestFullCorr != 0.0) bestMag / (noiseRms * 2.0) else 0.0
        return ChirpMatch(bestLag, scaledPeakRatio)
    }

    private fun percentile(sorted: List<Double>, q: Double): Double {
        if (sorted.isEmpty()) return 0.0
        if (sorted.size == 1) return sorted.first()
        val pos = (q.coerceIn(0.0, 1.0) * (sorted.size - 1))
        val lo = pos.toInt()
        val hi = (lo + 1).coerceAtMost(sorted.size - 1)
        val frac = pos - lo
        return sorted[lo] * (1.0 - frac) + sorted[hi] * frac
    }

    private fun round2(v: Double): Double = (v * 100.0).roundToInt() / 100.0
}
