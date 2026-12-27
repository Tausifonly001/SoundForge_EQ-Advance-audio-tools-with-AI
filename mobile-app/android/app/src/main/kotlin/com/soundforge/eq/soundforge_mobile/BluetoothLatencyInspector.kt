// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
package com.soundforge.eq.soundforge_mobile

import android.Manifest
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.BluetoothStatusCodes
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFormat
import android.media.AudioManager
import android.media.Spatializer
import android.os.Build
import androidx.core.content.ContextCompat
import java.util.UUID
import kotlin.math.roundToInt

/**
 * Queries strictly public, non-privileged Android APIs for output device details,
 * audio low-latency properties, Bluetooth profile capabilities (A2DP / HFP / LE Audio /
 * TMAP / GMAP UUIDs), Spatializer state, active communication/SCO mode, and real
 * latency bottlenecks. Never uses hidden APIs (e.g., BluetoothA2dp.getCodecStatus),
 * root, or hardware MAC address persistence.
 */
object BluetoothLatencyInspector {

    // Standard Bluetooth SIG 16-bit UUIDs expanded onto the Bluetooth Base UUID
    private val UUID_A2DP_SINK: UUID = UUID.fromString("0000110b-0000-1000-8000-00805f9b34fb")
    private val UUID_HFP: UUID = UUID.fromString("0000111e-0000-1000-8000-00805f9b34fb")
    private val UUID_HSP: UUID = UUID.fromString("00001108-0000-1000-8000-00805f9b34fb")
    private val UUID_VCS: UUID = UUID.fromString("00001844-0000-1000-8000-00805f9b34fb")
    private val UUID_CSIS: UUID = UUID.fromString("00001846-0000-1000-8000-00805f9b34fb")
    private val UUID_ASCS: UUID = UUID.fromString("0000184e-0000-1000-8000-00805f9b34fb")
    private val UUID_PACS: UUID = UUID.fromString("00001850-0000-1000-8000-00805f9b34fb")
    private val UUID_TMAP: UUID = UUID.fromString("00001855-0000-1000-8000-00805f9b34fb")
    private val UUID_GMAP: UUID = UUID.fromString("00001858-0000-1000-8000-00805f9b34fb")

    @Volatile
    private var cachedBtProfileSnapshot: BtProfileSnapshot? = null

    private data class BtProfileSnapshot(
        val timestampMs: Long,
        val btEnabled: Boolean,
        val matchedDeviceName: String,
        val a2dpConnected: Boolean,
        val hfpConnected: Boolean,
        val leAudioConnected: Boolean,
        val hasA2dpUuid: Boolean,
        val hasHfpUuid: Boolean,
        val hasTmapUuid: Boolean,
        val hasGmapUuid: Boolean,
        val hasAscsUuid: Boolean,
        val hasPacsUuid: Boolean,
        val hasVcsUuid: Boolean,
        val advertisedProfiles: List<String>,
        val bondedAudioCount: Int,
        val note: String
    )

