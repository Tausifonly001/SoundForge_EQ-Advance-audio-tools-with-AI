// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
package com.soundforge.eq.soundforge_mobile

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.CopyOnWriteArrayList
import kotlin.math.pow

data class SessionInfo(
    val sessionId: Int,
    val packageName: String,
    val engineType: String,
    val hasControl: Boolean = true,
    val effectEnabled: Boolean = true,
    val controlLost: Boolean = false
)

data class MbcBandConfig(
    val enabled: Boolean = true,
    val cutoffHz: Float = 220f,
    val thresholdDb: Float = -18f,
    val ratio: Float = 3f,
    val kneeDb: Float = 8f,
    val attackMs: Float = 12f,
    val releaseMs: Float = 200f,
    val noiseGateDb: Float = -90f,
    val expanderRatio: Float = 1f,
    val preGainDb: Float = 0f,
    val postGainDb: Float = 0f
)

data class QuickProfile(
    val name: String,
    val preampDb: Float,
    val volumeBoostDb: Float,
    val balance: Float,
    val preEqEnabled: Boolean,
    val preEqGains: FloatArray,
    val channelSplitMode: Boolean,
    val preEqGainsRight: FloatArray,
    val postEqEnabled: Boolean,
    val postEqGains: FloatArray,
    val mbcEnabled: Boolean,
    val limiterEnabled: Boolean
)

object DspEngineState {
    const val PRE_EQ_BAND_COUNT = 24
    const val PREFS_NAME = "soundforge_eq_prefs"
    const val KEY_QUICK_PROFILES = "quick_profiles_json"
    const val KEY_ACTIVE_CACHE = "active_native_cache_json"

    // 24 log-spaced upper cutoff frequencies from ~26 Hz to 20,000 Hz
    val DEFAULT_PRE_EQ_CUTOFFS: FloatArray = FloatArray(PRE_EQ_BAND_COUNT) { i ->
        val t = (i + 1).toDouble() / PRE_EQ_BAND_COUNT.toDouble()
        (20.0 * 1000.0.pow(t)).toFloat().coerceIn(24f, 20000f)
    }

    val MBC_CUTOFFS: FloatArray = floatArrayOf(220f, 3200f, 20000f)

    @Volatile var serviceRunning: Boolean = false
    @Volatile var bypassed: Boolean = false

    // P0 guardrail: default false (use valid per-app & self-playback sessions); session 0 is explicit legacy opt-in
    @Volatile var globalMixMode: Boolean = false

    @Volatile var preampDb: Float = 0.0f
    @Volatile var volumeBoostDb: Float = 0.0f
    @Volatile var balance: Float = 0.0f

    // Layer 1: PreEQ (Musical EQ + Bass Tuner + Equal-Loudness)
    @Volatile var preEqEnabled: Boolean = true
    @Volatile var channelSplitMode: Boolean = false
    @Volatile var preEqGains: FloatArray = FloatArray(PRE_EQ_BAND_COUNT) { 0.0f }
    @Volatile var preEqGainsRight: FloatArray = FloatArray(PRE_EQ_BAND_COUNT) { 0.0f }

    // Layer 2: PostEQ (Locked Headphone / AutoEQ Correction Curve)
    @Volatile var postEqEnabled: Boolean = false
    @Volatile var postEqGains: FloatArray = FloatArray(PRE_EQ_BAND_COUNT) { 0.0f }

    // Per-Band Multiband Compressor (3 Bands: Bass, Mids, Highs)
    @Volatile var mbcEnabled: Boolean = false
    @Volatile var mbcThresholdDb: Float = -18.0f
    @Volatile var mbcRatio: Float = 3.0f
    @Volatile var mbcKneeDb: Float = 8.0f
    @Volatile var mbcAttackMs: Float = 12.0f
    @Volatile var mbcReleaseMs: Float = 200.0f
    @Volatile var mbcPreGainDb: Float = 0.0f
    @Volatile var mbcPostGainDb: Float = 0.0f
    @Volatile var mbcBands: List<MbcBandConfig> = listOf(
        MbcBandConfig(cutoffHz = 220f),
        MbcBandConfig(cutoffHz = 3200f),
        MbcBandConfig(cutoffHz = 20000f)
    )

    // Safety Limiter (toggleable)
    @Volatile var limiterEnabled: Boolean = true
    @Volatile var limiterThresholdDb: Float = -1.0f
    @Volatile var limiterRatio: Float = 8.0f
    @Volatile var limiterAttackMs: Float = 4.0f
    @Volatile var limiterReleaseMs: Float = 180.0f
    @Volatile var limiterPostGainDb: Float = 0.0f

