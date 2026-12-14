package studio.ninthhouse.zztimer.engine

import android.content.Context
import android.content.Intent
import android.util.Log

/**
 * The one session per process. A singleton because three entry points share
 * it with no common owner: the Flutter channel (activity), BoundaryReceiver
 * (alarm, possibly in a fresh process) and TimerService (notification
 * actions). State is persisted on every change so a fresh process resumes it.
 *
 * Every method runs on the main thread.
 */
object SessionController {
    fun interface Listener {
        fun onState(state: SessionState)
    }

    private const val TAG = "zztimer.Session"

    private var deps: Deps? = null
    private var current: SessionState = SessionState.Idle
    private val listeners = mutableListOf<Listener>()

    /** Set by TimerService in onCreate/onDestroy. */
    internal var serviceRunning = false

    private class Deps(
        val context: Context,
        val store: SessionStore,
        val scheduler: AlarmScheduler,
        val chime: ChimePlayer,
    )

    /** Loads persisted state on first call; later calls are no-ops. */
    fun init(context: Context) {
        if (deps != null) return
        val app = context.applicationContext
        val d = Deps(app, SessionStore(app), AlarmScheduler(app), ChimePlayer(app))
        deps = d
        val restored = Transitions.restore(d.store.load(), now())
        // Forced: re-arm and restart the service even though nothing changed
        // from this process's point of view.
        apply(d, restored, force = true)
    }

    val state: SessionState
        get() = current

    fun start(sequence: Sequence, settings: SessionSettings): StartResult {
        val d = requireDeps()
        if (!d.scheduler.canScheduleExact()) return StartResult.ExactAlarmDenied
        apply(d, Transitions.start(sequence, settings, now()))
        return StartResult.Started
    }

    fun pause() = transition { Transitions.pause(it, now()) }

    fun resume() = transition { Transitions.resume(it, now()) }

    fun skip() = transition { Transitions.skip(it, now()) }

    fun stop() = transition { SessionState.Idle }

    /** Plays one chime; session state is neither read nor changed. */
    fun previewChime(soundId: String) = requireDeps().chime.preview(soundId)

    /** Called by BoundaryReceiver under the alarm's wake lock. */
    fun onBoundary() {
        val d = requireDeps()
        val now = now()
        val chime = Transitions.dueChime(current, now) ?: return
        // Chime first: it's the time-critical part. Its length sets when the
        // next timer starts.
        val chimeMs = d.chime.play(chime)
        apply(d, Transitions.onBoundary(current, now, chimeMs).next)
    }

    fun addListener(listener: Listener) {
        listeners += listener
        listener.onState(current)
    }

    fun removeListener(listener: Listener) {
        listeners -= listener
    }

    private fun transition(f: (SessionState) -> SessionState) {
        val d = requireDeps()
        apply(d, f(current))
    }

    private fun apply(d: Deps, next: SessionState, force: Boolean = false) {
        if (next == current && !force) return
        current = next
        d.store.save(next)
        when (next) {
            is SessionState.Running -> if (!d.scheduler.arm(next.nextBoundaryMs)) {
                // Only reachable on Android 12/12L if SCHEDULE_EXACT_ALARM was
                // revoked mid-session. A session that can't chime is worse
                // than none, so end it.
                Log.w(TAG, "exact alarm denied mid-session; stopping")
                apply(d, SessionState.Idle)
                return
            }
            is SessionState.Paused, SessionState.Idle -> d.scheduler.disarm()
        }
        if (next is SessionState.Active && !serviceRunning) {
            d.context.startForegroundService(Intent(d.context, TimerService::class.java))
        }
        // Copy: a listener (TimerService on Idle) may remove itself.
        listeners.toList().forEach { it.onState(next) }
    }

    private fun requireDeps(): Deps =
        deps ?: error("invariant: SessionController.init runs before any command")

    private fun now(): Long = System.currentTimeMillis()
}
