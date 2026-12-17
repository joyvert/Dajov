package com.dajov.dajov

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.drawable.Icon
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import androidx.core.content.ContextCompat
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

class DajovMediaPlaybackService : Service() {

    companion object {
        const val CHANNEL_ID = "dajov_media_playback_channel_v1"
        const val NOTIFICATION_ID = 4201

        const val ACTION_UPDATE = "com.dajov.action.UPDATE"
        const val ACTION_PREVIOUS = "com.dajov.action.PREVIOUS"
        const val ACTION_PLAY_PAUSE = "com.dajov.action.PLAY_PAUSE"
        const val ACTION_NEXT = "com.dajov.action.NEXT"
        const val ACTION_STOP = "com.dajov.action.STOP"

        @Volatile
        var instance: DajovMediaPlaybackService? = null

        @Volatile
        var onMediaActionListener: ((action: String, positionMs: Long) -> Unit)? = null

        @Volatile
        private var currentTitle: String = "Dajov"

        @Volatile
        private var currentArtist: String = ""

        @Volatile
        private var currentAlbum: String = "Dajov"

        @Volatile
        private var currentArtworkUrl: String? = null

        @Volatile
        private var currentDurationMs: Long = 0L

        @Volatile
        private var currentPositionMs: Long = 0L

        @Volatile
        private var currentIsPlaying: Boolean = false

        @Volatile
        private var currentIsBuffering: Boolean = false

        fun updateState(
            context: Context,
            title: String,
            artist: String,
            album: String,
            artworkUrl: String?,
            durationMs: Long,
            positionMs: Long,
            isPlaying: Boolean,
            isBuffering: Boolean
        ) {
            currentTitle = title.ifBlank { "Dajov" }
            currentArtist = artist
            currentAlbum = album.ifBlank { "Dajov" }
            currentArtworkUrl = artworkUrl
            currentDurationMs = durationMs.coerceAtLeast(0L)
            currentPositionMs = positionMs.coerceAtLeast(0L)
            currentIsPlaying = isPlaying
            currentIsBuffering = isBuffering

            val running = instance
            if (running != null) {
                running.applyCurrentState()
                return
            }

            if (isPlaying || isBuffering) {
                val intent = Intent(context.applicationContext, DajovMediaPlaybackService::class.java).apply {
                    action = ACTION_UPDATE
                }
                try {
                    ContextCompat.startForegroundService(context.applicationContext, intent)
                } catch (_: Exception) {
                    try {
                        context.applicationContext.startService(intent)
                    } catch (_: Exception) {
                    }
                }
            }
        }

        fun stopPlaybackService(context: Context) {
            currentIsPlaying = false
            currentIsBuffering = false
            val running = instance
            if (running != null) {
                running.stopAndClear()
            } else {
                try {
                    context.applicationContext.stopService(
                        Intent(context.applicationContext, DajovMediaPlaybackService::class.java)
                    )
                } catch (_: Exception) {
                }
            }
        }
    }

    private lateinit var mediaSession: MediaSession
    private lateinit var notificationManager: NotificationManager
    private var wakeLock: PowerManager.WakeLock? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val artExecutor = Executors.newSingleThreadExecutor()

    private var cachedArtUrl: String? = null
    private var cachedArtBitmap: Bitmap? = null
    private var isInForeground: Boolean = false

    override fun onCreate() {
        super.onCreate()
        instance = this
        notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        ensureNotificationChannel()

        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = powerManager.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "Dajov:MediaPlaybackWakeLock"
        ).apply {
            setReferenceCounted(false)
        }

