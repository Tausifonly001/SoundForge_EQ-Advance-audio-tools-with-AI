// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
package com.soundforge.eq.soundforge_mobile

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.media.audiofx.DynamicsProcessing
import android.os.Build
import android.util.Log
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class GamingModeInstrumentationTest {

    private lateinit var appContext: Context

    @Before
    fun setUp() {
        appContext = ApplicationProvider.getApplicationContext()
        DspEngineState.resetForColdRestoreTest()
        SoundForgeService.queryDeviceCapabilities()
    }

    @After
    fun tearDown() {
        DspEngineState.resetForColdRestoreTest()
    }

    @Test
    fun gamingMode_backupAndRestorePreservesExactStudioFlags() {
        DspEngineState.updateFromMap(
            mapOf(
                "preEqEnabled" to true,
                "mbcEnabled" to true,
                "postEqEnabled" to true,
                "virtualizerEnabled" to true,
                "fftEnabled" to true,
                "limiterEnabled" to true,
                "bypassed" to false
            )
        )

        DspEngineState.applyGamingConfigMap(
            mapOf(
                "gamingModeActive" to true,
                "gamingModeProfile" to "low_latency_dsp",
                "gamingPreferredFrameMs" to 10.0,
                "gamingBypassMbc" to true,
                "gamingBypassPostEq" to true,
                "gamingBypassVirtualizer" to true,
                "gamingPauseVisualizer" to true
            )
        )

        assertTrue(DspEngineState.gamingModeActive)
        assertFalse(DspEngineState.mbcEnabled)
        assertFalse(DspEngineState.postEqEnabled)
        assertFalse(DspEngineState.virtualizerEnabled)
        assertFalse(DspEngineState.fftEnabled)
        assertTrue(DspEngineState.preEqEnabled)
        assertTrue(DspEngineState.limiterEnabled)

        // Normal EQ slider update while Gaming Mode is ON must not re-enable bypassed MBC
        DspEngineState.updateFromMap(mapOf("preampDb" to -2.0, "mbcEnabled" to true))
        assertFalse(DspEngineState.mbcEnabled)

        // Disable Gaming Mode -> restores exact studio settings
        DspEngineState.applyGamingConfigMap(mapOf("gamingModeActive" to false))
        assertFalse(DspEngineState.gamingModeActive)
        assertTrue(DspEngineState.mbcEnabled)
        assertTrue(DspEngineState.postEqEnabled)
        assertTrue(DspEngineState.virtualizerEnabled)
        assertTrue(DspEngineState.fftEnabled)
        assertTrue(DspEngineState.preEqEnabled)
        assertTrue(DspEngineState.limiterEnabled)
    }

    @Test
    fun bluetoothLatencyInspector_reportsRealPublicCapabilitiesAndCodecLimit() {
        val am = appContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val report = BluetoothLatencyInspector.inspect(appContext, am)

        Log.i("SoundForgeGamingTest", "BluetoothLatencyInspector report: $report")
        assertEquals(Build.VERSION.SDK_INT, report["apiLevel"])
        assertEquals(false, report["activeCodecReadable"])
        assertTrue((report["nativeSampleRateHz"] as Int) >= 16000)
        assertNotNull(report["lowLatencyCapabilityTier"])
        assertNotNull(report["codecVisibilityNote"])
    }

    @Test
    fun hardwareDynamicsProcessing_switchesBetweenFreqRes20msAndTimeRes10ms() {
        assertTrue(Build.VERSION.SDK_INT >= Build.VERSION_CODES.P)
        val minBuf = AudioTrack.getMinBufferSize(
            48000,
            AudioFormat.CHANNEL_OUT_STEREO,
            AudioFormat.ENCODING_PCM_16BIT
        ).coerceAtLeast(4096)

        val track = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(48000)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
                    .build()
            )
            .setBufferSizeInBytes(minBuf * 2)
            .setTransferMode(AudioTrack.MODE_STREAM)
            .build()

        var dpStudio: DynamicsProcessing? = null
        var dpGaming: DynamicsProcessing? = null
        try {
            DspEngineState.applyGamingConfigMap(mapOf("gamingModeActive" to false))
            val studioSpec = SoundForgeService.buildDynamicsConfigForCurrentMode(2)
            dpStudio = DynamicsProcessing(Int.MAX_VALUE / 4, track.audioSessionId, studioSpec.config)
            assertEquals(DynamicsProcessing.VARIANT_FAVOR_FREQUENCY_RESOLUTION, dpStudio.config.variant)
            assertEquals(20.0f, dpStudio.config.preferredFrameDuration, 0.5f)
            dpStudio.release()
            dpStudio = null

            // Test Time-Res @ 10 ms and @ 5 ms on real Xiaomi/MT6899 HAL
            for (targetFrame in listOf(10.0f, 5.0f)) {
                DspEngineState.applyGamingConfigMap(
                    mapOf(
                        "gamingModeActive" to true,
                        "gamingModeProfile" to "low_latency_dsp",
                        "gamingPreferredFrameMs" to targetFrame.toDouble(),
                        "gamingBypassMbc" to true,
                        "gamingBypassPostEq" to true
                    )
                )
                val spec = SoundForgeService.buildDynamicsConfigForCurrentMode(2)
                try {
                    val inst = DynamicsProcessing(Int.MAX_VALUE / 4, track.audioSessionId, spec.config)
                    val rb = inst.config
                    Log.i(
                        "SoundForgeGamingTest",
                        "Gaming DP target=${targetFrame}ms OK: variant=${rb.variant}, frameMs=${rb.preferredFrameDuration}, stages=${spec.stagesSummary}"
                    )
                    if (targetFrame == 10.0f) {
                        dpGaming = inst
                        assertEquals(DynamicsProcessing.VARIANT_FAVOR_TIME_RESOLUTION, rb.variant)
                        assertTrue("Expected <= 10.5 ms frame duration, got ${rb.preferredFrameDuration}", rb.preferredFrameDuration <= 10.5f)
                        assertFalse(spec.mbcInUse)
                        assertFalse(spec.postEqInUse)
                    } else {
                        inst.release()
                    }
                } catch (t: Throwable) {
                    Log.i("SoundForgeGamingTest", "Gaming DP target=${targetFrame}ms rejected by HAL: ${t.message}")
                    if (targetFrame == 10.0f) throw t
                }
            }
            // Also verify whether a FAST LOW_LATENCY track rejects DP on this HAL (real behavior!)
            val fastTrack = AudioTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_GAME)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(48000)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
                        .build()
                )
                .setBufferSizeInBytes(minBuf)
                .setTransferMode(AudioTrack.MODE_STREAM)
                .setPerformanceMode(AudioTrack.PERFORMANCE_MODE_LOW_LATENCY)
                .build()
            try {
                val fastSpec = SoundForgeService.buildDynamicsConfigForCurrentMode(2)
                val fastDp = DynamicsProcessing(Int.MAX_VALUE / 4, fastTrack.audioSessionId, fastSpec.config)
                Log.i("SoundForgeGamingTest", "FastTrack+DP ALLOWED: buf=${fastTrack.bufferSizeInFrames}, perf=${fastTrack.performanceMode}")
                fastDp.release()
            } catch (t: Throwable) {
                Log.i("SoundForgeGamingTest", "FastTrack+DP REJECTED by HAL (expected on AudioFlinger fast path): ${t.message}")
            } finally {
                fastTrack.release()
            }
        } finally {
            try { dpStudio?.release() } catch (_: Throwable) {}
            try { dpGaming?.release() } catch (_: Throwable) {}
            try { track.release() } catch (_: Throwable) {}
        }
    }

    @Test
    fun pipelineLatencyBenchmark_measuresStudioVsLowLatencyVsDirectOnHardware() {
        DspEngineState.applyGamingConfigMap(mapOf("gamingModeActive" to false))
        val studio = LatencyBenchmarkEngine.measurePipelineLatency(appContext)
        Log.i("SoundForgeGamingTest", "BENCH_STUDIO=$studio")

        DspEngineState.applyGamingConfigMap(
            mapOf(
                "gamingModeActive" to true,
                "gamingModeProfile" to "low_latency_dsp",
                "gamingPreferredFrameMs" to 10.0
            )
        )
        val lowLat = LatencyBenchmarkEngine.measurePipelineLatency(appContext)
        Log.i("SoundForgeGamingTest", "BENCH_LOW_LAT_DSP=$lowLat")

        DspEngineState.applyGamingConfigMap(
            mapOf(
                "gamingModeActive" to true,
                "gamingModeProfile" to "direct_passthrough"
            )
        )
        val direct = LatencyBenchmarkEngine.measurePipelineLatency(appContext)
        Log.i("SoundForgeGamingTest", "BENCH_DIRECT=$direct")

        // Device must report valid results or truthful error (never fabricated)
        assertTrue(studio.containsKey("valid"))
        assertTrue(lowLat.containsKey("valid"))
        assertTrue(direct.containsKey("valid"))
        assertEquals(false, direct["includesBluetoothRadio"])
    }
}
