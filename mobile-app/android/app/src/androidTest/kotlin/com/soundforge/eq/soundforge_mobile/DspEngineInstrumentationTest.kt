// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
package com.soundforge.eq.soundforge_mobile

import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.media.audiofx.AudioEffect
import android.media.audiofx.DynamicsProcessing
import android.os.Build
import androidx.core.content.ContextCompat
import androidx.test.core.app.ActivityScenario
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
import kotlin.math.abs

@RunWith(AndroidJUnit4::class)
class DspEngineInstrumentationTest {

    private lateinit var appContext: Context
    private var savedActiveCache: String? = null
    private var hadSavedCache: Boolean = false

    @Before
    fun setUp() {
        appContext = ApplicationProvider.getApplicationContext()
        val prefs = appContext.getSharedPreferences(DspEngineState.PREFS_NAME, Context.MODE_PRIVATE)
        hadSavedCache = prefs.contains(DspEngineState.KEY_ACTIVE_CACHE)
        savedActiveCache = prefs.getString(DspEngineState.KEY_ACTIVE_CACHE, null)
        DspEngineState.resetForColdRestoreTest()
    }

    @After
    fun tearDown() {
        try {
            SoundForgeService.activeInstance?.stopDiagnosticsSignal()
        } catch (_: Throwable) {
        }
        try {
            appContext.stopService(Intent(appContext, SoundForgeService::class.java))
        } catch (_: Throwable) {
        }
        val editor = appContext.getSharedPreferences(DspEngineState.PREFS_NAME, Context.MODE_PRIVATE).edit()
        if (hadSavedCache && savedActiveCache != null) {
            editor.putString(DspEngineState.KEY_ACTIVE_CACHE, savedActiveCache)
        } else {
            editor.remove(DspEngineState.KEY_ACTIVE_CACHE)
        }
        editor.apply()
        DspEngineState.resetForColdRestoreTest()
    }

    @Test
    fun updateFromMap_validatesBoundsRejectsNaNInfAndPopulatesTelemetry() {
        val preGains = MutableList(DspEngineState.PRE_EQ_BAND_COUNT) { idx ->
            when (idx) {
                0 -> 42.0 // Over +24 limit -> clamp to +24
                1 -> Double.NaN // Invalid -> 0f fallback
                2 -> Double.NEGATIVE_INFINITY // Invalid -> 0f fallback
                5 -> -6.5
                else -> 1.25
            }
        }
        val postGains = MutableList(DspEngineState.PRE_EQ_BAND_COUNT) { idx ->
            if (idx == 10) -3.75 else 0.0
        }

        DspEngineState.updateFromMap(
            mapOf(
                "bypassed" to false,
                "globalMixMode" to false,
                "preampDb" to -35.0, // clamp to -24
                "volumeBoostDb" to Double.POSITIVE_INFINITY, // keep previous 0.0f
                "balance" to 2.5, // clamp to 1.0f
                "preEqEnabled" to true,
                "channelSplitMode" to true,
                "preEqGains" to preGains,
                "preEqGainsRight" to List(DspEngineState.PRE_EQ_BAND_COUNT) { -2.0 },
                "postEqEnabled" to true,
                "postEqGains" to postGains,
                "mbcEnabled" to true,
                "mbcBands" to listOf(
                    mapOf("enabled" to true, "cutoffHz" to 240.0, "thresholdDb" to -20.0, "ratio" to 3.5),
                    mapOf("enabled" to true, "cutoffHz" to 100.0, "thresholdDb" to -16.0, "ratio" to 2.5), // Below band0+200 -> clamped >= 440
                    mapOf("enabled" to true, "cutoffHz" to 20000.0, "thresholdDb" to -14.0, "ratio" to 4.0)
                ),
                "limiterEnabled" to true,
                "limiterThresholdDb" to 6.0, // clamp to 0f
                "limiterRatio" to Double.NaN, // preserve default 8f
                "virtualizerEnabled" to true,
                "virtualizerStrength" to 9999, // clamp to 1000
                "activePresetName" to "Instrument Verified"
            )
        )

        assertEquals(-24.0f, DspEngineState.preampDb, 0.01f)
        assertEquals(0.0f, DspEngineState.volumeBoostDb, 0.01f)
        assertEquals(1.0f, DspEngineState.balance, 0.01f)
        assertEquals(24.0f, DspEngineState.preEqGains[0], 0.01f)
        assertEquals(0.0f, DspEngineState.preEqGains[1], 0.01f)
        assertEquals(0.0f, DspEngineState.preEqGains[2], 0.01f)
        assertEquals(-6.5f, DspEngineState.preEqGains[5], 0.01f)
        assertEquals(-3.75f, DspEngineState.postEqGains[10], 0.01f)
        assertTrue("MBC mid crossover must stay >= low+200Hz", DspEngineState.mbcBands[1].cutoffHz >= 440.0f)
        assertEquals(0.0f, DspEngineState.limiterThresholdDb, 0.01f)
        assertTrue(DspEngineState.limiterRatio.isFinite())
        assertEquals(1000, DspEngineState.virtualizerStrength)

        val telemetry = DspEngineState.toTelemetryMap()
        assertEquals("Instrument Verified", telemetry["activePresetName"])
        assertEquals(Build.VERSION.SDK_INT, telemetry["apiLevel"])
        assertEquals(true, telemetry["postEqEnabled"])
        assertEquals(true, telemetry["channelSplitMode"])
    }