    // Hardware Spatial Virtualizer
    @Volatile var hasVirtualizer: Boolean = false
    @Volatile var virtualizerEnabled: Boolean = false
    @Volatile var virtualizerStrength: Int = 0 // 0 .. 1000

    // Queried platform capabilities
    @Volatile var hasDynamicsProcessing: Boolean = false
    @Volatile var hasEqualizer: Boolean = false
    @Volatile var hasLoudnessEnhancer: Boolean = false
    @Volatile var competingEffects: List<String> = emptyList()
    @Volatile var legacyBandCount: Int = 0
    @Volatile var legacyMinDb: Float = -15.0f
    @Volatile var legacyMaxDb: Float = 15.0f
    @Volatile var legacyCenterFreqsHz: List<Int> = emptyList()

    // Output route, Volume telemetry, App & Session diagnostics
    @Volatile var routeCategory: String = "speaker"
    @Volatile var routeLabel: String = "Phone Speaker"
    @Volatile var routeProductKey: String = ""
    @Volatile var musicVolumeRatio: Float = 1.0f
    @Volatile var activeAppPackage: String = ""
    @Volatile var knownAppPackages: List<String> = emptyList()
    @Volatile var activePlaybackCount: Int = 0
    @Volatile var lastError: String? = null
    @Volatile var activeSessions: List<SessionInfo> = emptyList()

    // Active preset & Quick-Tile/Notification cycler cache
    @Volatile var activePresetName: String = "Manual"
    @Volatile var nativeCycleSeq: Int = 0
    @Volatile var quickProfiles: List<QuickProfile> = emptyList()
    @Volatile private var hasInitializedInProcess: Boolean = false

    // Opt-in Visualizer FFT telemetry
    @Volatile var fftEnabled: Boolean = false
    @Volatile var fftPermissionGranted: Boolean = false

    // Diagnostics & Calibration test signal telemetry
    @Volatile var testSignalActive: Boolean = false
    @Volatile var testSignalMode: String = "off"
    @Volatile var testSignalFreqHz: Float = 1000.0f
    @Volatile var testSignalSessionId: Int = 0

    // Gaming Mode (Ultra-Low Audio Latency Optimization)
    @Volatile var gamingModeActive: Boolean = false
    // "low_latency_dsp" | "direct_passthrough"
    @Volatile var gamingModeProfile: String = "low_latency_dsp"
    // Target DynamicsProcessing preferredFrameDuration in ms (5f, 10f, or 20f)
    @Volatile var gamingPreferredFrameMs: Float = 10.0f
    @Volatile var gamingKeepEqEnabled: Boolean = true
    @Volatile var gamingKeepLimiterEnabled: Boolean = true
    @Volatile var gamingBypassPostEq: Boolean = true
    @Volatile var gamingBypassMbc: Boolean = true
    @Volatile var gamingBypassVirtualizer: Boolean = true
    @Volatile var gamingPauseVisualizer: Boolean = true

    // Saved pre-gaming studio flags so disabling Gaming Mode restores exact prior state
    @Volatile private var hasPreGamingBackup: Boolean = false
    @Volatile private var preGamingMbcEnabled: Boolean = false
    @Volatile private var preGamingPostEqEnabled: Boolean = false
    @Volatile private var preGamingVirtualizerEnabled: Boolean = false
    @Volatile private var preGamingFftEnabled: Boolean = false
    @Volatile private var preGamingPreEqEnabled: Boolean = true
    @Volatile private var preGamingLimiterEnabled: Boolean = true
    @Volatile private var preGamingBypassed: Boolean = false

    // Actual live readback from native DynamicsProcessing.config (never guessed!)
    @Volatile var activeDpVariant: String = "freq_resolution" // "freq_resolution" | "time_resolution" | "detached" | "legacy"
    @Volatile var activeDpFrameDurationMs: Float = 20.0f
    @Volatile var activeDpStagesSummary: String = "PreEQ+MBC+PostEQ+Lim"
    @Volatile var dspDetachedForGaming: Boolean = false
    @Volatile var gamingConfigSeq: Int = 0
    @Volatile var bluetoothConnectPermissionGranted: Boolean = false

    private val listeners = CopyOnWriteArrayList<() -> Unit>()
    private val fftListeners = CopyOnWriteArrayList<(List<Double>) -> Unit>()

    fun addListener(listener: () -> Unit) {
        listeners.addIfAbsent(listener)
    }

