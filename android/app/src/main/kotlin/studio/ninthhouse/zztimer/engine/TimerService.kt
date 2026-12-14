package studio.ninthhouse.zztimer.engine

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import studio.ninthhouse.zztimer.MainActivity

/**
 * Foreground service (type systemExempted) that exists while a session is
 * active: keeps the process alive and owns the ongoing notification with
 * pause/resume, skip and stop actions. Commands arrive as intent actions.
 *
 * SessionController starts it when a session becomes active; it stops
 * itself when the session goes Idle.
 */
class TimerService : Service() {
    private val listener = SessionController.Listener(::render)
    private val handler = Handler(Looper.getMainLooper())

    /** Switches from the still time shown during a chime to the countdown. */
    private val startCountdown = Runnable { render(SessionController.state) }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        SessionController.init(this)
        SessionController.serviceRunning = true
        ensureChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // startForeground first, unconditionally: a startForegroundService()
        // that never reaches it crashes the app, even if we stop right after.
        startForeground(SessionController.state)
        when (intent?.action) {
            ACTION_PAUSE -> SessionController.pause()
            ACTION_RESUME -> SessionController.resume()
            ACTION_SKIP -> SessionController.skip()
            ACTION_STOP -> SessionController.stop()
        }
        // Registers once; delivers the current state, which stops us if Idle.
        SessionController.removeListener(listener)
        SessionController.addListener(listener)
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacks(startCountdown)
        SessionController.removeListener(listener)
        SessionController.serviceRunning = false
        super.onDestroy()
    }

    private fun render(state: SessionState) {
        handler.removeCallbacks(startCountdown)
        when (state) {
            is SessionState.Active -> {
                val now = System.currentTimeMillis()
                getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, build(state, now))
                // Display only, so a Handler is enough: it stalls while the
                // phone sleeps and catches up when it wakes.
                val wait = (state as? SessionState.Running)?.untilStartMs(now) ?: 0
                if (wait > 0) handler.postDelayed(startCountdown, wait)
            }
            SessionState.Idle -> {
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
            }
        }
    }

    private fun startForeground(state: SessionState) {
        val notification = build(state as? SessionState.Active, System.currentTimeMillis())
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SYSTEM_EXEMPTED)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    /** [state] null: the brief notification shown before stopping. */
    private fun build(state: SessionState.Active?, nowMs: Long): Notification {
        val builder = Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(
                PendingIntent.getActivity(
                    this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE,
                ),
            )
        if (state == null) return builder.setContentTitle("zztimer").build()

        val timer = state.sequence.timers[state.index]
        builder.setContentTitle("${state.index + 1}/${state.sequence.timers.size} · ${timer.name}")
        when (state) {
            is SessionState.Running -> {
                if (state.untilStartMs(nowMs) > 0) {
                    // The end time includes the rest of the chime, so a
                    // countdown to it would show more than the duration.
                    builder.setShowWhen(false).setContentText("${formatMs(timer.durationMs)} left")
                } else {
                    builder
                        .setWhen(state.currentEndsAtMs)
                        .setShowWhen(true)
                        .setUsesChronometer(true)
                        .setChronometerCountDown(true)
                }
                builder.addAction(action("Pause", ACTION_PAUSE))
            }
            is SessionState.Paused -> builder
                .setShowWhen(false)
                .setContentText("Paused · ${formatMs(state.currentRemainingMs)} left")
                .addAction(action("Resume", ACTION_RESUME))
        }
        return builder
            .addAction(action("Skip", ACTION_SKIP))
            .addAction(action("Stop", ACTION_STOP))
            .build()
    }

    private fun action(label: String, action: String): Notification.Action {
        val intent = Intent(this, TimerService::class.java).setAction(action)
        val pending = PendingIntent.getService(this, action.hashCode(), intent, PendingIntent.FLAG_IMMUTABLE)
        return Notification.Action.Builder(null as Icon?, label, pending).build()
    }

    private fun ensureChannel() {
        val channel = NotificationChannel(CHANNEL_ID, "Running session", NotificationManager.IMPORTANCE_LOW)
            .apply { setShowBadge(false) }
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    companion object {
        const val ACTION_PAUSE = "studio.ninthhouse.zztimer.PAUSE"
        const val ACTION_RESUME = "studio.ninthhouse.zztimer.RESUME"
        const val ACTION_SKIP = "studio.ninthhouse.zztimer.SKIP"
        const val ACTION_STOP = "studio.ninthhouse.zztimer.STOP"

        private const val CHANNEL_ID = "session"
        private const val NOTIFICATION_ID = 1

        private fun formatMs(ms: Long): String {
            val total = (ms + 999) / 1000
            val (hours, minutes, seconds) = Triple(total / 3600, total / 60 % 60, total % 60)
            return if (hours > 0) {
                "%d:%02d:%02d".format(hours, minutes, seconds)
            } else {
                "%d:%02d".format(minutes, seconds)
            }
        }
    }
}
