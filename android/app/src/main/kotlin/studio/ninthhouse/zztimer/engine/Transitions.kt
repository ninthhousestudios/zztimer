package studio.ninthhouse.zztimer.engine

/**
 * Pure session transitions: no Android types, no clock reads ([nowMs] is
 * passed in). JVM unit-tested.
 *
 * Commands that don't apply to the current state return it unchanged
 * (idempotent: the app and the notification can race).
 */
object Transitions {
    /**
     * How early a boundary alarm may be handled and still count as due. Covers
     * the gap between AlarmManager's trigger and our clock read; setAlarmClock
     * doesn't fire early, so this is slack, not a correction.
     */
    const val DUE_SLACK_MS = 500L

    /**
     * A restored Running state whose current end is further in the past than
     * this is dead (reboot cleared the alarm, or the process was gone past the
     * boundary). A normal cold start from the alarm itself is well under 1s.
     */
    const val STALE_AFTER_MS = 5_000L

    fun start(sequence: Sequence, settings: SessionSettings, nowMs: Long): SessionState.Running =
        SessionState.Running(sequence, settings, 0, nowMs + sequence.timers[0].durationMs)

    /**
     * Paused during a chime (the current timer hasn't started yet), the
     * remaining time is the timer's full duration.
     */
    fun pause(state: SessionState, nowMs: Long): SessionState = when (state) {
        is SessionState.Running -> SessionState.Paused(
            state.sequence,
            state.settings,
            state.index,
            (state.currentEndsAtMs - nowMs).coerceIn(0, state.sequence.timers[state.index].durationMs),
        )
        is SessionState.Paused, SessionState.Idle -> state
    }

    fun resume(state: SessionState, nowMs: Long): SessionState = when (state) {
        is SessionState.Paused -> SessionState.Running(
            state.sequence,
            state.settings,
            state.index,
            nowMs + state.currentRemainingMs,
        )
        is SessionState.Running, SessionState.Idle -> state
    }

    /** No chime. Skipping the last timer returns Idle. A paused skip stays paused. */
    fun skip(state: SessionState, nowMs: Long): SessionState {
        if (state !is SessionState.Active) return state
        val next = state.index + 1
        if (next >= state.sequence.timers.size) return SessionState.Idle
        val duration = state.sequence.timers[next].durationMs
        return when (state) {
            is SessionState.Running ->
                SessionState.Running(state.sequence, state.settings, next, nowMs + duration)
            is SessionState.Paused ->
                SessionState.Paused(state.sequence, state.settings, next, duration)
        }
    }

    /** The chime to play if a boundary is due at [nowMs]; null if not. */
    fun dueChime(state: SessionState, nowMs: Long): Chime? {
        if (state !is SessionState.Running || state.currentEndsAtMs > nowMs + DUE_SLACK_MS) return null
        val ending = state.sequence.timers[state.index]
        return Chime(ending.soundId ?: state.settings.defaultSoundId, state.settings.vibrate)
    }

    /**
     * Advances at most one boundary. One alarm is armed at a time and every
     * timer is far longer than delivery latency, so more than one boundary
     * can't be overdue in normal operation; a wall-clock jump is the only way,
     * and catching up through timers that weren't practised would be wrong.
     *
     * The next timer starts when the chime ends: its end is the scheduled
     * boundary plus [chimeMs] plus its duration. Chaining from the scheduled
     * boundary rather than [nowMs] keeps delivery latency from accumulating.
     *
     * Not due (stale or duplicate alarm, or not Running): unchanged, no chime.
     */
    fun onBoundary(state: SessionState, nowMs: Long, chimeMs: Long): BoundaryOutcome {
        val chime = dueChime(state, nowMs)
        if (state !is SessionState.Running || chime == null) return BoundaryOutcome(state, null)
        val next = state.index + 1
        val nextState = if (next < state.sequence.timers.size) {
            SessionState.Running(
                state.sequence,
                state.settings,
                next,
                state.currentEndsAtMs + chimeMs + state.sequence.timers[next].durationMs,
            )
        } else {
            SessionState.Idle
        }
        return BoundaryOutcome(nextState, chime)
    }

    /** Applied to persisted state on process start: drops a dead Running session. */
    fun restore(state: SessionState, nowMs: Long): SessionState =
        if (state is SessionState.Running && state.currentEndsAtMs < nowMs - STALE_AFTER_MS) {
            SessionState.Idle
        } else {
            state
        }
}

/** Wall-clock time of the next boundary to arm. */
val SessionState.Running.nextBoundaryMs: Long
    get() = currentEndsAtMs

/**
 * Time until the current timer starts: positive only during the chime before
 * it, when its end is already fixed but the countdown hasn't begun.
 */
fun SessionState.Running.untilStartMs(nowMs: Long): Long =
    (currentEndsAtMs - sequence.timers[index].durationMs - nowMs).coerceAtLeast(0)

/** Wall-clock end of the whole session, excluding chimes still to come. */
val SessionState.Running.sessionEndsAtMs: Long
    get() = currentEndsAtMs + sequence.timers.drop(index + 1).sumOf { it.durationMs }