    fun removeListener(listener: () -> Unit) {
        listeners.remove(listener)
    }

    fun notifyChanged() {
        for (listener in listeners) {
            listener.invoke()
        }
    }

    fun addFftListener(listener: (List<Double>) -> Unit) {
        fftListeners.addIfAbsent(listener)
    }

    fun removeFftListener(listener: (List<Double>) -> Unit) {
        fftListeners.remove(listener)
    }

    fun emitFftBins(bins: List<Double>) {
        for (listener in fftListeners) {
            listener.invoke(bins)
        }
    }

    @Synchronized
    internal fun resetForColdRestoreTest() {
        hasInitializedInProcess = false
        bypassed = false
        globalMixMode = false
        preampDb = 0.0f
        volumeBoostDb = 0.0f
        balance = 0.0f
        preEqEnabled = true
        channelSplitMode = false
        preEqGains = FloatArray(PRE_EQ_BAND_COUNT) { 0.0f }
        preEqGainsRight = FloatArray(PRE_EQ_BAND_COUNT) { 0.0f }
        postEqEnabled = false
        postEqGains = FloatArray(PRE_EQ_BAND_COUNT) { 0.0f }
        mbcEnabled = false
        limiterEnabled = true
        virtualizerEnabled = false
        virtualizerStrength = 0
        activePresetName = "Manual"
        lastError = null
        activeSessions = emptyList()
        gamingModeActive = false
        gamingModeProfile = "low_latency_dsp"
        gamingPreferredFrameMs = 10.0f
        gamingKeepEqEnabled = true
        gamingKeepLimiterEnabled = true
        gamingBypassPostEq = true
        gamingBypassMbc = true
        gamingBypassVirtualizer = true
        gamingPauseVisualizer = true
        hasPreGamingBackup = false
        dspDetachedForGaming = false
        activeDpVariant = "freq_resolution"
        activeDpFrameDurationMs = 20.0f
        activeDpStagesSummary = "PreEQ+MBC+PostEQ+Lim"
    }

    private fun safeFloat(raw: Any?, min: Float, max: Float, fallback: Float): Float {
        val num = (raw as? Number)?.toFloat() ?: return fallback
        if (!num.isFinite()) return fallback
        return num.coerceIn(min, max)
    }

    private fun safeJsonFloat(obj: JSONObject, key: String, min: Float, max: Float, fallback: Float): Float {
        if (!obj.has(key)) return fallback
        val d = obj.optDouble(key, fallback.toDouble())
        if (!d.isFinite()) return fallback
        return d.toFloat().coerceIn(min, max)
    }

    private fun parseFloatArray(arr: JSONArray?): FloatArray {
        return FloatArray(PRE_EQ_BAND_COUNT) { idx ->
            val v = arr?.optDouble(idx, 0.0) ?: 0.0
            if (v.isFinite()) v.toFloat().coerceIn(-24f, 24f) else 0f
        }
    }

    @Synchronized
    fun updateQuickProfilesFromJson(json: String?) {
        if (json.isNullOrBlank()) return
        try {
            val arr = JSONArray(json)
            val parsed = mutableListOf<QuickProfile>()
            for (i in 0 until arr.length()) {
                val item = arr.optJSONObject(i) ?: continue
                val name = item.optString("name", "").trim()
                if (name.isEmpty()) continue
                parsed.add(
                    QuickProfile(
                        name = name,
                        preampDb = safeJsonFloat(item, "preampDb", -24f, 24f, 0f),
                        volumeBoostDb = safeJsonFloat(item, "volumeBoostDb", 0f, 20f, 0f),
                        balance = safeJsonFloat(item, "balance", -1f, 1f, 0f),
                        preEqEnabled = item.optBoolean("preEqEnabled", true),
                        preEqGains = parseFloatArray(item.optJSONArray("preEqGains")),
                        channelSplitMode = item.optBoolean("channelSplitMode", false),
                        preEqGainsRight = parseFloatArray(item.optJSONArray("preEqGainsRight")),
                        postEqEnabled = item.optBoolean("postEqEnabled", false),
                        postEqGains = parseFloatArray(item.optJSONArray("postEqGains")),
                        mbcEnabled = item.optBoolean("mbcEnabled", false),
                        limiterEnabled = item.optBoolean("limiterEnabled", true)
                    )
                )
            }
            quickProfiles = parsed
        } catch (_: Throwable) {
        }
    }