    @Test
    fun hardwareDynamicsProcessing_appliesPreEqPostEqMbcAndLimiterOnRealSession() {
        assertTrue("Expected API 28+ physical/emulator hardware for DynamicsProcessing test", Build.VERSION.SDK_INT >= Build.VERSION_CODES.P)

        val descriptors = AudioEffect.queryEffects()
        assertNotNull(descriptors)
        val hasDp = descriptors.any { it.type == AudioEffect.EFFECT_TYPE_DYNAMICS_PROCESSING }
        assertTrue("Physical device should advertise EFFECT_TYPE_DYNAMICS_PROCESSING", hasDp)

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

        assertEquals(AudioTrack.STATE_INITIALIZED, track.state)
        var dp: DynamicsProcessing? = null
        try {
            val cfg = DynamicsProcessing.Config.Builder(
                DynamicsProcessing.VARIANT_FAVOR_FREQUENCY_RESOLUTION,
                2,
                true, 24,
                true, 3,
                true, 24,
                true
            ).build()

            dp = DynamicsProcessing(Int.MAX_VALUE / 2, track.audioSessionId, cfg)
            dp.enabled = true

            // Input gain + PreEQ 24 bands + PostEQ 24 bands + MBC 3 bands + Limiter
            dp.setInputGainAllChannelsTo(2.5f)
            for (i in 0 until DspEngineState.PRE_EQ_BAND_COUNT) {
                val preBand = dp.getPreEqBandByChannelIndex(0, i)
                preBand.isEnabled = true
                preBand.cutoffFrequency = DspEngineState.DEFAULT_PRE_EQ_CUTOFFS[i]
                preBand.gain = if (i == 0) 4.0f else if (i == 12) -2.5f else 0.0f
                dp.setPreEqBandByChannelIndex(0, i, preBand)

                val postBand = dp.getPostEqBandByChannelIndex(0, i)
                postBand.isEnabled = true
                postBand.cutoffFrequency = DspEngineState.DEFAULT_PRE_EQ_CUTOFFS[i]
                postBand.gain = if (i == 8) 3.0f else 0.0f
                dp.setPostEqBandByChannelIndex(0, i, postBand)
            }

            for (b in 0 until 3) {
                val band = dp.getMbcBandByChannelIndex(0, b)
                band.isEnabled = true
                band.cutoffFrequency = DspEngineState.MBC_CUTOFFS[b]
                band.threshold = -18.0f
                band.ratio = 3.0f
                band.kneeWidth = 8.0f
                band.attackTime = 12.0f
                band.releaseTime = 200.0f
                dp.setMbcBandByChannelIndex(0, b, band)
            }

            val lim = dp.getLimiterByChannelIndex(0)
            lim.isEnabled = true
            lim.threshold = -1.5f
            lim.ratio = 8.0f
            lim.attackTime = 4.0f
            lim.releaseTime = 180.0f
            lim.postGain = 0.0f
            dp.setLimiterByChannelIndex(0, lim)

            assertTrue(dp.enabled)
            assertTrue(abs(dp.getPreEqBandByChannelIndex(0, 0).gain - 4.0f) < 0.25f)
            assertTrue(abs(dp.getPreEqBandByChannelIndex(0, 12).gain - (-2.5f)) < 0.25f)
            assertTrue(abs(dp.getPostEqBandByChannelIndex(0, 8).gain - 3.0f) < 0.25f)
            assertTrue(abs(dp.getMbcBandByChannelIndex(0, 1).cutoffFrequency - 3200.0f) < 1.0f)
            assertTrue(dp.getLimiterByChannelIndex(0).isEnabled)
            assertTrue(abs(dp.getLimiterByChannelIndex(0).threshold - (-1.5f)) < 0.25f)
        } finally {
            try { dp?.enabled = false } catch (_: Throwable) {}
            try { dp?.release() } catch (_: Throwable) {}
            try { track.release() } catch (_: Throwable) {}
        }
    }

