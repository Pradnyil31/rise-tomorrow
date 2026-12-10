package com.risetomorrow.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Log
import androidx.core.app.NotificationCompat

class AppBlockerForegroundService : Service() {

    companion object {
        const val ACTION_START = "START_BLOCKING"
        const val ACTION_STOP = "STOP_BLOCKING"
        const val ACTION_STOP_NO_LOG = "STOP_BLOCKING_NO_LOG"
        const val ACTION_OVERRIDE = "OVERRIDE_PACKAGE"
        const val EXTRA_PACKAGES = "blocked_packages"
        const val EXTRA_STRICT = "strict_mode"
        const val EXTRA_DURATION_MINUTES = "duration_minutes"
        const val EXTRA_SESSION_NAME = "session_name"
        const val EXTRA_OVERRIDE_PKG = "override_pkg"
        const val EXTRA_OVERRIDE_MINUTES = "override_minutes"
        const val CHANNEL_ID = "app_blocker_channel"
        const val NOTIFICATION_ID = 7777
        const val POLL_INTERVAL_MS = 500L
        const val KEY_ACTIVE_START_MS = "active_block_start_ms"
        const val KEY_ACTIVE_SESSION_NAME = "active_block_session_name"
        const val KEY_PENDING_SESSIONS = "pending_blocker_sessions"

        @Volatile var isRunning = false
            private set
    }

    private val handler = Handler(Looper.getMainLooper())
    private val blockedPackages = mutableSetOf<String>()
    private val overrideUntil = mutableMapOf<String, Long>()
    private var strictMode = false
    private var skipLogOnDestroy = false
    private var lastForegroundPkg: String? = null

    private val autoStopRunnable = Runnable {
        Log.d("AppBlocker", "Quick block duration elapsed, stopping.")
        stopSelf()
    }

    private val pollRunnable = object : Runnable {
        override fun run() {
            if (!isRunning) return
            checkForegroundApp()
            handler.postDelayed(this, POLL_INTERVAL_MS)
        }
    }

    // ─── Lifecycle ───────────────────────────────────────────────────────────

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                val packages = intent.getStringArrayListExtra(EXTRA_PACKAGES) ?: arrayListOf()
                strictMode = intent.getBooleanExtra(EXTRA_STRICT, false)
                val durationMinutes = intent.getIntExtra(EXTRA_DURATION_MINUTES, 0)
                val sessionName = intent.getStringExtra(EXTRA_SESSION_NAME)
                    ?: if (durationMinutes > 0) "Quick Block (${durationMinutes}m)" else "App Shield Focus"
                skipLogOnDestroy = false
                blockedPackages.clear()
                blockedPackages.addAll(packages)
                lastForegroundPkg = null
                Log.d("AppBlocker", "Blocking (strict=$strictMode, mins=$durationMinutes): $blockedPackages")

                val prefs = AppBlockerScheduleManager.getDeviceContext(this)
                    .getSharedPreferences(AppBlockerScheduleManager.PREFS_NAME, Context.MODE_PRIVATE)
                if (!isRunning || prefs.getLong(KEY_ACTIVE_START_MS, 0L) == 0L) {
                    prefs.edit()
                        .putLong(KEY_ACTIVE_START_MS, System.currentTimeMillis())
                        .putString(KEY_ACTIVE_SESSION_NAME, sessionName)
                        .apply()
                }

                startForeground(NOTIFICATION_ID, buildNotification())
                isRunning = true
                handler.removeCallbacks(pollRunnable)
                handler.post(pollRunnable)

