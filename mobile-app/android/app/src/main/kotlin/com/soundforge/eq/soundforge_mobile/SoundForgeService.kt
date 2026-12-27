// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
package com.soundforge.eq.soundforge_mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.media.AudioPlaybackConfiguration
import android.media.audiofx.AudioEffect
import android.media.audiofx.DynamicsProcessing
import android.media.audiofx.Equalizer
import android.media.audiofx.LoudnessEnhancer
import android.media.audiofx.Virtualizer
import android.media.audiofx.Visualizer
import android.os.Build
import android.os.IBinder
import androidx.annotation.RequiresApi
import java.util.concurrent.ConcurrentHashMap
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.log10
import kotlin.math.pow
import kotlin.math.roundToInt

class SoundForgeService : Service() {

    companion object {
        const val CHANNEL_ID = "soundforge_dsp_channel"
        const val NOTIFICATION_ID = 4041
        const val ACTION_TOGGLE_BYPASS = "com.soundforge.eq.ACTION_TOGGLE_BYPASS"
        const val ACTION_CYCLE_PRESET = "com.soundforge.eq.ACTION_CYCLE_PRESET"
        const val ACTION_TOGGLE_GAMING_MODE = "com.soundforge.eq.ACTION_TOGGLE_GAMING_MODE"
        const val ACTION_STOP_SERVICE = "com.soundforge.eq.ACTION_STOP_SERVICE"
        private const val EFFECT_PRIORITY = Int.MAX_VALUE / 2

        @Volatile
        var activeInstance: SoundForgeService? = null

        @RequiresApi(Build.VERSION_CODES.P)
        data class DynamicsConfigSpec(
            val config: DynamicsProcessing.Config,
            val variant: Int,
            val preferredFrameMs: Float,
            val preEqInUse: Boolean,
            val mbcInUse: Boolean,
            val postEqInUse: Boolean,
            val limiterInUse: Boolean,
            val stagesSummary: String
        )

        /**
         * Builds the live DynamicsProcessing.Config for either normal Studio Mode
         * (VARIANT_FAVOR_FREQUENCY_RESOLUTION @ 20 ms, all 4 stages ready) or
         * Gaming Mode Low-Latency DSP (VARIANT_FAVOR_TIME_RESOLUTION @ 10/5 ms,
         * unnecessary stages omitted so Android skips allocating/running them).
         */
        @RequiresApi(Build.VERSION_CODES.P)
        fun buildDynamicsConfigForCurrentMode(
            channels: Int,
            overrideVariant: Int? = null,
            overrideFrameMs: Float? = null
        ): DynamicsConfigSpec {
            val isGamingLowLat = DspEngineState.gamingModeActive &&
                DspEngineState.gamingModeProfile == "low_latency_dsp"
            val variant = overrideVariant ?: if (isGamingLowLat) {
                DynamicsProcessing.VARIANT_FAVOR_TIME_RESOLUTION
            } else {
                DynamicsProcessing.VARIANT_FAVOR_FREQUENCY_RESOLUTION
            }
            val frameMs = overrideFrameMs ?: if (isGamingLowLat) {
                DspEngineState.gamingPreferredFrameMs.coerceIn(5.0f, 20.0f)
            } else {
                20.0f
            }
            val preEqInUse = if (isGamingLowLat) DspEngineState.gamingKeepEqEnabled else true
            val mbcInUse = if (isGamingLowLat) !DspEngineState.gamingBypassMbc else true
            val postEqInUse = if (isGamingLowLat) !DspEngineState.gamingBypassPostEq else true
            val limiterInUse = if (isGamingLowLat) DspEngineState.gamingKeepLimiterEnabled else true

            val cfg = DynamicsProcessing.Config.Builder(
                variant,
                channels,
                preEqInUse,
                if (preEqInUse) DspEngineState.DEFAULT_PRE_EQ_CUTOFFS.size else 0,
                mbcInUse,
                if (mbcInUse) DspEngineState.MBC_CUTOFFS.size else 0,
                postEqInUse,
                if (postEqInUse) DspEngineState.DEFAULT_PRE_EQ_CUTOFFS.size else 0,
                limiterInUse
            )
                .setPreferredFrameDuration(frameMs)
                .build()

            val parts = buildList {
                if (preEqInUse) add("PreEQ")
                if (mbcInUse) add("MBC")
                if (postEqInUse) add("PostEQ")
                if (limiterInUse) add("Lim")
            }
            val summary = if (parts.isEmpty()) "Gain Only" else parts.joinToString("+")
            return DynamicsConfigSpec(
                config = cfg,
                variant = variant,
                preferredFrameMs = frameMs,
                preEqInUse = preEqInUse,
                mbcInUse = mbcInUse,
                postEqInUse = postEqInUse,
                limiterInUse = limiterInUse,
                stagesSummary = summary
            )
        }

        fun queryDeviceCapabilities() {
            try {
                val descriptors = AudioEffect.queryEffects() ?: emptyArray()
                var dpFound = false
                var eqFound = false
                var loudnessFound = false
                var virtFound = false
                val competing = mutableListOf<String>()

                for (d in descriptors) {
                    when (d.type) {
                        AudioEffect.EFFECT_TYPE_DYNAMICS_PROCESSING -> dpFound = true
                        AudioEffect.EFFECT_TYPE_EQUALIZER -> eqFound = true
                        AudioEffect.EFFECT_TYPE_LOUDNESS_ENHANCER -> loudnessFound = true
                        AudioEffect.EFFECT_TYPE_VIRTUALIZER -> virtFound = true
                        else -> {
                            val name = "${d.name} (${d.implementor})".trim()
                            if (name.contains("Dolby", ignoreCase = true) ||
                                name.contains("DAP", ignoreCase = true) ||
                                name.contains("MiSound", ignoreCase = true) ||
                                name.contains("Dirac", ignoreCase = true) ||
                                name.contains("Equalizer", ignoreCase = true)
                            ) {
                                if (!competing.contains(name)) competing.add(name)
                            }
                        }
                    }
                }
                DspEngineState.hasDynamicsProcessing = dpFound
                DspEngineState.hasEqualizer = eqFound
                DspEngineState.hasLoudnessEnhancer = loudnessFound
                DspEngineState.hasVirtualizer = virtFound
                DspEngineState.competingEffects = competing
            } catch (_: Throwable) {
            }
        }

        fun resolveMusicVolume(audioManager: AudioManager?) {
            if (audioManager == null) return
            try {
                val cur = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
                val max = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
                DspEngineState.musicVolumeRatio = (cur.toFloat() / max.toFloat()).coerceIn(0f, 1f)
            } catch (_: Throwable) {
            }
        }

        fun resolveCurrentOutputRoute(audioManager: AudioManager?) {
            if (audioManager == null) return
            try {
                val outputs = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
                var chosen: AudioDeviceInfo? = null
                var bestRank = -1

                for (dev in outputs) {
                    val rank = when (dev.type) {
                        AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
                        AudioDeviceInfo.TYPE_BLE_HEADSET,
                        AudioDeviceInfo.TYPE_BLE_SPEAKER -> 5
                        AudioDeviceInfo.TYPE_USB_HEADSET,
                        AudioDeviceInfo.TYPE_USB_DEVICE,
                        AudioDeviceInfo.TYPE_USB_ACCESSORY -> 4
                        AudioDeviceInfo.TYPE_WIRED_HEADSET,
                        AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> 3
                        AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> 2
                        AudioDeviceInfo.TYPE_BUILTIN_EARPIECE,
                        AudioDeviceInfo.TYPE_BUILTIN_SPEAKER_SAFE -> 1
                        else -> 0
                    }
                    if (rank > bestRank) {
                        bestRank = rank
                        chosen = dev
                    }
                }

                if (chosen == null) {
                    DspEngineState.routeCategory = "other"
                    DspEngineState.routeLabel = "Default Audio Output"
                    DspEngineState.routeProductKey = ""
                    return
                }

                val category = when (chosen.type) {
                    AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
                    AudioDeviceInfo.TYPE_BLE_HEADSET,
                    AudioDeviceInfo.TYPE_BLE_SPEAKER,
                    AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> "bluetooth"
                    AudioDeviceInfo.TYPE_USB_HEADSET,
                    AudioDeviceInfo.TYPE_USB_DEVICE,
                    AudioDeviceInfo.TYPE_USB_ACCESSORY -> "usb"
                    AudioDeviceInfo.TYPE_WIRED_HEADSET,
                    AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "wired"
                    AudioDeviceInfo.TYPE_BUILTIN_SPEAKER,
                    AudioDeviceInfo.TYPE_BUILTIN_SPEAKER_SAFE,
                    AudioDeviceInfo.TYPE_BUILTIN_EARPIECE -> "speaker"
                    else -> "other"
                }

                // Use safe non-identifying category + public product name without hardware MAC addresses
                val baseName = when (category) {
                    "bluetooth" -> "Bluetooth Audio"
                    "usb" -> "USB Audio / DAC"
                    "wired" -> "Wired Headset"
                    "speaker" -> "Phone Speaker"
                    else -> "Audio Output"
                }
                val productName = chosen.productName?.toString()?.trim()?.replace(Regex("\\s+"), " ")
                val hasCustomProduct = !productName.isNullOrEmpty() &&
                    !productName.equals(Build.MODEL, ignoreCase = true) &&
                    category != "speaker"
                val label = if (hasCustomProduct) "$baseName ($productName)" else baseName
                DspEngineState.routeCategory = category
                DspEngineState.routeLabel = label
                DspEngineState.routeProductKey = if (hasCustomProduct) productName!! else ""
            } catch (_: Throwable) {
            }
        }
    }