    @Test
    fun mainActivityRecreateAndServiceDiagnosticsSessionAttachCleanlyOnHardware() {
        ActivityScenario.launch(MainActivity::class.java).use { scenario ->
            scenario.onActivity { activity ->
                assertNotNull(activity)
            }

            // Simulate configuration change / rotation recreation
            scenario.recreate()
            scenario.onActivity { activity ->
                assertNotNull(activity)
            }

            val serviceIntent = Intent(appContext, SoundForgeService::class.java)
            ContextCompat.startForegroundService(appContext, serviceIntent)

            var svc: SoundForgeService? = null
            for (attempt in 0 until 30) {
                svc = SoundForgeService.activeInstance
                if (svc != null && DspEngineState.serviceRunning) break
                Thread.sleep(100)
            }
            assertNotNull("SoundForgeService.activeInstance should start cleanly from foreground activity", svc)
            assertTrue(DspEngineState.serviceRunning)

            // Apply PreEQ/PostEQ/MBC/Limiter config and start live internal Diagnostics AudioTrack session
            DspEngineState.updateFromMap(
                mapOf(
                    "globalMixMode" to false,
                    "preampDb" to -3.0,
                    "volumeBoostDb" to 4.0,
                    "preEqEnabled" to true,
                    "postEqEnabled" to true,
                    "mbcEnabled" to true,
                    "limiterEnabled" to true,
                    "preEqGains" to List(DspEngineState.PRE_EQ_BAND_COUNT) { if (it == 2) 5.0 else 0.0 },
                    "postEqGains" to List(DspEngineState.PRE_EQ_BAND_COUNT) { if (it == 14) -2.0 else 0.0 }
                )
            )
            svc!!.applyLiveUpdate()
            svc.startDiagnosticsSignal("pink", 1000f)

            var sessionAttached = false
            for (attempt in 0 until 25) {
                if (DspEngineState.testSignalActive &&
                    DspEngineState.testSignalSessionId > 0 &&
                    DspEngineState.activeSessions.any { it.sessionId == DspEngineState.testSignalSessionId }
                ) {
                    sessionAttached = true
                    break
                }
                Thread.sleep(100)
            }

            assertTrue("Diagnostics AudioTrack session should attach native DSP effect", sessionAttached)
            val diagSession = DspEngineState.activeSessions.first { it.sessionId == DspEngineState.testSignalSessionId }
            assertTrue("Expected DynamicsProcessing engine, got ${diagSession.engineType}", diagSession.engineType.startsWith("DynamicsProcessing"))
            assertTrue(diagSession.hasControl)
            assertTrue(diagSession.effectEnabled)
            assertFalse(diagSession.controlLost)

            svc.stopDiagnosticsSignal()
            val stopIntent = Intent(appContext, SoundForgeService::class.java).apply {
                action = SoundForgeService.ACTION_STOP_SERVICE
            }
            ContextCompat.startForegroundService(appContext, stopIntent)
            for (attempt in 0 until 20) {
                if (!DspEngineState.serviceRunning) break
                Thread.sleep(100)
            }
        }
    }