        mediaSession = MediaSession(this, "DajovMediaSession").apply {
            setCallback(object : MediaSession.Callback() {
                override fun onPlay() {
                    dispatchAction("play", -1L)
                }

                override fun onPause() {
                    dispatchAction("pause", -1L)
                }

                override fun onSkipToNext() {
                    dispatchAction("next", -1L)
                }

                override fun onSkipToPrevious() {
                    dispatchAction("previous", -1L)
                }

                override fun onSeekTo(pos: Long) {
                    currentPositionMs = pos.coerceAtLeast(0L)
                    applyPlaybackStateOnly()
                    dispatchAction("seek", currentPositionMs)
                }

                override fun onStop() {
                    dispatchAction("stop", -1L)
                    stopAndClear()
                }
            })
            isActive = true
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_PREVIOUS -> dispatchAction("previous", -1L)
            ACTION_PLAY_PAUSE -> dispatchAction("playPause", -1L)
            ACTION_NEXT -> dispatchAction("next", -1L)
            ACTION_STOP -> {
                dispatchAction("stop", -1L)
                stopAndClear()
                return START_NOT_STICKY
            }
            else -> applyCurrentState()
        }
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        if (!currentIsPlaying) {
            stopAndClear()
        }
        super.onTaskRemoved(rootIntent)
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        releaseWakeLock()
        try {
            mediaSession.isActive = false
            mediaSession.release()
        } catch (_: Exception) {
        }
        artExecutor.shutdownNow()
        instance = null
        isInForeground = false
        super.onDestroy()
    }

    private fun dispatchAction(action: String, positionMs: Long) {
        mainHandler.post {
            onMediaActionListener?.invoke(action, positionMs)
        }
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val existing = notificationManager.getNotificationChannel(CHANNEL_ID)
            if (existing == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "Reproductor Dajov",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Controles de reproducción en barra de notificaciones y pantalla de bloqueo"
                    setShowBadge(false)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                }
                notificationManager.createNotificationChannel(channel)
            }
        }
    }

    private fun applyCurrentState() {
        mainHandler.post {
            if (instance == null) return@post

            if (currentIsPlaying) {
                acquireWakeLock()
            } else {
                releaseWakeLock()
            }

            if (!mediaSession.isActive) {
                mediaSession.isActive = true
            }

            val artUrl = currentArtworkUrl
            if (artUrl.isNullOrBlank()) {
                cachedArtUrl = null
                cachedArtBitmap = null
            } else if (artUrl != cachedArtUrl) {
                cachedArtUrl = artUrl
                cachedArtBitmap = null
                fetchArtworkAsync(artUrl)
            }

            applyMetadataAndNotification()
        }
    }

    private fun applyPlaybackStateOnly() {
        val stateCode = when {
            currentIsPlaying -> PlaybackState.STATE_PLAYING
            currentIsBuffering -> PlaybackState.STATE_BUFFERING
            else -> PlaybackState.STATE_PAUSED
        }
        val speed = if (currentIsPlaying) 1.0f else 0.0f
        val actions = PlaybackState.ACTION_PLAY or
            PlaybackState.ACTION_PAUSE or
            PlaybackState.ACTION_PLAY_PAUSE or
            PlaybackState.ACTION_SKIP_TO_PREVIOUS or
            PlaybackState.ACTION_SKIP_TO_NEXT or
            PlaybackState.ACTION_SEEK_TO or
            PlaybackState.ACTION_STOP

        val playbackState = PlaybackState.Builder()
            .setActions(actions)
            .setState(stateCode, currentPositionMs, speed, SystemClock.elapsedRealtime())
            .build()
        mediaSession.setPlaybackState(playbackState)
    }

    private fun applyMetadataAndNotification() {
        val metaBuilder = MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, currentTitle)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, currentArtist)
            .putString(MediaMetadata.METADATA_KEY_ALBUM, currentAlbum)

        if (currentDurationMs > 0L) {
            metaBuilder.putLong(MediaMetadata.METADATA_KEY_DURATION, currentDurationMs)
        }
        cachedArtBitmap?.let { bmp ->
            metaBuilder.putBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART, bmp)
            metaBuilder.putBitmap(MediaMetadata.METADATA_KEY_ART, bmp)
        }
        mediaSession.setMetadata(metaBuilder.build())
        applyPlaybackStateOnly()

        val notification = buildMediaNotification()
        if (!isInForeground) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    startForeground(
                        NOTIFICATION_ID,
                        notification,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
                    )
                } else {
                    startForeground(NOTIFICATION_ID, notification)
                }
                isInForeground = true
            } catch (_: Exception) {
                try {
                    notificationManager.notify(NOTIFICATION_ID, notification)
                } catch (_: Exception) {
                }
            }
        } else {
            try {
                notificationManager.notify(NOTIFICATION_ID, notification)
            } catch (_: Exception) {
            }
        }
    }

    private fun buildMediaNotification(): Notification {
        val openAppIntent = Intent(this, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val immutableFlag = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val contentPendingIntent = PendingIntent.getActivity(this, 100, openAppIntent, immutableFlag)

        val prevPendingIntent = buildServiceActionIntent(ACTION_PREVIOUS, 101)
        val playPausePendingIntent = buildServiceActionIntent(ACTION_PLAY_PAUSE, 102)
        val nextPendingIntent = buildServiceActionIntent(ACTION_NEXT, 103)

        val playPauseIcon = if (currentIsPlaying) R.drawable.ic_notif_pause else R.drawable.ic_notif_play
        val playPauseLabel = if (currentIsPlaying) "Pausar" else "Reproducir"

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        val mediaStyle = Notification.MediaStyle()
            .setMediaSession(mediaSession.sessionToken)
            .setShowActionsInCompactView(0, 1, 2)

        builder
            .setSmallIcon(R.drawable.ic_stat_dajov)
            .setContentTitle(currentTitle)
            .setContentText(currentArtist)
            .setSubText(currentAlbum)
            .setContentIntent(contentPendingIntent)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(currentIsPlaying)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setColor(0xFFFF5E00.toInt())
            .addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(this, R.drawable.ic_notif_prev),
                    "Anterior",
                    prevPendingIntent
                ).build()
            )
            .addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(this, playPauseIcon),
                    playPauseLabel,
                    playPausePendingIntent
                ).build()
            )
            .addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(this, R.drawable.ic_notif_next),
                    "Siguiente",
                    nextPendingIntent
                ).build()
            )
            .setStyle(mediaStyle)

        cachedArtBitmap?.let { bmp ->
            builder.setLargeIcon(bmp)
        }

        return builder.build()
    }

    private fun buildServiceActionIntent(action: String, requestCode: Int): PendingIntent {
        val intent = Intent(this, DajovMediaPlaybackService::class.java).apply {
            this.action = action
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getService(this, requestCode, intent, flags)
    }

    private fun fetchArtworkAsync(urlString: String) {
        artExecutor.execute {
            val bitmap = downloadScaledBitmap(urlString)
            if (bitmap != null) {
                mainHandler.post {
                    if (instance != null && cachedArtUrl == urlString) {
                        cachedArtBitmap = bitmap
                        applyMetadataAndNotification()
                    }
                }
            }
        }
    }

    private fun downloadScaledBitmap(urlString: String): Bitmap? {
        var connection: HttpURLConnection? = null
        return try {
            val url = URL(urlString)
            connection = (url.openConnection() as HttpURLConnection).apply {
                connectTimeout = 7000
                readTimeout = 7000
                doInput = true
                setRequestProperty("User-Agent", "Mozilla/5.0 (Linux; Android 14)")
                connect()
            }
            if (connection.responseCode !in 200..299) return null
            val raw = connection.inputStream.use { BitmapFactory.decodeStream(it) } ?: return null
            val maxDim = 512
            if (raw.width <= maxDim && raw.height <= maxDim) {
                raw
            } else {
                val scale = minOf(maxDim.toFloat() / raw.width, maxDim.toFloat() / raw.height)
                val targetW = (raw.width * scale).toInt().coerceAtLeast(1)
                val targetH = (raw.height * scale).toInt().coerceAtLeast(1)
                val scaled = Bitmap.createScaledBitmap(raw, targetW, targetH, true)
                if (scaled != raw) raw.recycle()
                scaled
            }
        } catch (_: Exception) {
            null
        } finally {
            connection?.disconnect()
        }
    }

    private fun stopAndClear() {
        mainHandler.post {
            releaseWakeLock()
            try {
                mediaSession.isActive = false
            } catch (_: Exception) {
            }
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    stopForeground(STOP_FOREGROUND_REMOVE)
                } else {
                    @Suppress("DEPRECATION")
                    stopForeground(true)
                }
            } catch (_: Exception) {
            }
            try {
                notificationManager.cancel(NOTIFICATION_ID)
            } catch (_: Exception) {
            }
            isInForeground = false
            stopSelf()
        }
    }

    private fun acquireWakeLock() {
        try {
            if (wakeLock?.isHeld == false) {
                wakeLock?.acquire()
            }
        } catch (_: Exception) {
        }
    }

    private fun releaseWakeLock() {
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Exception) {
        }
    }
}