    fun hasBluetoothConnectPermission(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.BLUETOOTH_CONNECT
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    fun inspect(context: Context, audioManager: AudioManager?): Map<String, Any?> {
        val appCtx = context.applicationContext
        val am = audioManager ?: (appCtx.getSystemService(Context.AUDIO_SERVICE) as? AudioManager)
        val pm = appCtx.packageManager

        val hasLowLatencyFeature = pm.hasSystemFeature(PackageManager.FEATURE_AUDIO_LOW_LATENCY)
        val hasProAudioFeature = pm.hasSystemFeature(PackageManager.FEATURE_AUDIO_PRO)
        val hasBleFeature = pm.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE)

        val nativeSampleRateHz = am?.getProperty(AudioManager.PROPERTY_OUTPUT_SAMPLE_RATE)?.toIntOrNull() ?: 48000
        val nativeFramesPerBuffer = am?.getProperty(AudioManager.PROPERTY_OUTPUT_FRAMES_PER_BUFFER)?.toIntOrNull() ?: 0
        val nativeBurstMs = if (nativeSampleRateHz > 0 && nativeFramesPerBuffer > 0) {
            (nativeFramesPerBuffer.toDouble() * 1000.0) / nativeSampleRateHz.toDouble()
        } else {
            0.0
        }
        val supportsUnprocessedMic = am?.getProperty(AudioManager.PROPERTY_SUPPORT_AUDIO_SOURCE_UNPROCESSED) == "true"

        val primaryDevice = selectPrimaryOutputDevice(am)
        val gameRoutedDevice = selectGameRoutedDevice(am) ?: primaryDevice
        val deviceType = primaryDevice?.type ?: AudioDeviceInfo.TYPE_UNKNOWN
        val transportType = classifyTransport(deviceType)
        val deviceTypeLabel = deviceTypeName(deviceType)
        val gameDeviceTypeLabel = if (gameRoutedDevice != null) deviceTypeName(gameRoutedDevice.type) else deviceTypeLabel
        val sampleRates = primaryDevice?.sampleRates?.filter { it > 0 }?.distinct()?.sorted() ?: emptyList()
        val channelCounts = primaryDevice?.channelCounts?.filter { it > 0 }?.distinct()?.sorted() ?: emptyList()
        val encodings = primaryDevice?.encodings?.map { encodingName(it) }?.distinct() ?: emptyList()
        val productName = primaryDevice?.productName?.toString()?.trim()?.replace(Regex("\\s+"), " ").orEmpty()
        val hasCustomProduct = productName.isNotEmpty() &&
            !productName.equals(Build.MODEL, ignoreCase = true) &&
            transportType != "speaker"
        val resolvedRouteLabel = when {
            transportType == "speaker" -> "Phone Speaker"
            hasCustomProduct -> "$deviceTypeLabel ($productName)"
            else -> deviceTypeLabel
        }

        val isBtRoute = transportType.startsWith("bt_")
        val isLeAudioRoute = transportType == "bt_le_audio" || transportType == "bt_le_broadcast"
        val isScoRoute = transportType == "bt_sco"

        // Audio mode & SCO / voice communication check
        val audioMode = am?.mode ?: AudioManager.MODE_NORMAL
        val audioModeLabel = when (audioMode) {
            AudioManager.MODE_IN_CALL -> "in_call"
            AudioManager.MODE_IN_COMMUNICATION -> "in_communication"
            AudioManager.MODE_RINGTONE -> "ringtone"
            else -> "normal"
        }
        val scoActive = isScoRoute ||
            audioMode == AudioManager.MODE_IN_COMMUNICATION ||
            isBluetoothScoCommActive(am)

        // Android 12L+ Spatializer check (adds processing & potential latency when enabled)
        var spatializerSupported = false
        var spatializerAvailable = false
        var spatializerEnabled = false
        var headTrackerAvailable = false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S_V2 && am != null) {
            try {
                val sp = am.spatializer
                spatializerSupported = sp.immersiveAudioLevel != Spatializer.SPATIALIZER_IMMERSIVE_LEVEL_NONE
                spatializerAvailable = sp.isAvailable
                spatializerEnabled = sp.isEnabled
                headTrackerAvailable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    sp.isHeadTrackerAvailable
                } else {
                    false
                }
            } catch (_: Throwable) {
            }
        }

        // Phone-side Bluetooth LE Audio support (public API 33+)
        val btManager = appCtx.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        val btAdapter = btManager?.adapter
        val btEnabled = try { btAdapter?.isEnabled == true } catch (_: Throwable) { false }
        val btConnectGranted = hasBluetoothConnectPermission(appCtx)

        val phoneLeAudioStatus = queryPhoneLeAudioSupport(btAdapter)
        val phoneLeBroadcastStatus = queryPhoneLeBroadcastSupport(btAdapter)

        // Bonded device profile UUID inspection (public API; gated by BLUETOOTH_CONNECT on API 31+)
        val btSnap = if (btConnectGranted && btAdapter != null && btEnabled) {
            queryBondedDeviceProfiles(btAdapter, if (hasCustomProduct) productName else DspEngineState.routeProductKey)
        } else {
            null
        }

        val advertisedProfiles = btSnap?.advertisedProfiles ?: emptyList()
        val hasGmapUuid = btSnap?.hasGmapUuid == true
        val hasTmapUuid = btSnap?.hasTmapUuid == true
        val hasLeAudioProfile = isLeAudioRoute ||
            hasGmapUuid ||
            hasTmapUuid ||
            btSnap?.hasAscsUuid == true ||
            btSnap?.hasPacsUuid == true ||
            btSnap?.leAudioConnected == true

        val lowLatencyCapabilityTier = when {
            transportType == "wired" || transportType == "usb" -> "hardware_low_latency"
            transportType == "speaker" -> if (hasLowLatencyFeature) "device_speaker_fast" else "device_speaker"
            isLeAudioRoute && hasGmapUuid -> "bt_le_gmap_capable"
            isLeAudioRoute -> "bt_le_audio_active"
            isBtRoute && hasLeAudioProfile -> "bt_le_audio_available"
            isScoRoute -> "bt_sco_voice_degraded"
            isBtRoute -> "bt_a2dp_standard"
            else -> "unknown"
        }

        val manufacturer = Build.MANUFACTURER?.trim().orEmpty()
        val oemHint = buildOemGuidance(manufacturer, isBtRoute, phoneLeAudioStatus == "supported")

        val bottlenecks = buildBottlenecks(
            hasLowLatencyFeature = hasLowLatencyFeature,
            nativeBurstMs = nativeBurstMs,
            scoActive = scoActive,
            audioModeLabel = audioModeLabel,
            spatializerEnabled = spatializerEnabled,
            headTrackerAvailable = headTrackerAvailable,
            hasLeAudioProfile = hasLeAudioProfile,
            phoneLeAudioSupported = phoneLeAudioStatus == "supported",
            isLeAudioRoute = isLeAudioRoute,
            hasGmapUuid = hasGmapUuid,
            competingEffects = DspEngineState.competingEffects,
            btConnectGranted = btConnectGranted,
            isBtRoute = isBtRoute
        )

        val codecNote = if (isBtRoute) {
            "Active A2DP codec (SBC/AAC/aptX/LDAC), bitpool, and earbud buffer delay are hidden from non-system apps on Android (BluetoothA2dp.getCodecStatus is restricted). Open Bluetooth or Developer Options to inspect or switch codecs manually."
        } else {
            "Connected over non-Bluetooth output ($deviceTypeLabel). No wireless codec compression delay applies."
        }

        return mapOf(
            "apiLevel" to Build.VERSION.SDK_INT,
            "manufacturer" to manufacturer,
            "model" to Build.MODEL.orEmpty(),
            "deviceRouteLabel" to resolvedRouteLabel,
            "deviceProductName" to if (hasCustomProduct) productName else "",
            "transportType" to transportType,
            "deviceTypeLabel" to deviceTypeLabel,
            "gameRoutedDeviceLabel" to gameDeviceTypeLabel,
            "isBluetoothRoute" to isBtRoute,
            "isLeAudioRoute" to isLeAudioRoute,
            "isScoRoute" to isScoRoute,
            "sampleRates" to sampleRates,
            "channelCounts" to channelCounts,
            "encodings" to encodings,
            "hasLowLatencyFeature" to hasLowLatencyFeature,
            "hasProAudioFeature" to hasProAudioFeature,
            "hasBleFeature" to hasBleFeature,
            "nativeSampleRateHz" to nativeSampleRateHz,
            "nativeFramesPerBuffer" to nativeFramesPerBuffer,
            "nativeBurstMs" to ((nativeBurstMs * 100.0).roundToInt() / 100.0),
            "supportsUnprocessedMic" to supportsUnprocessedMic,
            "bluetoothEnabled" to btEnabled,
            "bluetoothConnectPermissionGranted" to btConnectGranted,
            "phoneLeAudioSupport" to phoneLeAudioStatus,
            "phoneLeBroadcastSupport" to phoneLeBroadcastStatus,
            "hasA2dpUuid" to (btSnap?.hasA2dpUuid == true || transportType == "bt_a2dp"),
            "hasHfpUuid" to (btSnap?.hasHfpUuid == true),
            "hasTmapUuid" to hasTmapUuid,
            "hasGmapUuid" to hasGmapUuid,
            "hasLeAudioProfile" to hasLeAudioProfile,
            "advertisedProfiles" to advertisedProfiles,
            "btProfileNote" to (btSnap?.note ?: if (isBtRoute && !btConnectGranted) "Grant Bluetooth permission to inspect advertised LE Audio / TMAP / GMAP / A2DP profile UUIDs." else ""),
            "activeCodecReadable" to false,
            "codecVisibilityNote" to codecNote,
            "audioMode" to audioModeLabel,
            "scoActive" to scoActive,
            "spatializerSupported" to spatializerSupported,
            "spatializerAvailable" to spatializerAvailable,
            "spatializerEnabled" to spatializerEnabled,
            "headTrackerAvailable" to headTrackerAvailable,
            "lowLatencyCapabilityTier" to lowLatencyCapabilityTier,
            "competingEffects" to DspEngineState.competingEffects,
            "oemGuidance" to oemHint,
            "bottlenecks" to bottlenecks,
            // Active SoundForge DSP pipeline snapshot
            "gamingModeActive" to DspEngineState.gamingModeActive,
            "gamingModeProfile" to DspEngineState.gamingModeProfile,
            "gamingPreferredFrameMs" to DspEngineState.gamingPreferredFrameMs,
            "activeDpVariant" to DspEngineState.activeDpVariant,
            "activeDpFrameDurationMs" to DspEngineState.activeDpFrameDurationMs,
            "activeDpStagesSummary" to DspEngineState.activeDpStagesSummary,
            "dspDetachedForGaming" to DspEngineState.dspDetachedForGaming
        )
    }

    private fun selectPrimaryOutputDevice(am: AudioManager?): AudioDeviceInfo? {
        if (am == null) return null
        return try {
            val outputs = am.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
            outputs.maxByOrNull { devicePriorityRank(it.type) }
        } catch (_: Throwable) {
            null
        }
    }

    private fun selectGameRoutedDevice(am: AudioManager?): AudioDeviceInfo? {
        if (am == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return null
        return try {
            val gameAttrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            am.getAudioDevicesForAttributes(gameAttrs).firstOrNull()
        } catch (_: Throwable) {
            null
        }
    }

    private fun devicePriorityRank(type: Int): Int {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && type == AudioDeviceInfo.TYPE_BLE_BROADCAST) {
            return 5
        }
        return when (type) {
            AudioDeviceInfo.TYPE_BLE_HEADSET,
            AudioDeviceInfo.TYPE_BLE_SPEAKER -> 6
            AudioDeviceInfo.TYPE_BLUETOOTH_A2DP -> 5
            AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> 4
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
    }

    private fun classifyTransport(type: Int): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && type == AudioDeviceInfo.TYPE_BLE_BROADCAST) {
            return "bt_le_broadcast"
        }
        return when (type) {
            AudioDeviceInfo.TYPE_BLE_HEADSET,
            AudioDeviceInfo.TYPE_BLE_SPEAKER -> "bt_le_audio"
            AudioDeviceInfo.TYPE_BLUETOOTH_A2DP -> "bt_a2dp"
            AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> "bt_sco"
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
    }

    private fun deviceTypeName(type: Int): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && type == AudioDeviceInfo.TYPE_BLE_BROADCAST) {
            return "Bluetooth LE Broadcast"
        }
        return when (type) {
            AudioDeviceInfo.TYPE_BLE_HEADSET -> "Bluetooth LE Audio Headset"
            AudioDeviceInfo.TYPE_BLE_SPEAKER -> "Bluetooth LE Audio Speaker"
            AudioDeviceInfo.TYPE_BLUETOOTH_A2DP -> "Bluetooth A2DP (Classic)"
            AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> "Bluetooth SCO (Voice/HFP)"
            AudioDeviceInfo.TYPE_USB_HEADSET -> "USB Headset / DAC"
            AudioDeviceInfo.TYPE_USB_DEVICE -> "USB Audio Device"
            AudioDeviceInfo.TYPE_USB_ACCESSORY -> "USB Accessory Audio"
            AudioDeviceInfo.TYPE_WIRED_HEADSET -> "Wired Headset (3.5mm)"
            AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "Wired Headphones (3.5mm)"
            AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "Phone Speaker"
            AudioDeviceInfo.TYPE_BUILTIN_SPEAKER_SAFE -> "Phone Speaker (Safe)"
            AudioDeviceInfo.TYPE_BUILTIN_EARPIECE -> "Phone Earpiece"
            AudioDeviceInfo.TYPE_HEARING_AID -> "Hearing Aid (BT)"
            else -> "Audio Output ($type)"
        }
    }

    private fun encodingName(encoding: Int): String = when (encoding) {
        AudioFormat.ENCODING_PCM_16BIT -> "PCM 16-bit"
        AudioFormat.ENCODING_PCM_24BIT_PACKED -> "PCM 24-bit"
        AudioFormat.ENCODING_PCM_32BIT -> "PCM 32-bit"
        AudioFormat.ENCODING_PCM_FLOAT -> "PCM Float"
        AudioFormat.ENCODING_PCM_8BIT -> "PCM 8-bit"
        else -> "ENC-$encoding"
    }

    private fun isBluetoothScoCommActive(am: AudioManager?): Boolean {
        if (am == null) return false
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                am.communicationDevice?.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO
            } else {
                @Suppress("DEPRECATION")
                am.isBluetoothScoOn
            }
        } catch (_: Throwable) {
            false
        }
    }

    private fun queryPhoneLeAudioSupport(adapter: BluetoothAdapter?): String {
        if (adapter == null) return "unavailable"
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            try {
                when (adapter.isLeAudioSupported) {
                    BluetoothStatusCodes.FEATURE_SUPPORTED -> "supported"
                    BluetoothStatusCodes.FEATURE_NOT_SUPPORTED -> "unsupported"
                    else -> "unknown"
                }
            } catch (_: Throwable) {
                "unknown"
            }
        } else {
            "requires_android_13"
        }
    }

    private fun queryPhoneLeBroadcastSupport(adapter: BluetoothAdapter?): String {
        if (adapter == null) return "unavailable"
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            try {
                when (adapter.isLeAudioBroadcastSourceSupported) {
                    BluetoothStatusCodes.FEATURE_SUPPORTED -> "supported"
                    BluetoothStatusCodes.FEATURE_NOT_SUPPORTED -> "unsupported"
                    else -> "unknown"
                }
            } catch (_: Throwable) {
                "unknown"
            }
        } else {
            "requires_android_13"
        }
    }

    private fun queryBondedDeviceProfiles(
        adapter: BluetoothAdapter,
        preferredProductName: String
    ): BtProfileSnapshot {
        val now = System.currentTimeMillis()
        val prev = cachedBtProfileSnapshot
        if (prev != null &&
            now - prev.timestampMs < 3500L &&
            prev.matchedDeviceName.equals(preferredProductName, ignoreCase = true)
        ) {
            return prev
        }

        val a2dpConn = try {
            adapter.getProfileConnectionState(BluetoothProfile.A2DP) == BluetoothProfile.STATE_CONNECTED
        } catch (_: Throwable) {
            false
        }
        val hfpConn = try {
            adapter.getProfileConnectionState(BluetoothProfile.HEADSET) == BluetoothProfile.STATE_CONNECTED
        } catch (_: Throwable) {
            false
        }
        val leaConn = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            try {
                adapter.getProfileConnectionState(BluetoothProfile.LE_AUDIO) == BluetoothProfile.STATE_CONNECTED
            } catch (_: Throwable) {
                false
            }
        } else {
            false
        }

        val bonded = try {
            adapter.bondedDevices?.toList().orEmpty()
        } catch (_: Throwable) {
            emptyList()
        }

        val audioBonded = bonded.filter { dev ->
            try {
                val uuids = dev.uuids?.map { it.uuid }.orEmpty()
                uuids.any {
                    it == UUID_A2DP_SINK || it == UUID_HFP || it == UUID_HSP ||
                        it == UUID_TMAP || it == UUID_GMAP || it == UUID_ASCS || it == UUID_PACS
                }
            } catch (_: Throwable) {
                false
            }
        }

        val matched: BluetoothDevice? = if (preferredProductName.isNotBlank()) {
            audioBonded.firstOrNull {
                val n = try { it.name.orEmpty() } catch (_: Throwable) { "" }
                n.equals(preferredProductName, ignoreCase = true)
            } ?: audioBonded.firstOrNull {
                val n = try { it.name.orEmpty() } catch (_: Throwable) { "" }
                n.isNotEmpty() && (n.contains(preferredProductName, ignoreCase = true) || preferredProductName.contains(n, ignoreCase = true))
            }
        } else if (a2dpConn || hfpConn || leaConn) {
            audioBonded.firstOrNull()
        } else {
            null
        }

        val uuids = try {
            matched?.uuids?.map { it.uuid }.orEmpty()
        } catch (_: Throwable) {
            emptyList()
        }

        val hasA2dp = uuids.contains(UUID_A2DP_SINK)
        val hasHfp = uuids.contains(UUID_HFP) || uuids.contains(UUID_HSP)
        val hasTmap = uuids.contains(UUID_TMAP)
        val hasGmap = uuids.contains(UUID_GMAP)
        val hasAscs = uuids.contains(UUID_ASCS)
        val hasPacs = uuids.contains(UUID_PACS)
        val hasVcs = uuids.contains(UUID_VCS)
        val hasCsis = uuids.contains(UUID_CSIS)

        val labels = buildList {
            if (hasA2dp) add("A2DP (0x110B)")
            if (hasHfp) add("HFP/HSP Voice")
            if (hasGmap) add("GMAP Gaming (0x1858)")
            if (hasTmap) add("TMAP LE Audio (0x1855)")
            if (hasAscs) add("ASCS LE Stream")
            if (hasPacs) add("PACS LE Caps")
            if (hasVcs) add("VCS Volume")
            if (hasCsis) add("CSIS Coordinated Earbuds")
        }

        val note = when {
            matched == null && preferredProductName.isBlank() ->
                "Connect Bluetooth earbuds to inspect their advertised service UUIDs (no MAC addresses stored)."
            matched == null ->
                "Connected device '$preferredProductName' was not matched against bonded SDP/GATT cache."
            labels.isEmpty() ->
                "No cached audio profile UUIDs reported yet for this device."
            hasGmap ->
                "Earbuds advertise GMAP (Gaming Audio Profile) over LE Audio — hardware supports ultra-low-latency wireless gaming when LE Audio is active."
            hasTmap || hasAscs ->
                "Earbuds advertise LE Audio profiles (TMAP/ASCS). Enable LE Audio in Bluetooth settings if supported by your phone."
            else ->
                "Classic Bluetooth profile UUIDs detected (no LE Audio GMAP/TMAP UUIDs cached). Latency depends on earbud firmware & codec."
        }

        return BtProfileSnapshot(
            timestampMs = now,
            btEnabled = true,
            matchedDeviceName = preferredProductName,
            a2dpConnected = a2dpConn,
            hfpConnected = hfpConn,
            leAudioConnected = leaConn,
            hasA2dpUuid = hasA2dp,
            hasHfpUuid = hasHfp,
            hasTmapUuid = hasTmap,
            hasGmapUuid = hasGmap,
            hasAscsUuid = hasAscs,
            hasPacsUuid = hasPacs,
            hasVcsUuid = hasVcs,
            advertisedProfiles = labels,
            bondedAudioCount = audioBonded.size,
            note = note
        ).also { cachedBtProfileSnapshot = it }
    }

    private fun buildOemGuidance(
        manufacturer: String,
        isBtRoute: Boolean,
        phoneLeAudioSupported: Boolean
    ): String {
        if (!isBtRoute) {
            return "Wired / USB / speaker routes bypass Bluetooth compression and already avoid wireless A2DP latency."
        }
        val m = manufacturer.lowercase()
        return when {
            m.contains("xiaomi") || m.contains("poco") || m.contains("redmi") ->
                "Xiaomi/POCO/Redmi: Add your game to Game Turbo and check Developer Options → Bluetooth Audio Codec" +
                    (if (phoneLeAudioSupported) " / LE Audio" else "") +
                    " (avoid LDAC high-quality mode during competitive play)."
            m.contains("samsung") ->
                "Samsung: Check Galaxy Wearable for 'Gaming Mode' (if supported by your buds), disable Dolby Atmos for games, and verify codec in Developer Options."
            m.contains("oneplus") || m.contains("oppo") || m.contains("realme") ->
                "OnePlus/OPPO/realme: Open Games / HyperBoost and check your earbuds companion app (HeyMelody) for Game Mode. Avoid LDAC/LHDC high-bitrate modes in matches."
            m.contains("google") ->
                "Pixel: Use Developer Options → Bluetooth Audio Codec" +
                    (if (phoneLeAudioSupported) " and verify LE Audio is enabled on supported earbuds." else " (prefer aptX/AAC/LC3 over LDAC for lower delay).")
            else ->
                "Check your earbuds' official companion app for a firmware Gaming Mode, and open Bluetooth or Developer Options to avoid high-buffer codecs (like LDAC 990 kbps) while gaming."
        }
    }

    private fun buildBottlenecks(
        hasLowLatencyFeature: Boolean,
        nativeBurstMs: Double,
        scoActive: Boolean,
        audioModeLabel: String,
        spatializerEnabled: Boolean,
        headTrackerAvailable: Boolean,
        hasLeAudioProfile: Boolean,
        phoneLeAudioSupported: Boolean,
        isLeAudioRoute: Boolean,
        hasGmapUuid: Boolean,
        competingEffects: List<String>,
        btConnectGranted: Boolean,
        isBtRoute: Boolean
    ): List<Map<String, Any?>> {
        val items = mutableListOf<Map<String, Any?>>()

        // 1. SoundForge own DSP configuration
        if (!DspEngineState.dspDetachedForGaming && !DspEngineState.bypassed) {
            if (DspEngineState.activeDpVariant == "freq_resolution") {
                items.add(
                    mapOf(
                        "id" to "sf_freq_variant",
                        "severity" to "high",
                        "title" to "SoundForge uses Frequency-Resolution DSP",
                        "detail" to "Current DynamicsProcessing variant favors frequency resolution (${DspEngineState.activeDpFrameDurationMs.roundToInt()} ms block hint), adding processing latency. Enable Gaming Mode to switch to Time-Resolution (10 ms/5 ms) or Direct Pass-Through.",
                        "action" to "enable_gaming_mode"
                    )
                )
            }
            if (DspEngineState.mbcEnabled) {
                items.add(
                    mapOf(
                        "id" to "sf_mbc",
                        "severity" to "medium",
                        "title" to "3-Band Multiband Compressor active",
                        "detail" to "Multiband dynamics processing adds DSP work and transient overhead on every audio session.",
                        "action" to "enable_gaming_mode"
                    )
                )
            }
            if (DspEngineState.virtualizerEnabled) {
                items.add(
                    mapOf(
                        "id" to "sf_virtualizer",
                        "severity" to "medium",
                        "title" to "Hardware Virtualizer active",
                        "detail" to "Spatial virtualizer processing adds an extra effect node and buffering delay.",
                        "action" to "enable_gaming_mode"
                    )
                )
            }
            if (DspEngineState.fftEnabled) {
                items.add(
                    mapOf(
                        "id" to "sf_visualizer",
                        "severity" to "info",
                        "title" to "Live FFT Visualizer tap active",
                        "detail" to "Audio Visualizer capture runs extra audio-server work during gameplay.",
                        "action" to "enable_gaming_mode"
                    )
                )
            }
        }

        // 2. Spatializer / Head tracking
        if (spatializerEnabled) {
            items.add(
                mapOf(
                    "id" to "system_spatializer",
                    "severity" to if (headTrackerAvailable) "high" else "medium",
                    "title" to if (headTrackerAvailable) "System Spatial Audio + Head Tracking ON" else "System Spatial Audio ON",
                    "detail" to "Android Spatializer processes audio into virtual surround channels, which can add latency during competitive gaming.",
                    "action" to "open_sound_settings"
                )
            )
        }

        // 3. Competing OEM audio effects
        if (competingEffects.isNotEmpty()) {
            items.add(
                mapOf(
                    "id" to "oem_effects",
                    "severity" to "medium",
                    "title" to "OEM audio effects detected (${competingEffects.size})",
                    "detail" to "Effects like ${competingEffects.take(2).joinToString(", ")} may add extra DSP latency. Disable Dolby/MiSound/Dirac in System Sound Settings during matches.",
                    "action" to "open_sound_settings"
                )
            )
        }

        // 4. Bluetooth Classic A2DP / SCO transport reality
        if (scoActive) {
            items.add(
                mapOf(
                    "id" to "bt_sco_active",
                    "severity" to "high",
                    "title" to "Voice/SCO communication mode active ($audioModeLabel)",
                    "detail" to "Bluetooth SCO/HFP forces narrowband mono voice routing with high latency and degraded positional cues. Turn off unnecessary in-game voice mic routing or use wired/LE Audio.",
                    "action" to "open_bt_settings"
                )
            )
        }

        if (isBtRoute && !isLeAudioRoute) {
            items.add(
                mapOf(
                    "id" to "bt_a2dp_transport",
                    "severity" to "high",
                    "title" to "Classic Bluetooth A2DP transport delay",
                    "detail" to if (hasLeAudioProfile && phoneLeAudioSupported) {
                        "Your phone and earbuds both show LE Audio capability, but Classic A2DP is currently active. Toggle LE Audio in Bluetooth device settings if your OEM supports it."
                    } else {
                        "Classic A2DP typically introduces ~120–300 ms of wireless packet + earbud DAC buffering delay. No unrooted Android app can eliminate this firmware/radio delay — only app-side DSP, codec choice, earbud Game Mode, or wired/USB audio can reduce it further."
                    },
                    "action" to "open_bt_settings"
                )
            )
        } else if (isLeAudioRoute && !hasGmapUuid) {
            items.add(
                mapOf(
                    "id" to "bt_le_no_gmap",
                    "severity" to "info",
                    "title" to "LE Audio active (standard TMAP/LC3)",
                    "detail" to "LE Audio generally improves latency over Classic A2DP, though dedicated GMAP (0x1858) gaming UUID was not advertised in cache.",
                    "action" to "none"
                )
            )
        }

        if (isBtRoute && !btConnectGranted) {
            items.add(
                mapOf(
                    "id" to "bt_permission",
                    "severity" to "info",
                    "title" to "Bluetooth profile scan permission not granted",
                    "detail" to "Grant optional Bluetooth permission to check whether your earbuds advertise LE Audio (TMAP/GMAP) low-latency profiles.",
                    "action" to "request_bt_permission"
                )
            )
        }

        // 5. Device low-latency audio HAL properties
        if (!hasLowLatencyFeature) {
            items.add(
                mapOf(
                    "id" to "no_hal_low_latency",
                    "severity" to "medium",
                    "title" to "Phone lacks android.hardware.audio.low_latency",
                    "detail" to "Android HAL does not advertise a dedicated fast-path audio feature, so baseline OS buffering is higher.",
                    "action" to "none"
                )
            )
        } else if (nativeBurstMs > 12.0) {
            items.add(
                mapOf(
                    "id" to "large_native_burst",
                    "severity" to "info",
                    "title" to "Large native output buffer (${(nativeBurstMs * 10.0).roundToInt() / 10.0} ms)",
                    "detail" to "Phone reports a larger hardware burst period than typical low-latency flagships (< 6 ms).",
                    "action" to "none"
                )
            )
        }

        if (DspEngineState.globalMixMode) {
            items.add(
                mapOf(
                    "id" to "session_zero",
                    "severity" to "medium",
                    "title" to "Experimental Session 0 global mix active",
                    "detail" to "Global mix session 0 often increases OEM effect conflicts. Switch to Per-App Sessions or Direct Pass-Through for gaming.",
                    "action" to "enable_gaming_mode"
                )
            )
        }

        return items
    }
}
