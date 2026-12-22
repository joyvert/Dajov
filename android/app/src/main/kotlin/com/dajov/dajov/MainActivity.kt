package com.dajov.dajov

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.audiofx.DynamicsProcessing
import android.media.audiofx.LoudnessEnhancer
import android.net.ConnectivityManager
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceActivity() {
    private val updaterChannel = "com.dajov/updater"
    private val backgroundChannelName = "com.dajov/background"
    private var backgroundChannel: MethodChannel? = null

    private var audioManager: AudioManager? = null
    private var audioFocusRequest: AudioFocusRequest? = null
    private var hasAudioFocus = false
    private var wifiLock: WifiManager.WifiLock? = null
    private var noisyReceiverRegistered = false
    private var audioDeviceCallback: AudioDeviceCallback? = null
    private var dynamicsProcessing: DynamicsProcessing? = null
    private var loudnessEnhancer: LoudnessEnhancer? = null
    private var nativeLimiterActive = false
    private var highVolumeModeEnabled = true

    private val focusChangeListener = AudioManager.OnAudioFocusChangeListener { focusChange ->
        when (focusChange) {
            AudioManager.AUDIOFOCUS_LOSS -> {
                hasAudioFocus = false
                disableAndReleaseNativeAudioLimiter()
                backgroundChannel?.invokeMethod("onAudioInterruption", "pause")
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                backgroundChannel?.invokeMethod("onAudioInterruption", "pause_transient")
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                backgroundChannel?.invokeMethod("onAudioInterruption", "duck")
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                hasAudioFocus = true
                enableNativeAudioLimiter()
                backgroundChannel?.invokeMethod("onAudioInterruption", "gain")
            }
        }
    }

    private val becomingNoisyReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) {
                backgroundChannel?.invokeMethod("onAudioInterruption", "pause")
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableHighRefreshRate()
        requestNotificationPermissionIfNeeded()
    }

    private fun enableHighRefreshRate() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        try {
            val activeDisplay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                display
            } else {
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay
            } ?: return
            val currentMode = activeDisplay.mode
            val bestMode = activeDisplay.supportedModes
                .filter {
                    it.physicalWidth == currentMode.physicalWidth &&
                        it.physicalHeight == currentMode.physicalHeight
                }
                .maxByOrNull { it.refreshRate } ?: return
            if (bestMode.modeId != currentMode.modeId) {
                val params = window.attributes
                params.preferredDisplayModeId = bestMode.modeId
                window.attributes = params
            }
        } catch (_: Exception) {
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, updaterChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "installApk") {
                    val path = call.argument<String>("path")
                    if (path.isNullOrBlank()) {
                        result.error("INVALID_PATH", "Ruta de APK inválida", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val status = launchApkInstaller(File(path))
                        result.success(status)
                    } catch (e: Exception) {
                        result.error("INSTALL_ERROR", e.message ?: "No se pudo abrir el instalador", null)
                    }
                } else if (call.method == "openAuthUrl") {
                    val url = call.argument<String>("url")
                    if (url.isNullOrBlank()) {
                        result.error("INVALID_URL", "URL inválida", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success("opened")
                    } catch (e: Exception) {
                        result.error("OPEN_ERROR", e.message ?: "No se pudo abrir el navegador", null)
                    }
                } else {
                    result.notImplemented()
                }
            }

        val bgChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, backgroundChannelName)
        backgroundChannel = bgChannel
        val mainHandler = Handler(Looper.getMainLooper())
        DajovMediaPlaybackService.onMediaActionListener = { action, positionMs ->
            mainHandler.post {
                bgChannel.invokeMethod(
                    "onMediaAction",
                    mapOf("action" to action, "positionMs" to positionMs)
                )
            }
        }
        bgChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "moveToBackground" -> {
                    val moved = moveTaskToBack(true)
                    result.success(moved)
                }
                "requestNotificationPermission" -> {
                    requestNotificationPermissionIfNeeded()
                    result.success(areNotificationsEnabled())
                }
                "areNotificationsEnabled" -> {
                    result.success(areNotificationsEnabled())
                }
                "areHeadphonesConnected" -> {
                    result.success(areHeadphonesConnected())
                }
                "isMeteredNetwork" -> {
                    result.success(isMeteredNetwork())
                }
                "isNativeAudioLimiterActive" -> {
                    result.success(nativeLimiterActive)
                }
                "setHighVolumeMode" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: true
                    highVolumeModeEnabled = enabled
                    if (hasAudioFocus) {
                        if (enabled) {
                            disableAndReleaseNativeAudioLimiter()
                            enableNativeAudioLimiter()
                        } else {
                            disableAndReleaseNativeAudioLimiter()
                        }
                    }
                    result.success(true)
                }
                "openNotificationSettings" -> {
                    openNotificationSettings()
                    result.success(true)
                }
                "setPlaybackActive" -> {
                    val active = call.argument<Boolean>("active") ?: false
                    if (active) {
                        acquirePlaybackLocksAndFocus()
                    } else {
                        releasePlaybackLocksAndFocus()
                    }
                    result.success(true)
                }
                "updateMediaNotification" -> {
                    val title = call.argument<String>("title") ?: "Dajov"
                    val artist = call.argument<String>("artist") ?: ""
                    val album = call.argument<String>("album") ?: "Dajov"
                    val artworkUrl = call.argument<String>("artworkUrl")
                    val durationMs = (call.argument<Number>("durationMs") ?: 0).toLong()
                    val positionMs = (call.argument<Number>("positionMs") ?: 0).toLong()
                    val isPlaying = call.argument<Boolean>("isPlaying") ?: false
                    val isBuffering = call.argument<Boolean>("isBuffering") ?: false
                    if (isPlaying) {
                        acquirePlaybackLocksAndFocus()
                    }
                    DajovMediaPlaybackService.updateState(
                        context = applicationContext,
                        title = title,
                        artist = artist,
                        album = album,
                        artworkUrl = artworkUrl,
                        durationMs = durationMs,
                        positionMs = positionMs,
                        isPlaying = isPlaying,
                        isBuffering = isBuffering
                    )
                    result.success(true)
                }
                "stopMediaNotification" -> {
                    releasePlaybackLocksAndFocus()
                    DajovMediaPlaybackService.stopPlaybackService(applicationContext)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        registerAudioDeviceMonitor()
    }

    private fun isMeteredNetwork(): Boolean {
        return try {
            val cm = applicationContext.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            cm?.isActiveNetworkMetered ?: false
        } catch (_: Exception) {
            false
        }
    }

    private fun enableNativeAudioLimiter() {
        if (!highVolumeModeEnabled) {
            disableAndReleaseNativeAudioLimiter()
            return
        }
        try {
            if (dynamicsProcessing != null) {
                dynamicsProcessing?.enabled = true
                nativeLimiterActive = true
                backgroundChannel?.invokeMethod("onNativeLimiterChanged", true)
                return
            }
            if (loudnessEnhancer != null) {
                loudnessEnhancer?.enabled = true
                nativeLimiterActive = true
                backgroundChannel?.invokeMethod("onNativeLimiterChanged", true)
                return
            }

            // Nota técnica: libmpv (ao=opensles) gestiona su propia sesión interna de audio y
            // muchos dispositivos Bluetooth A2DP ignoran efectos en la sesión global 0.
            // Por ello la ganancia principal (+5.8 dB) se entrega siempre dentro de libmpv
            // (float32), y aquí adjuntamos DynamicsProcessing con prioridad máxima como
            // limitador Brickwall transparente (-0.8 dB, ratio 10:1) para proteger picos en
            // parlantes y dispositivos donde Android sí honra la sesión 0, sin doble boost.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                var initialized = false
                try {
                    val mbcConfig = DynamicsProcessing.Config.Builder(
                        DynamicsProcessing.VARIANT_FAVOR_FREQUENCY_RESOLUTION,
                        2,
                        false, 0,
                        true, 3,
                        false, 0,
                        true
                    ).build()
                    mbcConfig.setInputGainAllChannelsTo(0.0f)

                    // Nivelación dinámica suave de 3 bandas + Limitador Brickwall (-0.8 dB)
                    val lowBand = DynamicsProcessing.MbcBand(
                        true, 200.0f, 8.0f, 110.0f, 2.2f, -14.0f, 5.0f, -65.0f, 1.0f, 0.0f, 0.6f
                    )
                    val midBand = DynamicsProcessing.MbcBand(
                        true, 4000.0f, 5.0f, 85.0f, 1.8f, -15.0f, 5.0f, -65.0f, 1.0f, 0.0f, 0.6f
                    )
                    val highBand = DynamicsProcessing.MbcBand(
                        true, 20000.0f, 3.0f, 60.0f, 2.0f, -15.0f, 5.0f, -65.0f, 1.0f, 0.0f, 0.5f
                    )
                    mbcConfig.setMbcBandAllChannelsTo(0, lowBand)
                    mbcConfig.setMbcBandAllChannelsTo(1, midBand)
                    mbcConfig.setMbcBandAllChannelsTo(2, highBand)

                    val limiter = DynamicsProcessing.Limiter(
                        true, true, 0, 1.0f, 45.0f, 10.0f, -0.8f, 0.0f
                    )
                    mbcConfig.setLimiterAllChannelsTo(limiter)

                    val dp = DynamicsProcessing(Int.MAX_VALUE, 0, mbcConfig)
                    dp.enabled = true
                    dynamicsProcessing = dp
                    nativeLimiterActive = true
                    initialized = true
                } catch (_: Throwable) {
                    initialized = false
                }

                if (!initialized) {
                    val limConfig = DynamicsProcessing.Config.Builder(
                        DynamicsProcessing.VARIANT_FAVOR_FREQUENCY_RESOLUTION,
                        2,
                        false, 0,
                        false, 0,
                        false, 0,
                        true
                    ).build()
                    limConfig.setInputGainAllChannelsTo(0.0f)
                    val limiter = DynamicsProcessing.Limiter(
                        true, true, 0, 1.0f, 45.0f, 10.0f, -0.8f, 0.0f
                    )
                    limConfig.setLimiterAllChannelsTo(limiter)
                    val dp = DynamicsProcessing(Int.MAX_VALUE, 0, limConfig)
                    dp.enabled = true
                    dynamicsProcessing = dp
                    nativeLimiterActive = true
                }
            } else {
                val le = LoudnessEnhancer(0)
                le.setTargetGain(200)
                le.enabled = true
                loudnessEnhancer = le
                nativeLimiterActive = true
            }
            backgroundChannel?.invokeMethod("onNativeLimiterChanged", nativeLimiterActive)
        } catch (_: Throwable) {
            nativeLimiterActive = false
            backgroundChannel?.invokeMethod("onNativeLimiterChanged", false)
        }
    }

    private fun disableAndReleaseNativeAudioLimiter() {
        try {
            dynamicsProcessing?.enabled = false
            dynamicsProcessing?.release()
        } catch (_: Throwable) {
        }
        dynamicsProcessing = null

        try {
            loudnessEnhancer?.enabled = false
            loudnessEnhancer?.release()
        } catch (_: Throwable) {
        }
        loudnessEnhancer = null

        if (nativeLimiterActive) {
            nativeLimiterActive = false
            backgroundChannel?.invokeMethod("onNativeLimiterChanged", false)
        }
    }

    private fun areHeadphonesConnected(): Boolean {
        return try {
            val manager = audioManager ?: (applicationContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager).also {
                audioManager = it
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val devices = manager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
                devices.any { dev ->
                    when (dev.type) {
                        AudioDeviceInfo.TYPE_WIRED_HEADSET,
                        AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
                        AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
                        AudioDeviceInfo.TYPE_BLUETOOTH_SCO,
                        AudioDeviceInfo.TYPE_USB_HEADSET -> true
                        26 /* AudioDeviceInfo.TYPE_BLE_HEADSET */ -> true
                        else -> false
                    }
                }
            } else {
                @Suppress("DEPRECATION")
                manager.isWiredHeadsetOn || manager.isBluetoothA2dpOn
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun registerAudioDeviceMonitor() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || audioDeviceCallback != null) return
        try {
            val manager = audioManager ?: (applicationContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager).also {
                audioManager = it
            }
            val mainHandler = Handler(Looper.getMainLooper())
            val callback = object : AudioDeviceCallback() {
                override fun onAudioDevicesAdded(addedDevices: Array<out AudioDeviceInfo>?) {
                    backgroundChannel?.invokeMethod("onHeadphonesChanged", areHeadphonesConnected())
                }

                override fun onAudioDevicesRemoved(removedDevices: Array<out AudioDeviceInfo>?) {
                    backgroundChannel?.invokeMethod("onHeadphonesChanged", areHeadphonesConnected())
                }
            }
            audioDeviceCallback = callback
            manager.registerAudioDeviceCallback(callback, mainHandler)
        } catch (_: Exception) {
        }
    }

    private fun areNotificationsEnabled(): Boolean {
        val enabled = NotificationManagerCompat.from(this).areNotificationsEnabled()
        if (!enabled) return false
        if (Build.VERSION.SDK_INT >= 33) {
            return ContextCompat.checkSelfPermission(
                this,
                "android.permission.POST_NOTIFICATIONS"
            ) == PackageManager.PERMISSION_GRANTED
        }
        return true
    }

    private fun openNotificationSettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            }
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:$packageName")
            }
        }
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intent)
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= 33) {
            val permission = "android.permission.POST_NOTIFICATIONS"
            if (ContextCompat.checkSelfPermission(this, permission) != PackageManager.PERMISSION_GRANTED) {
                ActivityCompat.requestPermissions(this, arrayOf(permission), 1001)
            }
        }
    }

    private fun acquirePlaybackLocksAndFocus() {
        requestNotificationPermissionIfNeeded()
        try {
            val manager = audioManager ?: (applicationContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager).also {
                audioManager = it
            }
            if (!hasAudioFocus) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val attrs = AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                    val req = audioFocusRequest ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                        .setAudioAttributes(attrs)
                        .setAcceptsDelayedFocusGain(true)
                        .setOnAudioFocusChangeListener(focusChangeListener)
                        .build()
                        .also { audioFocusRequest = it }
                    val res = manager.requestAudioFocus(req)
                    hasAudioFocus = (res == AudioManager.AUDIOFOCUS_REQUEST_GRANTED)
                } else {
                    @Suppress("DEPRECATION")
                    val res = manager.requestAudioFocus(
                        focusChangeListener,
                        AudioManager.STREAM_MUSIC,
                        AudioManager.AUDIOFOCUS_GAIN
                    )
                    hasAudioFocus = (res == AudioManager.AUDIOFOCUS_REQUEST_GRANTED)
                }
            }
        } catch (_: Exception) {
        }

        try {
            if (!noisyReceiverRegistered) {
                applicationContext.registerReceiver(
                    becomingNoisyReceiver,
                    IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
                )
                noisyReceiverRegistered = true
            }
        } catch (_: Exception) {
        }

        try {
            if (wifiLock == null) {
                val wifiManager = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
                val lockMode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    WifiManager.WIFI_MODE_FULL_LOW_LATENCY
                } else {
                    @Suppress("DEPRECATION")
                    WifiManager.WIFI_MODE_FULL_HIGH_PERF
                }
                wifiLock = wifiManager?.createWifiLock(lockMode, "Dajov:MediaPlaybackWifiLock")?.apply {
                    setReferenceCounted(false)
                }
            }
            if (wifiLock?.isHeld == false) {
                wifiLock?.acquire()
            }
        } catch (_: Exception) {
        }

        enableNativeAudioLimiter()
    }

    private fun releasePlaybackLocksAndFocus() {
        disableAndReleaseNativeAudioLimiter()
        try {
            if (noisyReceiverRegistered) {
                applicationContext.unregisterReceiver(becomingNoisyReceiver)
                noisyReceiverRegistered = false
            }
        } catch (_: Exception) {
        }

        try {
            if (wifiLock?.isHeld == true) {
                wifiLock?.release()
            }
        } catch (_: Exception) {
        }

        try {
            val manager = audioManager
            if (manager != null && hasAudioFocus) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    audioFocusRequest?.let { manager.abandonAudioFocusRequest(it) }
                } else {
                    @Suppress("DEPRECATION")
                    manager.abandonAudioFocus(focusChangeListener)
                }
                hasAudioFocus = false
            }
        } catch (_: Exception) {
        }
    }

    override fun onDestroy() {
        disableAndReleaseNativeAudioLimiter()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            audioDeviceCallback?.let { cb ->
                try {
                    audioManager?.unregisterAudioDeviceCallback(cb)
                } catch (_: Exception) {
                }
            }
            audioDeviceCallback = null
        }
        if (!isChangingConfigurations && !hasAudioFocus) {
            releasePlaybackLocksAndFocus()
        }
        super.onDestroy()
    }

    private fun launchApkInstaller(apkFile: File): String {
        if (!apkFile.exists()) {
            throw IllegalStateException("No se encontró el archivo APK descargado.")
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !packageManager.canRequestPackageInstalls()
        ) {
            val settingsIntent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName")
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(settingsIntent)
            return "permission_required"
        }

        val apkUri = FileProvider.getUriForFile(
            this,
            "$packageName.updater.fileprovider",
            apkFile
        )

        val installIntent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(apkUri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivity(installIntent)
        return "started"
    }
}