    private interface SessionEffect {
        val packageName: String
        val engineType: String
        val hasControl: Boolean
        val effectEnabled: Boolean
        val controlLost: Boolean
        fun applyState()
        fun release()
    }

    @RequiresApi(Build.VERSION_CODES.P)
    private class DynamicsEffectHolder(
        sessionId: Int,
        override val packageName: String,
        private val onOwnershipChanged: () -> Unit
    ) : SessionEffect {
        private val dp: DynamicsProcessing
        private val channelCount: Int
        private val configSpec: DynamicsConfigSpec
        private val skipVirtualizer = DspEngineState.gamingModeActive && DspEngineState.gamingBypassVirtualizer
        private val virtualizer: Virtualizer? = try {
            if (!skipVirtualizer && DspEngineState.hasVirtualizer) Virtualizer(EFFECT_PRIORITY, sessionId) else null
        } catch (_: Throwable) {
            null
        }
        override val engineType: String

        @Volatile override var hasControl: Boolean = true
        @Volatile override var effectEnabled: Boolean = true
        @Volatile override var controlLost: Boolean = false

        private var lastEnabled: Boolean? = null
        private var lastLeftGain: Float = Float.NaN
        private var lastRightGain: Float = Float.NaN
        private var lastPreEqEnabled: Boolean? = null
        private var lastChannelSplitMode: Boolean? = null
        private var lastPreEqGains: FloatArray? = null
        private var lastPreEqGainsRight: FloatArray? = null
        private var lastPostEqEnabled: Boolean? = null
        private var lastPostEqGains: FloatArray? = null
        private var lastMbcSignature: String? = null
        private var lastLimiterSignature: String? = null
        private var lastVirtEnabled: Boolean? = null
        private var lastVirtStrength: Int = -1
        private var released = false

        init {
            val isGamingLowLat = DspEngineState.gamingModeActive &&
                DspEngineState.gamingModeProfile == "low_latency_dsp"
            val candidateVariants = if (isGamingLowLat) {
                listOf(
                    DynamicsProcessing.VARIANT_FAVOR_TIME_RESOLUTION,
                    DynamicsProcessing.VARIANT_FAVOR_FREQUENCY_RESOLUTION
                )
            } else {
                listOf(DynamicsProcessing.VARIANT_FAVOR_FREQUENCY_RESOLUTION)
            }
            val candidateFrames = if (isGamingLowLat) {
                listOf(DspEngineState.gamingPreferredFrameMs.coerceIn(5.0f, 20.0f), 10.0f, 20.0f).distinct()
            } else {
                listOf(20.0f)
            }

            var created: DynamicsProcessing? = null
            var chosenChannels = 2
            var chosenSpec: DynamicsConfigSpec? = null
            var lastInitError: Throwable? = null

            outer@ for (ch in listOf(2, 1)) {
                for (variant in candidateVariants) {
                    for (frameMs in candidateFrames) {
                        try {
                            val spec = buildDynamicsConfigForCurrentMode(ch, variant, frameMs)
                            val inst = DynamicsProcessing(EFFECT_PRIORITY, sessionId, spec.config)
                            created = inst
                            chosenChannels = ch
                            chosenSpec = spec
                            break@outer
                        } catch (t: Throwable) {
                            lastInitError = t
                        }
                    }
                }
            }
            if (created == null || chosenSpec == null) {
                throw lastInitError ?: IllegalStateException("Unable to construct DynamicsProcessing")
            }

            dp = created
            channelCount = chosenChannels
            configSpec = chosenSpec

            // Read back REAL active config from the live native DynamicsProcessing instance
            val readBack = try { dp.config } catch (_: Throwable) { null }
            val actualVariant = readBack?.variant ?: configSpec.variant
            val actualFrameMs = readBack?.preferredFrameDuration ?: configSpec.preferredFrameMs
            val variantTag = if (actualVariant == DynamicsProcessing.VARIANT_FAVOR_TIME_RESOLUTION) {
                "time_resolution"
            } else {
                "freq_resolution"
            }
            val variantShort = if (variantTag == "time_resolution") "Time-Res" else "Freq-Res"

            DspEngineState.activeDpVariant = variantTag
            DspEngineState.activeDpFrameDurationMs = actualFrameMs
            DspEngineState.activeDpStagesSummary = configSpec.stagesSummary
            engineType = "DynamicsProcessing ($variantShort @ ${actualFrameMs.roundToInt()}ms • ${configSpec.stagesSummary})"

            hasControl = try { dp.hasControl() } catch (_: Throwable) { true }
            controlLost = !hasControl

            dp.setControlStatusListener { _, controlGranted ->
                hasControl = controlGranted
                controlLost = !controlGranted
                if (!controlGranted) {
                    DspEngineState.lastError = "Effect control lost on $packageName (another EQ or vendor effect took ownership)."
                } else {
                    DspEngineState.lastError = null
                }
                onOwnershipChanged()
            }

            dp.setEnableStatusListener { _, enabled ->
                effectEnabled = enabled
                onOwnershipChanged()
            }

            applyState()
        }

        @Synchronized
        override fun applyState() {
            if (released) return
            val currentlyHasControl = try { dp.hasControl() } catch (_: Throwable) { false }
            hasControl = currentlyHasControl
            controlLost = !currentlyHasControl
            if (!currentlyHasControl) {
                return
            }

            val active = !DspEngineState.bypassed
            if (lastEnabled != active) {
                dp.enabled = active
                lastEnabled = active
                effectEnabled = active
            }

            val combinedInput = DspEngineState.preampDb + DspEngineState.volumeBoostDb
            val clampedInput = combinedInput.coerceIn(-24.0f, 24.0f)
            val overflowBoost = (combinedInput - clampedInput).coerceIn(0.0f, 12.0f)

            val bal = DspEngineState.balance
            val leftAtten = if (bal > 0f) -24f * bal else 0f
            val rightAtten = if (bal < 0f) -24f * abs(bal) else 0f
            val nextLeft = (clampedInput + leftAtten).coerceIn(-24.0f, 24.0f)
            val nextRight = (clampedInput + rightAtten).coerceIn(-24.0f, 24.0f)

            if (channelCount >= 2) {
                if (nextLeft != lastLeftGain) {
                    dp.setInputGainbyChannel(0, nextLeft)
                    lastLeftGain = nextLeft
                }
                if (nextRight != lastRightGain) {
                    dp.setInputGainbyChannel(1, nextRight)
                    lastRightGain = nextRight
                }
            } else if (clampedInput != lastLeftGain) {
                dp.setInputGainAllChannelsTo(clampedInput)
                lastLeftGain = clampedInput
            }

            val gainsL = DspEngineState.preEqGains
            val gainsR = DspEngineState.preEqGainsRight
            val eqEn = DspEngineState.preEqEnabled && configSpec.preEqInUse
            val split = channelCount >= 2 && DspEngineState.channelSplitMode
            val eqChanged = configSpec.preEqInUse && (
                lastPreEqEnabled != eqEn ||
                    lastChannelSplitMode != split ||
                    lastPreEqGains == null ||
                    !lastPreEqGains!!.contentEquals(gainsL) ||
                    (split && (lastPreEqGainsRight == null || !lastPreEqGainsRight!!.contentEquals(gainsR)))
                )

            if (eqChanged) {
                val preEqL = DynamicsProcessing.Eq(true, eqEn, DspEngineState.DEFAULT_PRE_EQ_CUTOFFS.size)
                for (i in DspEngineState.DEFAULT_PRE_EQ_CUTOFFS.indices) {
                    preEqL.setBand(
                        i,
                        DynamicsProcessing.EqBand(true, DspEngineState.DEFAULT_PRE_EQ_CUTOFFS[i], gainsL[i])
                    )
                }
                if (split) {
                    val preEqR = DynamicsProcessing.Eq(true, eqEn, DspEngineState.DEFAULT_PRE_EQ_CUTOFFS.size)
                    for (i in DspEngineState.DEFAULT_PRE_EQ_CUTOFFS.indices) {
                        preEqR.setBand(
                            i,
                            DynamicsProcessing.EqBand(true, DspEngineState.DEFAULT_PRE_EQ_CUTOFFS[i], gainsR[i])
                        )
                    }
                    dp.setPreEqByChannelIndex(0, preEqL)
                    dp.setPreEqByChannelIndex(1, preEqR)
                } else {
                    dp.setPreEqAllChannelsTo(preEqL)
                }
                lastPreEqEnabled = eqEn
                lastChannelSplitMode = split
                lastPreEqGains = gainsL.copyOf()
                lastPreEqGainsRight = gainsR.copyOf()
            }

            val postGains = DspEngineState.postEqGains
            val postEn = DspEngineState.postEqEnabled && configSpec.postEqInUse
            if (configSpec.postEqInUse && (lastPostEqEnabled != postEn || lastPostEqGains == null || !lastPostEqGains!!.contentEquals(postGains))) {
                val postEq = DynamicsProcessing.Eq(true, postEn, DspEngineState.DEFAULT_PRE_EQ_CUTOFFS.size)
                for (i in DspEngineState.DEFAULT_PRE_EQ_CUTOFFS.indices) {
                    postEq.setBand(
                        i,
                        DynamicsProcessing.EqBand(true, DspEngineState.DEFAULT_PRE_EQ_CUTOFFS[i], postGains[i])
                    )
                }
                dp.setPostEqAllChannelsTo(postEq)
                lastPostEqEnabled = postEn
                lastPostEqGains = postGains.copyOf()
            }

            val bands = DspEngineState.mbcBands
            val mbcSig = "${DspEngineState.mbcEnabled}#" + bands.joinToString(";") {
                "${it.enabled}|${it.cutoffHz}|${it.thresholdDb}|${it.ratio}|${it.kneeDb}|" +
                    "${it.attackMs}|${it.releaseMs}|${it.noiseGateDb}|${it.expanderRatio}|${it.preGainDb}|${it.postGainDb}"
            }
            if (configSpec.mbcInUse && lastMbcSignature != mbcSig) {
                val mbc = DynamicsProcessing.Mbc(true, DspEngineState.mbcEnabled, bands.size)
                for (i in bands.indices) {
                    val b = bands[i]
                    mbc.setBand(
                        i,
                        DynamicsProcessing.MbcBand(
                            b.enabled,
                            b.cutoffHz,
                            b.attackMs,
                            b.releaseMs,
                            b.ratio,
                            b.thresholdDb,
                            b.kneeDb,
                            b.noiseGateDb,
                            b.expanderRatio,
                            b.preGainDb,
                            b.postGainDb
                        )
                    )
                }
                dp.setMbcAllChannelsTo(mbc)
                lastMbcSignature = mbcSig
            }

            val effLimiterPost = (DspEngineState.limiterPostGainDb + overflowBoost).coerceIn(-12.0f, 12.0f)
            val limSig = "${DspEngineState.limiterEnabled}|${DspEngineState.limiterThresholdDb}|" +
                "${DspEngineState.limiterRatio}|${DspEngineState.limiterAttackMs}|${DspEngineState.limiterReleaseMs}|$effLimiterPost"
            if (configSpec.limiterInUse && lastLimiterSignature != limSig) {
                val limiter = DynamicsProcessing.Limiter(
                    true,
                    DspEngineState.limiterEnabled,
                    0,
                    DspEngineState.limiterAttackMs,
                    DspEngineState.limiterReleaseMs,
                    DspEngineState.limiterRatio,
                    DspEngineState.limiterThresholdDb,
                    effLimiterPost
                )
                dp.setLimiterAllChannelsTo(limiter)
                lastLimiterSignature = limSig
            }

            virtualizer?.let { virt ->
                val wantOn = active && DspEngineState.virtualizerEnabled
                val strength = DspEngineState.virtualizerStrength.coerceIn(0, 1000)
                if (lastVirtEnabled != wantOn || lastVirtStrength != strength) {
                    try {
                        virt.enabled = wantOn
                        if (virt.strengthSupported) {
                            virt.setStrength(strength.toShort())
                        }
                        lastVirtEnabled = wantOn
                        lastVirtStrength = strength
                    } catch (_: Throwable) {
                    }
                }
            }
        }

        @Synchronized
        override fun release() {
            if (released) return
            released = true
            try { dp.setControlStatusListener(null) } catch (_: Throwable) {}
            try { dp.setEnableStatusListener(null) } catch (_: Throwable) {}
            try { dp.enabled = false } catch (_: Throwable) {}
            try { dp.release() } catch (_: Throwable) {}
            try { virtualizer?.enabled = false } catch (_: Throwable) {}
            try { virtualizer?.release() } catch (_: Throwable) {}
        }
    }