    @Synchronized
    fun persistNativeSnapshot(context: Context) {
        try {
            val obj = JSONObject().apply {
                put("bypassed", bypassed)
                put("globalMixMode", globalMixMode)
                put("preampDb", preampDb.toDouble())
                put("volumeBoostDb", volumeBoostDb.toDouble())
                put("balance", balance.toDouble())
                put("preEqEnabled", preEqEnabled)
                put("channelSplitMode", channelSplitMode)
                put("preEqGains", JSONArray(preEqGains.map { it.toDouble() }))
                put("preEqGainsRight", JSONArray(preEqGainsRight.map { it.toDouble() }))
                put("postEqEnabled", postEqEnabled)
                put("postEqGains", JSONArray(postEqGains.map { it.toDouble() }))
                put("mbcEnabled", mbcEnabled)
                put("limiterEnabled", limiterEnabled)
                put("virtualizerEnabled", virtualizerEnabled)
                put("virtualizerStrength", virtualizerStrength)
                put("activePresetName", activePresetName)
                put("gamingModeActive", gamingModeActive)
                put("gamingModeProfile", gamingModeProfile)
                put("gamingPreferredFrameMs", gamingPreferredFrameMs.toDouble())
                put("gamingKeepEqEnabled", gamingKeepEqEnabled)
                put("gamingKeepLimiterEnabled", gamingKeepLimiterEnabled)
                put("gamingBypassPostEq", gamingBypassPostEq)
                put("gamingBypassMbc", gamingBypassMbc)
                put("gamingBypassVirtualizer", gamingBypassVirtualizer)
                put("gamingPauseVisualizer", gamingPauseVisualizer)
                put("hasPreGamingBackup", hasPreGamingBackup)
                put("preGamingMbcEnabled", preGamingMbcEnabled)
                put("preGamingPostEqEnabled", preGamingPostEqEnabled)
                put("preGamingVirtualizerEnabled", preGamingVirtualizerEnabled)
                put("preGamingFftEnabled", preGamingFftEnabled)
                put("preGamingPreEqEnabled", preGamingPreEqEnabled)
                put("preGamingLimiterEnabled", preGamingLimiterEnabled)
                put("preGamingBypassed", preGamingBypassed)
            }
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_ACTIVE_CACHE, obj.toString())
                .apply()
        } catch (_: Throwable) {
        }
    }

    @Synchronized
    fun restoreFromPrefsIfCold(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (quickProfiles.isEmpty()) {
            updateQuickProfilesFromJson(prefs.getString(KEY_QUICK_PROFILES, null))
        }
        if (hasInitializedInProcess) return
        val cached = prefs.getString(KEY_ACTIVE_CACHE, null) ?: return
        try {
            val obj = JSONObject(cached)
            bypassed = obj.optBoolean("bypassed", false)
            globalMixMode = obj.optBoolean("globalMixMode", false)
            preampDb = safeJsonFloat(obj, "preampDb", -24f, 24f, preampDb)
            volumeBoostDb = safeJsonFloat(obj, "volumeBoostDb", 0f, 20f, volumeBoostDb)
            balance = safeJsonFloat(obj, "balance", -1f, 1f, balance)
            preEqEnabled = obj.optBoolean("preEqEnabled", preEqEnabled)
            channelSplitMode = obj.optBoolean("channelSplitMode", false)
            obj.optJSONArray("preEqGains")?.let { preEqGains = parseFloatArray(it) }
            obj.optJSONArray("preEqGainsRight")?.let { preEqGainsRight = parseFloatArray(it) }
            postEqEnabled = obj.optBoolean("postEqEnabled", false)
            obj.optJSONArray("postEqGains")?.let { postEqGains = parseFloatArray(it) }
            mbcEnabled = obj.optBoolean("mbcEnabled", mbcEnabled)
            limiterEnabled = obj.optBoolean("limiterEnabled", limiterEnabled)
            virtualizerEnabled = obj.optBoolean("virtualizerEnabled", false)
            virtualizerStrength = obj.optInt("virtualizerStrength", 0).coerceIn(0, 1000)
            val savedName = obj.optString("activePresetName", "Manual")
            if (savedName.isNotEmpty()) activePresetName = savedName
            gamingModeActive = obj.optBoolean("gamingModeActive", false)
            val prof = obj.optString("gamingModeProfile", "low_latency_dsp")
            gamingModeProfile = if (prof == "direct_passthrough") "direct_passthrough" else "low_latency_dsp"
            gamingPreferredFrameMs = safeJsonFloat(obj, "gamingPreferredFrameMs", 5f, 20f, 10f)
            gamingKeepEqEnabled = obj.optBoolean("gamingKeepEqEnabled", true)
            gamingKeepLimiterEnabled = obj.optBoolean("gamingKeepLimiterEnabled", true)
            gamingBypassPostEq = obj.optBoolean("gamingBypassPostEq", true)
            gamingBypassMbc = obj.optBoolean("gamingBypassMbc", true)
            gamingBypassVirtualizer = obj.optBoolean("gamingBypassVirtualizer", true)
            gamingPauseVisualizer = obj.optBoolean("gamingPauseVisualizer", true)
            hasPreGamingBackup = obj.optBoolean("hasPreGamingBackup", false)
            preGamingMbcEnabled = obj.optBoolean("preGamingMbcEnabled", false)
            preGamingPostEqEnabled = obj.optBoolean("preGamingPostEqEnabled", false)
            preGamingVirtualizerEnabled = obj.optBoolean("preGamingVirtualizerEnabled", false)
            preGamingFftEnabled = obj.optBoolean("preGamingFftEnabled", false)
            preGamingPreEqEnabled = obj.optBoolean("preGamingPreEqEnabled", true)
            preGamingLimiterEnabled = obj.optBoolean("preGamingLimiterEnabled", true)
            preGamingBypassed = obj.optBoolean("preGamingBypassed", false)
            dspDetachedForGaming = gamingModeActive && gamingModeProfile == "direct_passthrough"
            hasInitializedInProcess = true
        } catch (_: Throwable) {
        }
    }

    @Synchronized
    fun cycleNextQuickProfile(context: Context): String? {
        if (quickProfiles.isEmpty()) {
            updateQuickProfilesFromJson(
                context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).getString(KEY_QUICK_PROFILES, null)
            )
        }
        val list = quickProfiles
        if (list.isEmpty()) return null
        val curIdx = list.indexOfFirst { it.name.equals(activePresetName, ignoreCase = true) }
        val next = list[(curIdx + 1) % list.size]
        bypassed = false
        preampDb = next.preampDb
        volumeBoostDb = next.volumeBoostDb
        balance = next.balance
        preEqEnabled = next.preEqEnabled
        preEqGains = next.preEqGains.copyOf()
        channelSplitMode = next.channelSplitMode
        preEqGainsRight = next.preEqGainsRight.copyOf()
        postEqEnabled = next.postEqEnabled
        postEqGains = next.postEqGains.copyOf()
        mbcEnabled = next.mbcEnabled
        limiterEnabled = next.limiterEnabled
        activePresetName = next.name
        nativeCycleSeq++
        hasInitializedInProcess = true
        persistNativeSnapshot(context)
        notifyChanged()
        return next.name
    }

    @Synchronized
    fun updateFromMap(map: Map<String, Any?>) {
        hasInitializedInProcess = true
        (map["bypassed"] as? Boolean)?.let { bypassed = it }
        (map["globalMixMode"] as? Boolean)?.let { globalMixMode = it }
        if ("preampDb" in map) preampDb = safeFloat(map["preampDb"], -24f, 24f, preampDb)
        if ("volumeBoostDb" in map) volumeBoostDb = safeFloat(map["volumeBoostDb"], 0f, 20f, volumeBoostDb)
        if ("balance" in map) balance = safeFloat(map["balance"], -1f, 1f, balance)
        (map["preEqEnabled"] as? Boolean)?.let { preEqEnabled = it }
        (map["channelSplitMode"] as? Boolean)?.let { channelSplitMode = it }
        (map["postEqEnabled"] as? Boolean)?.let { postEqEnabled = it }
        (map["fftEnabled"] as? Boolean)?.let { fftEnabled = it }
        (map["activePresetName"] as? String)?.let {
            if (it.isNotBlank()) activePresetName = it
        }

        (map["preEqGains"] as? List<*>)?.let { list ->
            preEqGains = FloatArray(PRE_EQ_BAND_COUNT) { idx ->
                safeFloat(list.getOrNull(idx), -24f, 24f, 0f)
            }
        }
        (map["preEqGainsRight"] as? List<*>)?.let { list ->
            preEqGainsRight = FloatArray(PRE_EQ_BAND_COUNT) { idx ->
                safeFloat(list.getOrNull(idx), -24f, 24f, 0f)
            }
        }
        (map["postEqGains"] as? List<*>)?.let { list ->
            postEqGains = FloatArray(PRE_EQ_BAND_COUNT) { idx ->
                safeFloat(list.getOrNull(idx), -24f, 24f, 0f)
            }
        }

        (map["mbcEnabled"] as? Boolean)?.let { mbcEnabled = it }
        if ("mbcThresholdDb" in map) mbcThresholdDb = safeFloat(map["mbcThresholdDb"], -60f, 0f, mbcThresholdDb)
        if ("mbcRatio" in map) mbcRatio = safeFloat(map["mbcRatio"], 1f, 20f, mbcRatio)
        if ("mbcKneeDb" in map) mbcKneeDb = safeFloat(map["mbcKneeDb"], 0f, 40f, mbcKneeDb)
        if ("mbcAttackMs" in map) mbcAttackMs = safeFloat(map["mbcAttackMs"], 1f, 500f, mbcAttackMs)
        if ("mbcReleaseMs" in map) mbcReleaseMs = safeFloat(map["mbcReleaseMs"], 20f, 1000f, mbcReleaseMs)
        if ("mbcPreGainDb" in map) mbcPreGainDb = safeFloat(map["mbcPreGainDb"], -24f, 24f, mbcPreGainDb)
        if ("mbcPostGainDb" in map) mbcPostGainDb = safeFloat(map["mbcPostGainDb"], -24f, 24f, mbcPostGainDb)

        (map["mbcBands"] as? List<*>)?.let { rawList ->
            val parsedBands = mutableListOf<MbcBandConfig>()
            for (i in 0 until 3) {
                val item = rawList.getOrNull(i) as? Map<*, *>
                val defCutoff = MBC_CUTOFFS[i]
                if (item == null) {
                    parsedBands.add(MbcBandConfig(cutoffHz = defCutoff))
                } else {
                    val minCut = when (i) {
                        0 -> 60f
                        1 -> (parsedBands.getOrNull(0)?.cutoffHz ?: 220f) + 200f
                        else -> 20000f
                    }
                    val maxCut = when (i) {
                        0 -> 1000f
                        1 -> 12000f
                        else -> 20000f
                    }
                    parsedBands.add(
                        MbcBandConfig(
                            enabled = (item["enabled"] as? Boolean) ?: true,
                            cutoffHz = safeFloat(item["cutoffHz"], minCut, maxCut, defCutoff),
                            thresholdDb = safeFloat(item["thresholdDb"], -60f, 0f, mbcThresholdDb),
                            ratio = safeFloat(item["ratio"], 1f, 20f, mbcRatio),
                            kneeDb = safeFloat(item["kneeDb"], 0f, 40f, mbcKneeDb),
                            attackMs = safeFloat(item["attackMs"], 1f, 500f, mbcAttackMs),
                            releaseMs = safeFloat(item["releaseMs"], 20f, 1000f, mbcReleaseMs),
                            noiseGateDb = safeFloat(item["noiseGateDb"], -90f, -10f, -90f),
                            expanderRatio = safeFloat(item["expanderRatio"], 1f, 4f, 1f),
                            preGainDb = safeFloat(item["preGainDb"], -24f, 24f, mbcPreGainDb),
                            postGainDb = safeFloat(item["postGainDb"], -24f, 24f, mbcPostGainDb)
                        )
                    )
                }
            }
            mbcBands = parsedBands
        } ?: run {
            mbcBands = listOf(
                MbcBandConfig(
                    cutoffHz = MBC_CUTOFFS[0],
                    thresholdDb = mbcThresholdDb,
                    ratio = mbcRatio,
                    kneeDb = mbcKneeDb,
                    attackMs = mbcAttackMs,
                    releaseMs = mbcReleaseMs,
                    preGainDb = mbcPreGainDb,
                    postGainDb = mbcPostGainDb
                ),
                MbcBandConfig(
                    cutoffHz = MBC_CUTOFFS[1],
                    thresholdDb = mbcThresholdDb,
                    ratio = mbcRatio,
                    kneeDb = mbcKneeDb,
                    attackMs = mbcAttackMs,
                    releaseMs = mbcReleaseMs,
                    preGainDb = mbcPreGainDb,
                    postGainDb = mbcPostGainDb
                ),
                MbcBandConfig(
                    cutoffHz = MBC_CUTOFFS[2],
                    thresholdDb = mbcThresholdDb,
                    ratio = mbcRatio,
                    kneeDb = mbcKneeDb,
                    attackMs = mbcAttackMs,
                    releaseMs = mbcReleaseMs,
                    preGainDb = mbcPreGainDb,
                    postGainDb = mbcPostGainDb
                )
            )
        }

        (map["limiterEnabled"] as? Boolean)?.let { limiterEnabled = it }
        if ("limiterThresholdDb" in map) limiterThresholdDb = safeFloat(map["limiterThresholdDb"], -24f, 0f, limiterThresholdDb)
        if ("limiterRatio" in map) limiterRatio = safeFloat(map["limiterRatio"], 1f, 20f, limiterRatio)
        if ("limiterAttackMs" in map) limiterAttackMs = safeFloat(map["limiterAttackMs"], 0.5f, 100f, limiterAttackMs)
        if ("limiterReleaseMs" in map) limiterReleaseMs = safeFloat(map["limiterReleaseMs"], 10f, 500f, limiterReleaseMs)
        if ("limiterPostGainDb" in map) limiterPostGainDb = safeFloat(map["limiterPostGainDb"], -12f, 12f, limiterPostGainDb)

        (map["virtualizerEnabled"] as? Boolean)?.let { virtualizerEnabled = it }
        if ("virtualizerStrength" in map) {
            virtualizerStrength = (map["virtualizerStrength"] as? Number)?.toInt()?.coerceIn(0, 1000) ?: virtualizerStrength
        }

        // Optional Gaming Mode configuration fields (never overwrite when absent from standard EQ updates)
        if ("gamingModeActive" in map || "gamingModeProfile" in map || "gamingPreferredFrameMs" in map) {
            applyGamingConfigMap(map)
        } else if (gamingModeActive) {
            // Keep preGaming backup untouched, only prevent accidental re-enable of bypassed stages
            applyGamingStageOverrides()
        }
    }

    @Synchronized
    fun applyGamingConfigMap(map: Map<String, Any?>) {
        val prevActive = gamingModeActive
        val prevProfile = gamingModeProfile
        val prevFrame = gamingPreferredFrameMs
        val prevEq = gamingKeepEqEnabled
        val prevLim = gamingKeepLimiterEnabled
        val prevBypassPost = gamingBypassPostEq
        val prevBypassMbc = gamingBypassMbc
        val prevBypassVirt = gamingBypassVirtualizer
        val prevPauseVis = gamingPauseVisualizer

        (map["gamingModeProfile"] as? String)?.let {
            gamingModeProfile = if (it == "direct_passthrough") "direct_passthrough" else "low_latency_dsp"
        }
        if ("gamingPreferredFrameMs" in map) {
            gamingPreferredFrameMs = safeFloat(map["gamingPreferredFrameMs"], 5f, 20f, gamingPreferredFrameMs)
        }
        (map["gamingKeepEqEnabled"] as? Boolean)?.let { gamingKeepEqEnabled = it }
        (map["gamingKeepLimiterEnabled"] as? Boolean)?.let { gamingKeepLimiterEnabled = it }
        (map["gamingBypassPostEq"] as? Boolean)?.let { gamingBypassPostEq = it }
        (map["gamingBypassMbc"] as? Boolean)?.let { gamingBypassMbc = it }
        (map["gamingBypassVirtualizer"] as? Boolean)?.let { gamingBypassVirtualizer = it }
        (map["gamingPauseVisualizer"] as? Boolean)?.let { gamingPauseVisualizer = it }

        val targetActive = (map["gamingModeActive"] as? Boolean) ?: gamingModeActive
        if (targetActive && !prevActive) {
            // Backup current studio stage flags once before entering Gaming Mode
            if (!hasPreGamingBackup) {
                preGamingMbcEnabled = mbcEnabled
                preGamingPostEqEnabled = postEqEnabled
                preGamingVirtualizerEnabled = virtualizerEnabled
                preGamingFftEnabled = fftEnabled
                preGamingPreEqEnabled = preEqEnabled
                preGamingLimiterEnabled = limiterEnabled
                preGamingBypassed = bypassed
                hasPreGamingBackup = true
            }
            gamingModeActive = true
            applyGamingStageOverrides()
        } else if (!targetActive && prevActive) {
            gamingModeActive = false
            dspDetachedForGaming = false
            if (hasPreGamingBackup) {
                mbcEnabled = preGamingMbcEnabled
                postEqEnabled = preGamingPostEqEnabled
                virtualizerEnabled = preGamingVirtualizerEnabled
                fftEnabled = preGamingFftEnabled
                preEqEnabled = preGamingPreEqEnabled
                limiterEnabled = preGamingLimiterEnabled
                bypassed = preGamingBypassed
                hasPreGamingBackup = false
            }
        } else if (targetActive) {
            // Already active — re-apply stage overrides if toggles changed
            gamingModeActive = true
            applyGamingStageOverrides()
        }

        val topologyChanged = prevActive != gamingModeActive ||
            prevProfile != gamingModeProfile ||
            prevFrame != gamingPreferredFrameMs ||
            prevEq != gamingKeepEqEnabled ||
            prevLim != gamingKeepLimiterEnabled ||
            prevBypassPost != gamingBypassPostEq ||
            prevBypassMbc != gamingBypassMbc ||
            prevBypassVirt != gamingBypassVirtualizer ||
            prevPauseVis != gamingPauseVisualizer

        if (topologyChanged) {
            gamingConfigSeq++
        }
        dspDetachedForGaming = gamingModeActive && gamingModeProfile == "direct_passthrough"
    }

    private fun applyGamingStageOverrides() {
        if (gamingModeProfile == "direct_passthrough") {
            dspDetachedForGaming = true
            return
        }
        dspDetachedForGaming = false
        bypassed = false
        preEqEnabled = gamingKeepEqEnabled && preGamingPreEqEnabled
        limiterEnabled = gamingKeepLimiterEnabled && preGamingLimiterEnabled
        if (gamingBypassMbc) mbcEnabled = false
        if (gamingBypassPostEq) postEqEnabled = false
        if (gamingBypassVirtualizer) virtualizerEnabled = false
        if (gamingPauseVisualizer) fftEnabled = false
    }

    fun toTelemetryMap(): Map<String, Any?> {
        return mapOf(
            "serviceRunning" to serviceRunning,
            "bypassed" to bypassed,
            "preEqEnabled" to preEqEnabled,
            "mbcEnabled" to mbcEnabled,
            "limiterEnabled" to limiterEnabled,
            "virtualizerEnabled" to virtualizerEnabled,
            "globalMixMode" to globalMixMode,
            "activePlaybackCount" to activePlaybackCount,
            "lastError" to lastError,
            "apiLevel" to android.os.Build.VERSION.SDK_INT,
            "dynamicsProcessingSupported" to (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.P && hasDynamicsProcessing),
            "hasDynamicsProcessing" to hasDynamicsProcessing,
            "hasEqualizer" to hasEqualizer,
            "hasLoudnessEnhancer" to hasLoudnessEnhancer,
            "hasVirtualizer" to hasVirtualizer,
            "competingEffects" to competingEffects,
            "legacyBandCount" to legacyBandCount,
            "legacyMinDb" to legacyMinDb,
            "legacyMaxDb" to legacyMaxDb,
            "legacyCenterFreqsHz" to legacyCenterFreqsHz,
            "routeCategory" to routeCategory,
            "routeLabel" to routeLabel,
            "routeProductKey" to routeProductKey,
            "musicVolumeRatio" to musicVolumeRatio,
            "activeAppPackage" to activeAppPackage,
            "knownAppPackages" to knownAppPackages,
            "activePresetName" to activePresetName,
            "nativeCycleSeq" to nativeCycleSeq,
            "channelSplitMode" to channelSplitMode,
            "postEqEnabled" to postEqEnabled,
            "fftEnabled" to fftEnabled,
            "fftPermissionGranted" to fftPermissionGranted,
            "testSignalActive" to testSignalActive,
            "testSignalMode" to testSignalMode,
            "testSignalFreqHz" to testSignalFreqHz,
            "testSignalSessionId" to testSignalSessionId,
            "gamingModeActive" to gamingModeActive,
            "gamingModeProfile" to gamingModeProfile,
            "gamingPreferredFrameMs" to gamingPreferredFrameMs.toDouble(),
            "gamingKeepEqEnabled" to gamingKeepEqEnabled,
            "gamingKeepLimiterEnabled" to gamingKeepLimiterEnabled,
            "gamingBypassPostEq" to gamingBypassPostEq,
            "gamingBypassMbc" to gamingBypassMbc,
            "gamingBypassVirtualizer" to gamingBypassVirtualizer,
            "gamingPauseVisualizer" to gamingPauseVisualizer,
            "activeDpVariant" to activeDpVariant,
            "activeDpFrameDurationMs" to activeDpFrameDurationMs.toDouble(),
            "activeDpStagesSummary" to activeDpStagesSummary,
            "dspDetachedForGaming" to dspDetachedForGaming,
            "bluetoothConnectPermissionGranted" to bluetoothConnectPermissionGranted,
            "anyControlLost" to activeSessions.any { it.controlLost },
            "activeSessions" to activeSessions.map {
                mapOf(
                    "sessionId" to it.sessionId,
                    "packageName" to it.packageName,
                    "engineType" to it.engineType,
                    "hasControl" to it.hasControl,
                    "effectEnabled" to it.effectEnabled,
                    "controlLost" to it.controlLost
                )
            }
        )
    }
}
