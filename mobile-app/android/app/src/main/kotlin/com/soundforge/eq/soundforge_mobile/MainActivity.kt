// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
package com.soundforge.eq.soundforge_mobile

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.media.audiofx.AudioEffect
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {

    companion object {
        private const val DSP_CHANNEL = "com.soundforge.eq/dsp"
        private const val TELEMETRY_CHANNEL = "com.soundforge.eq/telemetry"
        private const val FFT_CHANNEL = "com.soundforge.eq/fft"
        private const val SUPPORT_CHANNEL = "com.soundforge.eq/support"
        private const val PREFS_NAME = "soundforge_eq_prefs"
        private const val PREFS_AI_VAULT = "soundforge_ai_vault"
        private const val KEY_PRESETS = "saved_presets_json"
        private const val KEY_ACTIVE_STATE = "active_dsp_state_json"
        private const val KEY_AI_CHATS = "soundforge_ai_chats_v1"
        private const val KEY_AI_CIPHER = "ai_config_ciphertext"
        private const val KEY_AI_IV = "ai_config_iv"
        private const val AI_KEYSTORE_ALIAS = "soundforge_byok_ai_aes_key"
        private const val REQ_POST_NOTIFICATIONS = 1001
        private const val REQ_PICK_TEXT_FILE = 1002
        private const val REQ_EXPORT_TEXT_FILE = 1003
        private const val REQ_RECORD_AUDIO = 1004
        private const val REQ_UPI_PAY = 1005
        private const val REQ_BLUETOOTH_CONNECT = 1006
        private const val MAX_IMPORT_BYTES = 512 * 1024
        private val PREFERRED_UPI_PACKAGES = listOf(
            "com.google.android.apps.nbu.paisa.user",
            "com.phonepe.app",
            "net.one97.paytm",
            "in.org.npci.upiapp",
        )
        private val ALLOWED_SUPPORT_HOSTS = setOf(
            "buymeacoffee.com",
            "www.buymeacoffee.com",
        )
    }

    private var eventSink: EventChannel.EventSink? = null
    private var fftSink: EventChannel.EventSink? = null
    private var pendingPickResult: MethodChannel.Result? = null
    private var pendingExportResult: MethodChannel.Result? = null
    private var pendingExportContent: String? = null
    private var pendingAudioPermResult: MethodChannel.Result? = null
    private var pendingBtPermResult: MethodChannel.Result? = null
    private var pendingUpiResult: MethodChannel.Result? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    private val stateListener: () -> Unit = {
        mainHandler.post {
            eventSink?.success(DspEngineState.toTelemetryMap())
        }
    }

    private val fftListener: (List<Double>) -> Unit = { bins ->
        mainHandler.post {
            fftSink?.success(bins)
        }
    }

    private fun refreshRecordAudioPermissionFlag() {
        DspEngineState.fftPermissionGranted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED
        DspEngineState.bluetoothConnectPermissionGranted =
            BluetoothLatencyInspector.hasBluetoothConnectPermission(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        refreshRecordAudioPermissionFlag()
        SoundForgeService.queryDeviceCapabilities()
        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        SoundForgeService.resolveCurrentOutputRoute(am)
        SoundForgeService.resolveMusicVolume(am)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DSP_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startService" -> {
                        try {
                            requestNotificationPermissionIfNeeded()
                            val intent = Intent(this, SoundForgeService::class.java)
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(intent)
                            } else {
                                startService(intent)
                            }
                            SoundForgeTileService.requestUpdate(applicationContext)
                            result.success(true)
                        } catch (t: Throwable) {
                            DspEngineState.serviceRunning = false
                            DspEngineState.lastError = "Unable to start native DSP service: ${t.message ?: t.javaClass.simpleName}"
                            DspEngineState.notifyChanged()
                            result.error("SERVICE_START_FAILED", DspEngineState.lastError, null)
                        }
                    }
                    "stopService" -> {
                        stopService(Intent(this, SoundForgeService::class.java))
                        SoundForgeTileService.requestUpdate(applicationContext)
                        result.success(true)
                    }
                    "updateDspConfig" -> {
                        @Suppress("UNCHECKED_CAST")
                        val args = call.arguments as? Map<String, Any?>
                        if (args != null) {
                            DspEngineState.updateFromMap(args)
                            DspEngineState.persistNativeSnapshot(applicationContext)
                            val svc = SoundForgeService.activeInstance
                            if (svc != null && DspEngineState.serviceRunning) {
                                svc.applyLiveUpdate()
                            } else {
                                DspEngineState.notifyChanged()
                            }
                            SoundForgeTileService.requestUpdate(applicationContext)
                        }
                        result.success(DspEngineState.toTelemetryMap())
                    }
                    "saveQuickProfilesJson" -> {
                        val json = call.argument<String>("json") ?: "[]"
                        getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                            .edit()
                            .putString(DspEngineState.KEY_QUICK_PROFILES, json)
                            .apply()
                        DspEngineState.updateQuickProfilesFromJson(json)
                        result.success(true)
                    }
                    "getStatus" -> {
                        refreshRecordAudioPermissionFlag()
                        SoundForgeService.queryDeviceCapabilities()
                        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                        SoundForgeService.resolveCurrentOutputRoute(am)
                        SoundForgeService.resolveMusicVolume(am)
                        result.success(DspEngineState.toTelemetryMap())
                    }
                    "requestRecordAudioPermission" -> {
                        refreshRecordAudioPermissionFlag()
                        if (DspEngineState.fftPermissionGranted) {
                            result.success(true)
                        } else if (pendingAudioPermResult != null) {
                            result.error("BUSY", "Permission dialog already open", null)
                        } else {
                            pendingAudioPermResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.RECORD_AUDIO),
                                REQ_RECORD_AUDIO
                            )
                        }
                    }
                    "startTestSignal" -> {
                        val mode = call.argument<String>("mode") ?: "pink"
                        val freqHz = (call.argument<Number>("freqHz")?.toFloat() ?: 1000f).coerceIn(20f, 20000f)
                        val calibCh = call.argument<String>("calibChannel") ?: "L"
                        val calibLvl = (call.argument<Number>("calibLevelDb")?.toFloat() ?: -18f).coerceIn(-42f, -12f)
                        val svc = SoundForgeService.activeInstance
                        if (svc == null || !DspEngineState.serviceRunning) {
                            result.error("SERVICE_OFF", "Start SoundForge EQ service first to run diagnostic test signals through the audio engine.", null)
                        } else {
                            try {
                                svc.startDiagnosticsSignal(mode, freqHz, calibCh, calibLvl)
                                if (DspEngineState.lastError != null && !DspEngineState.testSignalActive) {
                                    result.error("TEST_SIGNAL_FAILED", DspEngineState.lastError, null)
                                } else {
                                    result.success(DspEngineState.toTelemetryMap())
                                }
                            } catch (t: Throwable) {
                                DspEngineState.lastError = t.message ?: t.javaClass.simpleName
                                DspEngineState.notifyChanged()
                                result.error("TEST_SIGNAL_FAILED", DspEngineState.lastError, null)
                            }
                        }
                    }
                    "stopTestSignal" -> {
                        SoundForgeService.activeInstance?.stopDiagnosticsSignal()
                        result.success(DspEngineState.toTelemetryMap())
                    }
                    "savePresetsJson" -> {
                        val json = call.argument<String>("json") ?: "[]"
                        getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                            .edit()
                            .putString(KEY_PRESETS, json)
                            .apply()
                        result.success(true)
                    }
                    "loadPresetsJson" -> {
                        val json = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                            .getString(KEY_PRESETS, "[]")
                        result.success(json)
                    }
                    "saveActiveStateJson" -> {
                        val json = call.argument<String>("json") ?: ""
                        getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                            .edit()
                            .putString(KEY_ACTIVE_STATE, json)
                            .apply()
                        result.success(true)
                    }
                    "loadActiveStateJson" -> {
                        val json = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                            .getString(KEY_ACTIVE_STATE, "")
                        result.success(json)
                    }
                    "pickTextFile" -> {
                        if (pendingPickResult != null) {
                            result.error("BUSY", "File picker already open", null)
                            return@setMethodCallHandler
                        }
                        pendingPickResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf("text/plain", "application/json", "application/octet-stream")
                            )
                        }
                        startActivityForResult(intent, REQ_PICK_TEXT_FILE)
                    }
                    "exportTextFile" -> {
                        if (pendingExportResult != null) {
                            result.error("BUSY", "Export dialog already open", null)
                            return@setMethodCallHandler
                        }
                        val fileName = call.argument<String>("fileName") ?: "soundforge-preset.txt"
                        val content = call.argument<String>("content") ?: ""
                        pendingExportResult = result
                        pendingExportContent = content
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = if (fileName.endsWith(".json")) "application/json" else "text/plain"
                            putExtra(Intent.EXTRA_TITLE, fileName)
                        }
                        startActivityForResult(intent, REQ_EXPORT_TEXT_FILE)
                    }
                    "shareText" -> {
                        val subject = call.argument<String>("subject") ?: "SoundForge EQ Preset"
                        val text = call.argument<String>("text") ?: ""
                        val sendIntent = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_SUBJECT, subject)
                            putExtra(Intent.EXTRA_TEXT, text)
                        }
                        startActivity(Intent.createChooser(sendIntent, "Share SoundForge EQ Profile"))
                        result.success(true)
                    }
                    "openSystemEqSettings" -> {
                        try {
                            val eqIntent = Intent(AudioEffect.ACTION_DISPLAY_AUDIO_EFFECT_CONTROL_PANEL)
                            startActivity(eqIntent)
                            result.success(true)
                        } catch (_: Throwable) {
                            startActivity(Intent(Settings.ACTION_SOUND_SETTINGS))
                            result.success(false)
                        }
                    }
                    "getGamingDiagnostics" -> {
                        refreshRecordAudioPermissionFlag()
                        SoundForgeService.queryDeviceCapabilities()
                        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                        SoundForgeService.resolveCurrentOutputRoute(am)
                        result.success(BluetoothLatencyInspector.inspect(applicationContext, am))
                    }
                    "requestBluetoothConnectPermission" -> {
                        refreshRecordAudioPermissionFlag()
                        if (DspEngineState.bluetoothConnectPermissionGranted || Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                            result.success(true)
                        } else if (pendingBtPermResult != null) {
                            result.error("BUSY", "Bluetooth permission dialog already open", null)
                        } else {
                            pendingBtPermResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.BLUETOOTH_CONNECT),
                                REQ_BLUETOOTH_CONNECT
                            )
                        }
                    }
                    "setGamingMode" -> {
                        @Suppress("UNCHECKED_CAST")
                        val args = call.arguments as? Map<String, Any?> ?: emptyMap()
                        DspEngineState.applyGamingConfigMap(args)
                        DspEngineState.persistNativeSnapshot(applicationContext)
                        val svc = SoundForgeService.activeInstance
                        if (svc != null && DspEngineState.serviceRunning) {
                            svc.applyLiveUpdate()
                        } else {
                            DspEngineState.notifyChanged()
                        }
                        SoundForgeTileService.requestUpdate(applicationContext)
                        result.success(DspEngineState.toTelemetryMap())
                    }
                    "runPipelineLatencyTest" -> {
                        val ctx = applicationContext
                        Thread({
                            val res = LatencyBenchmarkEngine.measurePipelineLatency(ctx)
                            mainHandler.post { result.success(res) }
                        }, "SoundForge-PipelineBench").apply {
                            isDaemon = true
                            start()
                        }
                    }
                    "startAcousticLatencyTest" -> {
                        refreshRecordAudioPermissionFlag()
                        if (!DspEngineState.fftPermissionGranted) {
                            result.error("NO_MIC_PERMISSION", "Grant microphone permission first to run acoustic loopback measurement.", null)
                        } else if (LatencyBenchmarkEngine.isAcousticTestRunning()) {
                            result.error("BUSY", "Acoustic latency measurement already running.", null)
                        } else {
                            LatencyBenchmarkEngine.startAcousticLoopback(applicationContext) { res ->
                                mainHandler.post { result.success(res) }
                            }
                        }
                    }
                    "cancelAcousticLatencyTest" -> {
                        LatencyBenchmarkEngine.cancelAcousticTest()
                        result.success(true)
                    }
                    "openBluetoothSettings" -> {
                        try {
                            startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
                            result.success(true)
                        } catch (_: Throwable) {
                            try {
                                startActivity(Intent(Settings.ACTION_SETTINGS))
                                result.success(false)
                            } catch (t: Throwable) {
                                result.error("SETTINGS_FAILED", t.message ?: "Unable to open Bluetooth settings", null)
                            }
                        }
                    }
                    "openSoundSettings" -> {
                        try {
                            startActivity(Intent(Settings.ACTION_SOUND_SETTINGS))
                            result.success(true)
                        } catch (t: Throwable) {
                            result.error("SETTINGS_FAILED", t.message ?: "Unable to open Sound settings", null)
                        }
                    }
                    "openDeveloperOptions" -> {
                        try {
                            startActivity(Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS))
                            result.success(true)
                        } catch (_: Throwable) {
                            try {
                                startActivity(Intent(Settings.ACTION_SETTINGS))
                                result.success(false)
                            } catch (t: Throwable) {
                                result.error("SETTINGS_FAILED", t.message ?: "Unable to open Developer Options", null)
                            }
                        }
                    }
                    "saveAiConfigJson" -> {
                        val json = call.argument<String>("json") ?: ""
                        try {
                            if (json.isBlank()) {
                                clearAiVault()
                            } else {
                                saveEncryptedAiVault(json)
                            }
                            result.success(true)
                        } catch (t: Throwable) {
                            result.error("VAULT_WRITE_ERROR", t.message ?: "Failed to encrypt AI config", null)
                        }
                    }
                    "loadAiConfigJson" -> {
                        try {
                            result.success(loadEncryptedAiVault())
                        } catch (_: Throwable) {
                            // Clear corrupted/unreadable ciphertext (e.g., key invalidated) cleanly
                            clearAiVault()
                            result.success("")
                        }
                    }
                    "clearAiConfigJson" -> {
                        clearAiVault()
                        result.success(true)
                    }
                    "saveAiChatsJson" -> {
                        val json = call.argument<String>("json") ?: "{}"
                        getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                            .edit()
                            .putString(KEY_AI_CHATS, json)
                            .apply()
                        result.success(true)
                    }
                    "loadAiChatsJson" -> {
                        val json = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                            .getString(KEY_AI_CHATS, "")
                        result.success(json)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, TELEMETRY_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    DspEngineState.addListener(stateListener)
                    events?.success(DspEngineState.toTelemetryMap())
                }

                override fun onCancel(arguments: Any?) {
                    DspEngineState.removeListener(stateListener)
                    eventSink = null
                }
            })

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, FFT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    fftSink = events
                    DspEngineState.addFftListener(fftListener)
                }

                override fun onCancel(arguments: Any?) {
                    DspEngineState.removeFftListener(fftListener)
                    fftSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SUPPORT_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInstalledUpiApps" -> {
                        try {
                            val probe = Intent(Intent.ACTION_VIEW, Uri.parse("upi://pay"))
                            val resolved = packageManager.queryIntentActivities(probe, 0)
                            val seen = mutableSetOf<String>()
                            val apps = mutableListOf<Map<String, String>>()
                            for (ri in resolved) {
                                val pkg = ri.activityInfo?.packageName ?: continue
                                if (!seen.add(pkg)) continue
                                val label = ri.loadLabel(packageManager)?.toString()?.trim().orEmpty()
                                apps.add(
                                    mapOf(
                                        "packageName" to pkg,
                                        "label" to if (label.isNotEmpty()) label else pkg,
                                    )
                                )
                            }
                            apps.sortWith(
                                compareBy<Map<String, String>> { app ->
                                    val idx = PREFERRED_UPI_PACKAGES.indexOf(app["packageName"])
                                    if (idx >= 0) idx else PREFERRED_UPI_PACKAGES.size
                                }.thenBy { it["label"]?.lowercase().orEmpty() }
                            )
                            result.success(apps)
                        } catch (t: Throwable) {
                            result.error("UPI_QUERY_FAILED", t.message ?: "Unable to query UPI apps", null)
                        }
                    }
                    "launchUpiPayment" -> {
                        if (pendingUpiResult != null) {
                            result.error("BUSY", "A UPI app request is already open.", null)
                            return@setMethodCallHandler
                        }
                        val rawUri = call.argument<String>("uri")?.trim().orEmpty()
                        val targetPkg = call.argument<String>("packageName")?.trim().orEmpty()
                        val parsed = Uri.parse(rawUri)
                        if (!rawUri.startsWith("upi://pay?") || parsed.scheme != "upi" || parsed.host != "pay") {
                            result.error("INVALID_UPI_URI", "Invalid UPI payment URI.", null)
                            return@setMethodCallHandler
                        }
                        val intent = Intent(Intent.ACTION_VIEW, parsed)
                        if (targetPkg.isNotEmpty()) {
                            val probe = Intent(Intent.ACTION_VIEW, Uri.parse("upi://pay")).apply { setPackage(targetPkg) }
                            val matches = packageManager.queryIntentActivities(probe, 0)
                            if (matches.isEmpty()) {
                                result.error("NO_UPI_APP", "Selected UPI app is not available.", null)
                                return@setMethodCallHandler
                            }
                            intent.setPackage(targetPkg)
                        } else {
                            val matches = packageManager.queryIntentActivities(intent, 0)
                            if (matches.isEmpty()) {
                                result.error("NO_UPI_APP", "No compatible UPI app found on this device.", null)
                                return@setMethodCallHandler
                            }
                        }
                        try {
                            pendingUpiResult = result
                            val launchIntent = if (targetPkg.isNotEmpty()) {
                                intent
                            } else {
                                Intent.createChooser(intent, "Pay with UPI app")
                            }
                            startActivityForResult(launchIntent, REQ_UPI_PAY)
                        } catch (_: ActivityNotFoundException) {
                            pendingUpiResult = null
                            result.error("NO_UPI_APP", "No compatible UPI app found on this device.", null)
                        } catch (t: Throwable) {
                            pendingUpiResult = null
                            result.error("LAUNCH_FAILED", t.message ?: "Unable to launch UPI app.", null)
                        }
                    }
                    "openExternalHttpsUrl" -> {
                        val rawUrl = call.argument<String>("url")?.trim().orEmpty()
                        val parsed = Uri.parse(rawUrl)
                        val scheme = parsed.scheme?.lowercase().orEmpty()
                        val host = parsed.host?.lowercase().orEmpty()
                        if (scheme != "https" || host !in ALLOWED_SUPPORT_HOSTS || parsed.userInfo != null) {
                            result.error("INVALID_URL", "Unsupported external support URL.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val viewIntent = Intent(Intent.ACTION_VIEW, parsed).apply {
                                addCategory(Intent.CATEGORY_BROWSABLE)
                            }
                            startActivity(viewIntent)
                            result.success(true)
                        } catch (_: ActivityNotFoundException) {
                            result.error("NO_BROWSER", "No browser app found to open this link.", null)
                        } catch (t: Throwable) {
                            result.error("LAUNCH_FAILED", t.message ?: "Unable to open browser.", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_RECORD_AUDIO) {
            refreshRecordAudioPermissionFlag()
            val pending = pendingAudioPermResult
            pendingAudioPermResult = null
            pending?.success(DspEngineState.fftPermissionGranted)
            DspEngineState.notifyChanged()
        } else if (requestCode == REQ_BLUETOOTH_CONNECT) {
            refreshRecordAudioPermissionFlag()
            val pending = pendingBtPermResult
            pendingBtPermResult = null
            pending?.success(DspEngineState.bluetoothConnectPermissionGranted)
            DspEngineState.notifyChanged()
        }
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) {
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    REQ_POST_NOTIFICATIONS
                )
            }
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_PICK_TEXT_FILE) {
            val pending = pendingPickResult ?: return
            pendingPickResult = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                pending.success(null)
                return
            }
            val uri: Uri = data.data!!
            try {
                val bytes = contentResolver.openInputStream(uri)?.use { stream ->
                    val buffer = ByteArray(MAX_IMPORT_BYTES + 1)
                    var total = 0
                    while (total < buffer.size) {
                        val read = stream.read(buffer, total, buffer.size - total)
                        if (read <= 0) break
                        total += read
                    }
                    if (total > MAX_IMPORT_BYTES) {
                        throw IllegalArgumentException("Preset file exceeds 512 KB maximum size.")
                    }
                    buffer.copyOf(total)
                }
                pending.success(bytes?.toString(Charsets.UTF_8))
            } catch (t: Throwable) {
                pending.error("READ_ERROR", t.message, null)
            }
        } else if (requestCode == REQ_EXPORT_TEXT_FILE) {
            val pending = pendingExportResult ?: return
            val content = pendingExportContent ?: ""
            pendingExportResult = null
            pendingExportContent = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                pending.success(false)
                return
            }
            val uri: Uri = data.data!!
            try {
                contentResolver.openOutputStream(uri)?.use { out ->
                    out.write(content.toByteArray(Charsets.UTF_8))
                }
                pending.success(true)
            } catch (t: Throwable) {
                pending.error("WRITE_ERROR", t.message, null)
            }
        } else if (requestCode == REQ_UPI_PAY) {
            val pending = pendingUpiResult ?: return
            pendingUpiResult = null
            val rawResponse = data?.getStringExtra("response").orEmpty()
            val statusMatch = Regex("""(?:^|&)Status=([A-Za-z_]+)""", RegexOption.IGNORE_CASE).find(rawResponse)
            val cleanStatus = statusMatch?.groupValues?.getOrNull(1)?.uppercase()?.take(24).orEmpty()
            // Never mark direct client-side UPI intent callbacks as verified/successful.
            val outcome = when {
                cleanStatus == "FAILURE" || cleanStatus == "FAILED" -> "failed"
                resultCode == Activity.RESULT_CANCELED && (cleanStatus.isEmpty() || cleanStatus == "CANCEL" || cleanStatus == "CANCELLED") -> "returned_cancelled"
                else -> "pending_unverified"
            }
            pending.success(
                mapOf(
                    "outcome" to outcome,
                    "verified" to false,
                    "upiResponseStatus" to cleanStatus,
                )
            )
        }
    }

    override fun onDestroy() {
        LatencyBenchmarkEngine.cancelAcousticTest()
        pendingBtPermResult = null
        pendingUpiResult = null
        DspEngineState.removeListener(stateListener)
        DspEngineState.removeFftListener(fftListener)
        super.onDestroy()
    }

    private fun getOrCreateAiVaultKey(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = ks.getEntry(AI_KEYSTORE_ALIAS, null) as? KeyStore.SecretKeyEntry
        if (existing != null) return existing.secretKey

        val keyGen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        val spec = KeyGenParameterSpec.Builder(
            AI_KEYSTORE_ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        keyGen.init(spec)
        return keyGen.generateKey()
    }

    private fun saveEncryptedAiVault(plainJson: String) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, getOrCreateAiVaultKey())
        val encrypted = cipher.doFinal(plainJson.toByteArray(Charsets.UTF_8))
        getSharedPreferences(PREFS_AI_VAULT, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_AI_IV, Base64.encodeToString(cipher.iv, Base64.NO_WRAP))
            .putString(KEY_AI_CIPHER, Base64.encodeToString(encrypted, Base64.NO_WRAP))
            .apply()
    }

    private fun loadEncryptedAiVault(): String {
        val prefs = getSharedPreferences(PREFS_AI_VAULT, Context.MODE_PRIVATE)
        val ivB64 = prefs.getString(KEY_AI_IV, null) ?: return ""
        val cipherB64 = prefs.getString(KEY_AI_CIPHER, null) ?: return ""
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val entry = ks.getEntry(AI_KEYSTORE_ALIAS, null) as? KeyStore.SecretKeyEntry ?: return ""
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, entry.secretKey, GCMParameterSpec(128, Base64.decode(ivB64, Base64.NO_WRAP)))
        val plain = cipher.doFinal(Base64.decode(cipherB64, Base64.NO_WRAP))
        return String(plain, Charsets.UTF_8)
    }

    private fun clearAiVault() {
        getSharedPreferences(PREFS_AI_VAULT, Context.MODE_PRIVATE).edit().clear().apply()
    }
}