    private class LegacyEqualizerHolder(
        sessionId: Int,
        override val packageName: String,
        private val onOwnershipChanged: () -> Unit
    ) : SessionEffect {
        private val eq = Equalizer(EFFECT_PRIORITY, sessionId)
        private val loudness: LoudnessEnhancer? = try { LoudnessEnhancer(sessionId) } catch (_: Throwable) { null }
        private val virtualizer: Virtualizer? = try {
            if (DspEngineState.hasVirtualizer) Virtualizer(EFFECT_PRIORITY, sessionId) else null
        } catch (_: Throwable) {
            null
        }
        private val bandCount = eq.numberOfBands.toInt()
        private val minMb: Int
        private val maxMb: Int
        override val engineType: String = "Platform Equalizer ($bandCount-Band)"

        @Volatile override var hasControl: Boolean = true
        @Volatile override var effectEnabled: Boolean = true
        @Volatile override var controlLost: Boolean = false
        private var released = false

        init {
            val range = eq.bandLevelRange
            minMb = range[0].toInt()
            maxMb = range[1].toInt()

            // Report real queried hardware capabilities
            DspEngineState.legacyBandCount = bandCount
            DspEngineState.legacyMinDb = minMb / 100.0f
            DspEngineState.legacyMaxDb = maxMb / 100.0f
            DspEngineState.legacyCenterFreqsHz = (0 until bandCount).map {
                (eq.getCenterFreq(it.toShort()) / 1000)
            }

            hasControl = try { eq.hasControl() } catch (_: Throwable) { true }
            controlLost = !hasControl

            eq.setControlStatusListener { _, controlGranted ->
                hasControl = controlGranted
                controlLost = !controlGranted
                if (!controlGranted) {
                    DspEngineState.lastError = "Equalizer control lost on $packageName."
                }
                onOwnershipChanged()
            }
            eq.setEnableStatusListener { _, enabled ->
                effectEnabled = enabled
                onOwnershipChanged()
            }
            applyState()
        }

        @Synchronized
        override fun applyState() {
            if (released) return
            val currentlyHasControl = try { eq.hasControl() } catch (_: Throwable) { false }
            hasControl = currentlyHasControl
            controlLost = !currentlyHasControl
            if (!currentlyHasControl) return

            val active = !DspEngineState.bypassed
            eq.enabled = active
            effectEnabled = active

            for (bandIdx in 0 until bandCount) {
                val centerHz = eq.getCenterFreq(bandIdx.toShort()) / 1000f
                val nearestPreIdx = DspEngineState.DEFAULT_PRE_EQ_CUTOFFS.indices.minByOrNull {
                    abs(DspEngineState.DEFAULT_PRE_EQ_CUTOFFS[it] - centerHz)
                } ?: 0
                val postDb = if (DspEngineState.postEqEnabled) DspEngineState.postEqGains[nearestPreIdx] else 0f
                val totalDb = DspEngineState.preEqGains[nearestPreIdx] + postDb
                val mb = (totalDb * 100f).roundToInt().coerceIn(minMb, maxMb).toShort()
                eq.setBandLevel(bandIdx.toShort(), mb)
            }

            loudness?.let {
                try {
                    val totalBoost = DspEngineState.preampDb.coerceAtLeast(0f) + DspEngineState.volumeBoostDb
                    it.enabled = active && totalBoost > 0.1f
                    it.setTargetGain((totalBoost * 100f).roundToInt().coerceIn(0, 2400))
                } catch (_: Throwable) {
                }
            }

            virtualizer?.let { virt ->
                try {
                    virt.enabled = active && DspEngineState.virtualizerEnabled
                    if (virt.strengthSupported) {
                        virt.setStrength(DspEngineState.virtualizerStrength.coerceIn(0, 1000).toShort())
                    }
                } catch (_: Throwable) {
                }
            }
        }

        @Synchronized
        override fun release() {
            if (released) return
            released = true
            try { eq.setControlStatusListener(null) } catch (_: Throwable) {}
            try { eq.setEnableStatusListener(null) } catch (_: Throwable) {}
            try { eq.release() } catch (_: Throwable) {}
            try { loudness?.release() } catch (_: Throwable) {}
            try { virtualizer?.release() } catch (_: Throwable) {}
        }
    }