                handler.removeCallbacks(autoStopRunnable)
                if (durationMinutes > 0) {
                    handler.postDelayed(autoStopRunnable, durationMinutes * 60_000L)
                }
            }
            ACTION_OVERRIDE -> {
                if (!strictMode) {
                    val pkg = intent.getStringExtra(EXTRA_OVERRIDE_PKG)
                    val mins = intent.getIntExtra(EXTRA_OVERRIDE_MINUTES, 5)
                    if (!pkg.isNullOrEmpty()) {
                        overrideUntil[pkg] = System.currentTimeMillis() + (mins * 60_000L)
                        lastForegroundPkg = null
                        Log.d("AppBlocker", "Override granted for $pkg for $mins min")
                    }
                }
            }
            ACTION_STOP -> {
                stopSelf()
            }
            ACTION_STOP_NO_LOG -> {
                skipLogOnDestroy = true
                stopSelf()
            }
        }
        return START_STICKY
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        Log.w("AppBlocker", "Foreground service timeout reached, stopping gracefully.")
        stopSelf()
    }

    override fun onDestroy() {
        isRunning = false
        handler.removeCallbacks(pollRunnable)
        handler.removeCallbacks(autoStopRunnable)
        overrideUntil.clear()

        val prefs = AppBlockerScheduleManager.getDeviceContext(this)
            .getSharedPreferences(AppBlockerScheduleManager.PREFS_NAME, Context.MODE_PRIVATE)
        val startMs = prefs.getLong(KEY_ACTIVE_START_MS, 0L)
        val sessionName = prefs.getString(KEY_ACTIVE_SESSION_NAME, "App Shield Focus") ?: "App Shield Focus"
        prefs.edit().remove(KEY_ACTIVE_START_MS).remove(KEY_ACTIVE_SESSION_NAME).apply()

        if (!skipLogOnDestroy && startMs > 0L) {
            val endMs = System.currentTimeMillis()
            val durationMins = ((endMs - startMs) / 60_000L).toInt()
            if (durationMins >= 1) {
                try {
                    val arr = org.json.JSONArray(prefs.getString(KEY_PENDING_SESSIONS, "[]") ?: "[]")
                    val obj = org.json.JSONObject().apply {
                        put("startMs", startMs)
                        put("endMs", endMs)
                        put("duration", durationMins)
                        put("name", sessionName)
                    }
                    arr.put(obj)
                    prefs.edit().putString(KEY_PENDING_SESSIONS, arr.toString()).apply()
                    Log.d("AppBlocker", "Logged pending session: $sessionName ($durationMins min)")
                } catch (e: Exception) {
                    Log.e("AppBlocker", "Failed to save pending session", e)
                }
            }
        }

        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    // ─── Core Blocking Logic ─────────────────────────────────────────────────

    private val neverBlockPackages = setOf(
        "com.android.settings",
        "com.android.systemui",
        "com.android.phone",
        "com.android.dialer",
        "com.google.android.dialer",
        "com.samsung.android.dialer",
        "com.android.server.telecom",
        "com.android.emergency",
        "com.google.android.apps.restore",
        "com.google.android.apps.pixelmigrate",
        "com.google.android.accessibility.switchaccess",
        "com.google.android.apps.safetyhub",
    )

    private fun checkForegroundApp() {
        val pkg = getForegroundPackage() ?: return
        if (pkg == packageName || pkg in neverBlockPackages) return
        if (pkg == lastForegroundPkg) return

        // Check temporary override grace period
        val until = overrideUntil[pkg]
        if (until != null) {
            if (System.currentTimeMillis() < until) {
                return
            } else {
                overrideUntil.remove(pkg)
            }
        }

        lastForegroundPkg = pkg

        if (pkg in blockedPackages) {
            Log.d("AppBlocker", "Intercepting: $pkg")
            lastForegroundPkg = null
            launchOverlay(pkg)
        }
    }

    private fun getForegroundPackage(): String? {
        return try {
            val usm = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
            val now = System.currentTimeMillis()

            // Prefer UsageEvents (ACTIVITY_RESUMED) for accurate detection on Android 10–16
            val events = usm.queryEvents(now - 5_000, now)
            val event = UsageEvents.Event()
            var latestPkg: String? = null
            var latestTime = 0L
            while (events.hasNextEvent()) {
                events.getNextEvent(event)
                val isForegroundEvent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    event.eventType == UsageEvents.Event.ACTIVITY_RESUMED
                } else {
                    @Suppress("DEPRECATION")
                    event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND
                }
                if (isForegroundEvent && event.timeStamp >= latestTime) {
                    latestTime = event.timeStamp
                    latestPkg = event.packageName
                }
            }
            if (latestPkg != null) return latestPkg

            // Fallback to queryUsageStats if no recent transition event in window
            val stats = usm.queryUsageStats(
                UsageStatsManager.INTERVAL_DAILY,
                now - 5_000,
                now
            )
            stats?.filter { it.lastTimeUsed > 0 }
                ?.maxByOrNull { it.lastTimeUsed }
                ?.packageName
        } catch (e: Exception) {
            Log.e("AppBlocker", "UsageStats error: ${e.message}")
            null
        }
    }

    private fun launchOverlay(blockedPackage: String) {
        val intent = Intent(this, BlockOverlayActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
            putExtra(BlockOverlayActivity.EXTRA_BLOCKED_PKG, blockedPackage)
            putExtra(BlockOverlayActivity.EXTRA_STRICT_MODE, strictMode)
        }
        startActivity(intent)
    }

    // ─── Notification ────────────────────────────────────────────────────────

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "App Blocker",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Rise Tomorrow focus mode is active"
                setShowBadge(false)
            }
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager)
                .createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification {
        val openIntent = packageManager.getLaunchIntentForPackage(packageName)
        val openPendingIntent = PendingIntent.getActivity(
            this, 1, openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("🛡️ Focus Mode Active")
            .setContentText("${blockedPackages.size} app(s) blocked — Stay focused!")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(openPendingIntent)

        if (!strictMode) {
            val stopIntent = Intent(this, AppBlockerForegroundService::class.java).apply {
                action = ACTION_STOP
            }
            val stopPendingIntent = PendingIntent.getService(
                this, 0, stopIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            builder.addAction(android.R.drawable.ic_menu_close_clear_cancel, "Stop", stopPendingIntent)
        }

        return builder.build()
    }
}
