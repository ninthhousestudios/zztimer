package studio.ninthhouse.zztimer.engine

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import org.json.JSONException
import org.json.JSONObject
import studio.ninthhouse.zztimer.MainActivity

/**
 * Arms one alarm at a time: the next boundary, via setAlarmClock (exact,
 * Doze-exempt). Re-armed after every transition; the fixed request code makes
 * each arm replace the previous one.
 */
class AlarmScheduler(private val context: Context) {
    private val alarms = context.getSystemService(AlarmManager::class.java)

    fun canScheduleExact(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()

    /** False if the exact-alarm permission is missing. */
    fun arm(atMs: Long): Boolean {
        if (!canScheduleExact()) return false
        val show = PendingIntent.getActivity(
            context, 0, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE,
        )
        return try {
            alarms.setAlarmClock(AlarmManager.AlarmClockInfo(atMs, show), operation())
            true
        } catch (e: SecurityException) {
            Log.w(TAG, "setAlarmClock denied", e)
            false
        }
    }

    fun disarm() = alarms.cancel(operation())

    private fun operation(): PendingIntent = PendingIntent.getBroadcast(
        context,
        0,
        Intent(context, BoundaryReceiver::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private companion object {
        const val TAG = "zztimer.Alarm"
    }
}

/**
 * Plays a [BundledChime] once on USAGE_ALARM so silent/DND don't mute it,
 * capped at [MAX_MS]. Holds a partial wake lock while playing: the alarm's own
 * wake lock ends when BoundaryReceiver.onReceive returns.
 */
class ChimePlayer(private val context: Context) {
    private val handler = Handler(Looper.getMainLooper())

    /** The last preview, possibly already finished and released. */
    private var preview: MediaPlayer? = null

    /**
     * Starts the chime and returns how long it will play, in ms (capped at
     * [MAX_MS]; 0 if it couldn't play). The next timer starts after it.
     */
    fun play(chime: Chime): Long {
        stopPreview()
        if (chime.vibrate) vibrate()
        return startPlayer(BundledChime.resolve(chime.soundId))?.lengthMs ?: 0
    }

    /**
     * Plays a chime outside any session, without vibration, on the same stream
     * so it's heard at the real volume. Replaces the previous preview; a
     * boundary chime cuts it off.
     */
    fun preview(soundId: String) {
        stopPreview()
        preview = startPlayer(BundledChime.resolve(soundId))?.player
    }

    private fun stopPreview() {
        preview?.let(::releaseQuietly)
        preview = null
    }

    private class Playing(val player: MediaPlayer, val lengthMs: Long)

    /** Null if playback couldn't start. */
    private fun startPlayer(chime: BundledChime): Playing? {
        val player = MediaPlayer()
        try {
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            player.setWakeMode(context, PowerManager.PARTIAL_WAKE_LOCK)
            context.resources.openRawResourceFd(chime.resId).use(player::setDataSource)
            player.setOnCompletionListener { it.release() }
            player.setOnErrorListener { mp, what, extra ->
                Log.w(TAG, "playback error $what/$extra")
                mp.release()
                true
            }
            player.prepare()
            // -1 when the length is unknown: assume the cap.
            val lengthMs = player.duration.toLong().let { if (it <= 0) MAX_MS else it.coerceAtMost(MAX_MS) }
            player.start()
            handler.postDelayed({ releaseQuietly(player) }, MAX_MS)
            return Playing(player, lengthMs)
        } catch (e: Exception) {
            // IOException, IllegalStateException, NotFoundException: none of
            // them should take the session down.
            Log.w(TAG, "chime ${chime.id} failed", e)
            player.release()
            return null
        }
    }

    private fun releaseQuietly(player: MediaPlayer) {
        try {
            if (player.isPlaying) player.stop()
        } catch (e: IllegalStateException) {
            // Already completed and released by the completion listener.
            return
        }
        player.release()
    }

    private fun vibrate() {
        val effect = VibrationEffect.createWaveform(longArrayOf(0, 400, 200, 400), -1)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.getSystemService(VibratorManager::class.java).defaultVibrator.vibrate(
                effect,
                VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM),
            )
        } else {
            @Suppress("DEPRECATION") // vibrate(effect, AudioAttributes) is the pre-33 way to say "alarm".
            context.getSystemService(Vibrator::class.java).vibrate(
                effect,
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build(),
            )
        }
    }

    private companion object {
        const val TAG = "zztimer.Chime"
        const val MAX_MS = 5_000L
    }
}

/** SharedPreferences-backed session persistence. */
class SessionStore(context: Context) {
    private val prefs = context.getSharedPreferences("engine", Context.MODE_PRIVATE)

    fun load(): SessionState {
        val raw = prefs.getString(KEY, null) ?: return SessionState.Idle
        val state = try {
            Wire.fromJson(JSONObject(raw))
        } catch (e: JSONException) {
            null
        }
        return state ?: SessionState.Idle.also { Log.w(TAG, "discarding unreadable session") }
    }

    /** Synchronous: the process may die right after a boundary. */
    fun save(state: SessionState) {
        val editor = prefs.edit()
        when (state) {
            SessionState.Idle -> editor.remove(KEY)
            is SessionState.Active -> editor.putString(KEY, Wire.toJson(state).toString())
        }
        editor.commit()
    }

    private companion object {
        const val TAG = "zztimer.Store"
        const val KEY = "session"
    }
}

/**
 * Alarm target. A broadcast, not a service PendingIntent, because
 * AlarmManager holds a wake lock only for onReceive.
 */
class BoundaryReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        SessionController.init(context)
        SessionController.onBoundary()
    }
}