    private val sessionEffects = ConcurrentHashMap<Int, SessionEffect>()
    private val knownAppSessions = ConcurrentHashMap<Int, String>()
    private var audioManager: AudioManager? = null
    private var playbackCallback: AudioManager.AudioPlaybackCallback? = null
    private var deviceCallback: AudioDeviceCallback? = null
    private var receiverRegistered = false
    private var volumeReceiverRegistered = false
    private var lastAppliedGlobalMode: Boolean? = null
    private var lastAppliedGamingConfigSeq: Int = -1
    private var diagnosticsPlayer: AudioDiagnosticsPlayer? = null
    private var visualizer: Visualizer? = null
    private var visualizerSessionId: Int = -1

    private val volumeReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            resolveMusicVolume(audioManager)
            DspEngineState.notifyChanged()
        }
    }

    private val sessionReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent == null) return
            val sessionId = intent.getIntExtra(AudioEffect.EXTRA_AUDIO_SESSION, -1)
            if (sessionId <= 0) return
            val pkg = intent.getStringExtra(AudioEffect.EXTRA_PACKAGE_NAME) ?: "Media App"

            when (intent.action) {
                AudioEffect.ACTION_OPEN_AUDIO_EFFECT_CONTROL_SESSION -> {
                    knownAppSessions[sessionId] = pkg
                    if (pkg != "Media App" && pkg != applicationContext.packageName) {
                        DspEngineState.activeAppPackage = pkg
                        if (!DspEngineState.knownAppPackages.contains(pkg)) {
                            DspEngineState.knownAppPackages = DspEngineState.knownAppPackages + pkg
                        }
                    }
                    if (!DspEngineState.globalMixMode) {
                        attachEffect(sessionId, pkg)
                    }
                    publishSessionList()
                }
                AudioEffect.ACTION_CLOSE_AUDIO_EFFECT_CONTROL_SESSION -> {
                    knownAppSessions.remove(sessionId)
                    detachEffect(sessionId)
                    publishSessionList()
                }
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        activeInstance = this
        DspEngineState.restoreFromPrefsIfCold(applicationContext)
        createNotificationChannel()
        audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        queryDeviceCapabilities()
        resolveCurrentOutputRoute(audioManager)
        resolveMusicVolume(audioManager)
        registerSessionReceiver()
        registerVolumeMonitor()
        registerPlaybackMonitor()
        registerRouteMonitor()
        diagnosticsPlayer = AudioDiagnosticsPlayer(
            context = applicationContext,
            onSessionStarted = { sid ->
                knownAppSessions[sid] = "SoundForge Diagnostics"
                if (!DspEngineState.globalMixMode) {
                    attachEffect(sid, "SoundForge Diagnostics")
                }
                publishSessionList()
            },
            onSessionStopped = { sid ->
                knownAppSessions.remove(sid)
                detachEffect(sid)
                publishSessionList()
            }
        )
    }

    private fun ensureForeground(): Boolean {
        return try {
            val notification = buildNotification()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            DspEngineState.serviceRunning = true
            true
        } catch (t: Throwable) {
            DspEngineState.serviceRunning = false
            DspEngineState.lastError = "Native DSP service failed to start foreground: ${t.message ?: t.javaClass.simpleName}"
            DspEngineState.notifyChanged()
            false
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!ensureForeground()) {
            stopSelf()
            return START_NOT_STICKY
        }

        when (intent?.action) {
            ACTION_STOP_SERVICE -> {
                diagnosticsPlayer?.stop()
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_TOGGLE_BYPASS -> {
                DspEngineState.bypassed = !DspEngineState.bypassed
                DspEngineState.persistNativeSnapshot(applicationContext)
                applyConfigToAllEffects()
                updateNotification()
                DspEngineState.notifyChanged()
                return START_STICKY
            }
            ACTION_TOGGLE_GAMING_MODE -> {
                DspEngineState.applyGamingConfigMap(mapOf("gamingModeActive" to !DspEngineState.gamingModeActive))
                DspEngineState.persistNativeSnapshot(applicationContext)
                reconcileSessionMode(forceRebuild = true)
                applyConfigToAllEffects()
                reconcileVisualizer()
                updateNotification()
                DspEngineState.notifyChanged()
                return START_STICKY
            }
            ACTION_CYCLE_PRESET -> {
                DspEngineState.cycleNextQuickProfile(applicationContext)
                applyConfigToAllEffects()
                updateNotification()
                DspEngineState.notifyChanged()
                return START_STICKY
            }
        }

        DspEngineState.lastError = if (!DspEngineState.hasDynamicsProcessing && !DspEngineState.hasEqualizer) {
            "No native DynamicsProcessing or Equalizer DSP effect available on this device."
        } else {
            null
        }
        reconcileSessionMode()
        applyConfigToAllEffects()
        publishSessionList()
        return START_STICKY
    }

    fun applyLiveUpdate() {
        if (!DspEngineState.serviceRunning) return
        val modeChanged = lastAppliedGlobalMode != DspEngineState.globalMixMode
        val gamingChanged = lastAppliedGamingConfigSeq != DspEngineState.gamingConfigSeq
        if (modeChanged || gamingChanged) {
            reconcileSessionMode(forceRebuild = gamingChanged)
            publishSessionList()
        }
        applyConfigToAllEffects()
        reconcileVisualizer()
        if (modeChanged || gamingChanged) {
            updateNotification()
            DspEngineState.notifyChanged()
        }
    }

    fun startDiagnosticsSignal(
        mode: String,
        freqHz: Float,
        calibChannel: String = "L",
        calibLevelDb: Float = -18.0f
    ) {
        diagnosticsPlayer?.start(mode, freqHz, calibChannel, calibLevelDb)
    }

    fun stopDiagnosticsSignal() {
        diagnosticsPlayer?.stop()
    }

    override fun onDestroy() {
        if (activeInstance === this) {
            activeInstance = null
        }
        DspEngineState.serviceRunning = false
        releaseVisualizer()
        diagnosticsPlayer?.stop()
        diagnosticsPlayer = null
        unregisterSessionReceiver()
        unregisterVolumeMonitor()
        unregisterPlaybackMonitor()
        unregisterRouteMonitor()
        releaseAllEffects()
        DspEngineState.activeSessions = emptyList()
        SoundForgeTileService.requestUpdate(applicationContext)
        DspEngineState.notifyChanged()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun registerSessionReceiver() {
        if (receiverRegistered) return
        val filter = IntentFilter().apply {
            addAction(AudioEffect.ACTION_OPEN_AUDIO_EFFECT_CONTROL_SESSION)
            addAction(AudioEffect.ACTION_CLOSE_AUDIO_EFFECT_CONTROL_SESSION)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(sessionReceiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(sessionReceiver, filter)
        }
        receiverRegistered = true
    }

    private fun unregisterSessionReceiver() {
        if (!receiverRegistered) return
        try { unregisterReceiver(sessionReceiver) } catch (_: Throwable) {}
        receiverRegistered = false
    }

    private fun registerVolumeMonitor() {
        if (volumeReceiverRegistered) return
        val filter = IntentFilter("android.media.VOLUME_CHANGED_ACTION")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(volumeReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(volumeReceiver, filter)
        }
        volumeReceiverRegistered = true
    }

    private fun unregisterVolumeMonitor() {
        if (!volumeReceiverRegistered) return
        try { unregisterReceiver(volumeReceiver) } catch (_: Throwable) {}
        volumeReceiverRegistered = false
    }

    @Synchronized
    private fun reconcileVisualizer() {
        val want = DspEngineState.serviceRunning &&
            !DspEngineState.bypassed &&
            !DspEngineState.dspDetachedForGaming &&
            !(DspEngineState.gamingModeActive && DspEngineState.gamingPauseVisualizer) &&
            DspEngineState.fftEnabled &&
            DspEngineState.fftPermissionGranted
        if (!want) {
            releaseVisualizer()
            return
        }

        val targetSession = when {
            DspEngineState.testSignalActive && DspEngineState.testSignalSessionId > 0 -> DspEngineState.testSignalSessionId
            sessionEffects.keys.any { it > 0 } -> sessionEffects.keys.first { it > 0 }
            DspEngineState.globalMixMode -> 0
            else -> -1
        }
        if (targetSession < 0) {
            releaseVisualizer()
            return
        }
        if (visualizer != null && visualizerSessionId == targetSession) return

        releaseVisualizer()
        try {
            val v = Visualizer(targetSession)
            val range = Visualizer.getCaptureSizeRange()
            val minCap = range.getOrNull(0) ?: 128
            val maxCap = range.getOrNull(1) ?: 1024
            v.captureSize = 256.coerceIn(minCap, maxCap)
            v.scalingMode = Visualizer.SCALING_MODE_NORMALIZED
            val rate = (Visualizer.getMaxCaptureRate() / 2).coerceIn(8000, 15000)
            v.setDataCaptureListener(
                object : Visualizer.OnDataCaptureListener {
                    override fun onWaveFormDataCapture(vis: Visualizer?, waveform: ByteArray?, samplingRate: Int) {}

                    override fun onFftDataCapture(vis: Visualizer?, fft: ByteArray?, samplingRate: Int) {
                        if (fft == null || fft.size < 4) return
                        val srHz = if (samplingRate > 200000) samplingRate / 1000.0 else samplingRate.toDouble().coerceAtLeast(8000.0)
                        val binCount = fft.size / 2
                        val nyquist = srHz / 2.0
                        val out = ArrayList<Double>(24)
                        for (b in 0 until 24) {
                            val fStart = 20.0 * 1000.0.pow(b / 24.0)
                            val fEnd = 20.0 * 1000.0.pow((b + 1) / 24.0)
                            val k0 = ((fStart / nyquist) * binCount).toInt().coerceIn(1, binCount - 1)
                            val k1 = ((fEnd / nyquist) * binCount).toInt().coerceIn(k0, binCount - 1)
                            var peakMag = 0.0
                            for (k in k0..k1) {
                                val re = fft[k * 2].toDouble()
                                val im = fft[k * 2 + 1].toDouble()
                                val m = hypot(re, im)
                                if (m > peakMag) peakMag = m
                            }
                            val db = 20.0 * log10((peakMag / 128.0).coerceAtLeast(1e-4))
                            out.add(((db + 54.0) / 54.0).coerceIn(0.0, 1.0))
                        }
                        DspEngineState.emitFftBins(out)
                    }
                },
                rate,
                false,
                true
            )
            v.enabled = true
            visualizer = v
            visualizerSessionId = targetSession
        } catch (_: Throwable) {
            releaseVisualizer()
        }
    }

    @Synchronized
    private fun releaseVisualizer() {
        val v = visualizer ?: return
        visualizer = null
        visualizerSessionId = -1
        try { v.enabled = false } catch (_: Throwable) {}
        try { v.release() } catch (_: Throwable) {}
        DspEngineState.emitFftBins(emptyList())
    }

    private fun registerPlaybackMonitor() {
        val am = audioManager ?: return
        val cb = object : AudioManager.AudioPlaybackCallback() {
            override fun onPlaybackConfigChanged(configs: MutableList<AudioPlaybackConfiguration>?) {
                DspEngineState.activePlaybackCount = configs?.size ?: 0
                DspEngineState.notifyChanged()
            }
        }
        playbackCallback = cb
        am.registerAudioPlaybackCallback(cb, null)
        DspEngineState.activePlaybackCount = am.activePlaybackConfigurations.size
    }

    private fun unregisterPlaybackMonitor() {
        val cb = playbackCallback ?: return
        try { audioManager?.unregisterAudioPlaybackCallback(cb) } catch (_: Throwable) {}
        playbackCallback = null
    }

    private fun registerRouteMonitor() {
        val am = audioManager ?: return
        val cb = object : AudioDeviceCallback() {
            override fun onAudioDevicesAdded(addedDevices: Array<out AudioDeviceInfo>?) {
                resolveCurrentOutputRoute(am)
                updateNotification()
                DspEngineState.notifyChanged()
            }

            override fun onAudioDevicesRemoved(removedDevices: Array<out AudioDeviceInfo>?) {
                resolveCurrentOutputRoute(am)
                updateNotification()
                DspEngineState.notifyChanged()
            }
        }
        deviceCallback = cb
        am.registerAudioDeviceCallback(cb, null)
    }

    private fun unregisterRouteMonitor() {
        val cb = deviceCallback ?: return
        try { audioManager?.unregisterAudioDeviceCallback(cb) } catch (_: Throwable) {}
        deviceCallback = null
    }

    private fun reconcileSessionMode(forceRebuild: Boolean = false) {
        lastAppliedGlobalMode = DspEngineState.globalMixMode
        lastAppliedGamingConfigSeq = DspEngineState.gamingConfigSeq

        if (DspEngineState.dspDetachedForGaming) {
            releaseAllEffects()
            DspEngineState.activeDpVariant = "detached"
            DspEngineState.activeDpFrameDurationMs = 0.0f
            DspEngineState.activeDpStagesSummary = "Direct Pass-Through (0 DSP)"
            return
        }

        if (forceRebuild) {
            releaseAllEffects()
        }

        if (DspEngineState.globalMixMode) {
            val nonGlobalIds = sessionEffects.keys.filter { it != 0 }
            for (id in nonGlobalIds) {
                detachEffect(id)
            }
            if (!sessionEffects.containsKey(0)) {
                attachEffect(0, "Legacy Global Mix (Session 0)")
            }
        } else {
            detachEffect(0)
            for ((sid, pkg) in knownAppSessions) {
                if (!sessionEffects.containsKey(sid)) {
                    attachEffect(sid, pkg)
                }
            }
        }
    }

    private fun attachEffect(sessionId: Int, packageName: String) {
        if (DspEngineState.dspDetachedForGaming) {
            publishSessionList()
            return
        }
        detachEffect(sessionId)
        try {
            val onChange = { publishSessionList() }
            val holder: SessionEffect = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                try {
                    DynamicsEffectHolder(sessionId, packageName, onChange)
                } catch (_: Throwable) {
                    DspEngineState.activeDpVariant = "legacy"
                    DspEngineState.activeDpFrameDurationMs = 0.0f
                    DspEngineState.activeDpStagesSummary = "Platform Equalizer"
                    LegacyEqualizerHolder(sessionId, packageName, onChange)
                }
            } else {
                DspEngineState.activeDpVariant = "legacy"
                DspEngineState.activeDpFrameDurationMs = 0.0f
                DspEngineState.activeDpStagesSummary = "Platform Equalizer"
                LegacyEqualizerHolder(sessionId, packageName, onChange)
            }
            sessionEffects[sessionId] = holder
            DspEngineState.lastError = null
        } catch (t: Throwable) {
            DspEngineState.lastError = "Session #$sessionId attach failed: ${t.message ?: t.javaClass.simpleName}"
        }
        publishSessionList()
    }

    private fun detachEffect(sessionId: Int) {
        sessionEffects.remove(sessionId)?.release()
    }

    private fun releaseAllEffects() {
        for (id in sessionEffects.keys.toList()) {
            detachEffect(id)
        }
    }

    private fun applyConfigToAllEffects() {
        val entries = sessionEffects.entries.toList()
        var detachedAny = false
        for ((id, effect) in entries) {
            try {
                effect.applyState()
            } catch (t: Throwable) {
                DspEngineState.lastError = "Session #$id apply failed: ${t.message ?: t.javaClass.simpleName}"
                detachEffect(id)
                detachedAny = true
            }
        }
        if (detachedAny) {
            publishSessionList()
        }
    }

    private fun publishSessionList() {
        DspEngineState.activeSessions = sessionEffects.entries.map { (id, holder) ->
            SessionInfo(
                sessionId = id,
                packageName = holder.packageName,
                engineType = holder.engineType,
                hasControl = holder.hasControl,
                effectEnabled = holder.effectEnabled,
                controlLost = holder.controlLost
            )
        }
        reconcileVisualizer()
        updateNotification()
        DspEngineState.notifyChanged()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(NotificationManager::class.java)
            val channel = NotificationChannel(
                CHANNEL_ID,
                "SoundForge Audio DSP Service",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Keeps SoundForge EQ active for supported audio sessions"
                setShowBadge(false)
            }
            nm.createNotificationChannel(channel)
        }
    }

    private fun updateNotification() {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(NOTIFICATION_ID, buildNotification())
        SoundForgeTileService.requestUpdate(applicationContext)
    }

    private fun buildNotification(): Notification {
        val openIntent = PendingIntent.getActivity(
            this,
            1,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val bypassIntent = PendingIntent.getService(
            this,
            2,
            Intent(this, SoundForgeService::class.java).apply { action = ACTION_TOGGLE_BYPASS },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val cycleIntent = PendingIntent.getService(
            this,
            4,
            Intent(this, SoundForgeService::class.java).apply { action = ACTION_CYCLE_PRESET },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val stopIntent = PendingIntent.getService(
            this,
            3,
            Intent(this, SoundForgeService::class.java).apply { action = ACTION_STOP_SERVICE },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val anyLost = sessionEffects.values.any { it.controlLost }
        val noNativeEngine = !DspEngineState.hasDynamicsProcessing && !DspEngineState.hasEqualizer
        val initError = DspEngineState.lastError != null && sessionEffects.isEmpty()
        val statusTitle = when {
            noNativeEngine -> "SoundForge EQ — ENGINE ERROR"
            initError && !DspEngineState.dspDetachedForGaming -> "SoundForge EQ — ENGINE ERROR"
            DspEngineState.dspDetachedForGaming -> "SoundForge Gaming — DIRECT PASS-THROUGH"
            DspEngineState.gamingModeActive -> "SoundForge Gaming — LOW-LATENCY DSP"
            anyLost -> "SoundForge EQ — CONTROL LOST"
            DspEngineState.bypassed -> "SoundForge EQ — BYPASSED"
            else -> "SoundForge EQ • ${DspEngineState.activePresetName}"
        }

        val modeLabel = if (DspEngineState.dspDetachedForGaming) {
            "0 ms app DSP"
        } else if (DspEngineState.gamingModeActive) {
            "Time-Res @ ${DspEngineState.activeDpFrameDurationMs.roundToInt()}ms"
        } else if (DspEngineState.globalMixMode) {
            "Legacy Session 0"
        } else {
            "Per-App Sessions"
        }
        val statusText = "$modeLabel • ${DspEngineState.routeLabel} • ${sessionEffects.size} session(s)"

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        return builder
            .setContentTitle(statusTitle)
            .setContentText(statusText)
            .setSmallIcon(R.drawable.ic_stat_soundforge)
            .setOngoing(true)
            .setContentIntent(openIntent)
            .addAction(
                Notification.Action.Builder(
                    null,
                    if (DspEngineState.bypassed) "Enable DSP" else "Bypass",
                    bypassIntent
                ).build()
            )
            .addAction(
                Notification.Action.Builder(
                    null,
                    "Next EQ",
                    cycleIntent
                ).build()
            )
            .addAction(
                Notification.Action.Builder(
                    null,
                    "Stop",
                    stopIntent
                ).build()
            )
            .build()
    }
}