    @Test
    fun persistAndColdRestorePrefsRoundTrip_preservesTuningStateAcrossSimulatedColdStart() {
        val gains = MutableList(DspEngineState.PRE_EQ_BAND_COUNT) { idx ->
            if (idx == 0) 6.5 else if (idx == 23) 3.0 else 0.0
        }
        val post = MutableList(DspEngineState.PRE_EQ_BAND_COUNT) { idx ->
            if (idx == 12) -4.25 else 0.0
        }

        DspEngineState.updateFromMap(
            mapOf(
                "bypassed" to false,
                "preampDb" to -4.5,
                "volumeBoostDb" to 5.5,
                "balance" to -0.25,
                "preEqEnabled" to true,
                "channelSplitMode" to true,
                "preEqGains" to gains,
                "preEqGainsRight" to List(DspEngineState.PRE_EQ_BAND_COUNT) { 1.5 },
                "postEqEnabled" to true,
                "postEqGains" to post,
                "mbcEnabled" to true,
                "limiterEnabled" to true,
                "virtualizerEnabled" to true,
                "virtualizerStrength" to 650,
                "activePresetName" to "Cold Restore Check"
            )
        )
        DspEngineState.persistNativeSnapshot(appContext)

        // Simulate fresh process boot where in-memory fields start at factory flat defaults
        DspEngineState.resetForColdRestoreTest()
        assertEquals(0.0f, DspEngineState.preampDb, 0.01f)
        assertEquals("Manual", DspEngineState.activePresetName)

        DspEngineState.restoreFromPrefsIfCold(appContext)
        assertEquals(-4.5f, DspEngineState.preampDb, 0.01f)
        assertEquals(5.5f, DspEngineState.volumeBoostDb, 0.01f)
        assertEquals(-0.25f, DspEngineState.balance, 0.01f)
        assertTrue(DspEngineState.channelSplitMode)
        assertEquals(6.5f, DspEngineState.preEqGains[0], 0.01f)
        assertEquals(1.5f, DspEngineState.preEqGainsRight[0], 0.01f)
        assertTrue(DspEngineState.postEqEnabled)
        assertEquals(-4.25f, DspEngineState.postEqGains[12], 0.01f)
        assertTrue(DspEngineState.mbcEnabled)
        assertTrue(DspEngineState.limiterEnabled)
        assertTrue(DspEngineState.virtualizerEnabled)
        assertEquals(650, DspEngineState.virtualizerStrength)
        assertEquals("Cold Restore Check", DspEngineState.activePresetName)
    }

    @Test
    fun unavailableNativeEffectsTelemetry_reportsErrorWithoutActiveClaim() {
        DspEngineState.resetForColdRestoreTest()
        DspEngineState.hasDynamicsProcessing = false
        DspEngineState.hasEqualizer = false
        DspEngineState.serviceRunning = true
        DspEngineState.lastError = "No native DynamicsProcessing or Equalizer DSP effect available on this device."
        DspEngineState.activeSessions = emptyList()

        val map = DspEngineState.toTelemetryMap()
        assertEquals(false, map["hasDynamicsProcessing"])
        assertEquals(false, map["hasEqualizer"])
        assertEquals(false, map["dynamicsProcessingSupported"])
        assertTrue((map["activeSessions"] as List<*>).isEmpty())
        assertEquals(
            "No native DynamicsProcessing or Equalizer DSP effect available on this device.",
            map["lastError"]
        )
    }
}
