package studio.ninthhouse.zztimer.engine

/**
 * One timer. [durationMs] > 0; enforced when decoding a [Sequence]. [id] is
 * opaque here: Dart uses it to find the timer's card again.
 */
data class TimerSpec(val id: String, val name: String, val durationMs: Long, val soundId: String?)

/** Non-empty list of timers with positive durations. */
@JvmInline
value class Sequence private constructor(val timers: List<TimerSpec>) {
    companion object {
        /** Null if empty or any duration <= 0. */
        fun of(timers: List<TimerSpec>): Sequence? =
            if (timers.isEmpty() || timers.any { it.durationMs <= 0 }) null else Sequence(timers.toList())
    }
}

data class SessionSettings(val vibrate: Boolean, val defaultSoundId: String?)

/**
 * Session state. Kotlin is the source of truth; Dart decodes and renders it.
 * Times are wall-clock epoch millis, the same clock AlarmManager.RTC uses.
 */
sealed interface SessionState {
    data object Idle : SessionState

    sealed interface Active : SessionState {
        val sequence: Sequence
        val settings: SessionSettings
        /** 0-based index of the current timer. Always a valid index. */
        val index: Int
    }

    /**
     * Only the current end time is stored. The next timer starts when the
     * chime at this boundary ends, so its end is fixed only once the chime's
     * length is known (Transitions.onBoundary). Chained from the scheduled
     * boundary, so a late alarm can't push later boundaries back.
     */
    data class Running(
        override val sequence: Sequence,
        override val settings: SessionSettings,
        override val index: Int,
        val currentEndsAtMs: Long,
    ) : Active

    data class Paused(
        override val sequence: Sequence,
        override val settings: SessionSettings,
        override val index: Int,
        val currentRemainingMs: Long,
    ) : Active
}

/** What to play at a boundary: the ending timer's sound, else the default. */
data class Chime(val soundId: String?, val vibrate: Boolean)

/** Result of handling a boundary alarm. */
data class BoundaryOutcome(val next: SessionState, val chime: Chime?)

sealed interface StartResult {
    data object Started : StartResult
    /** Android 12/12L with SCHEDULE_EXACT_ALARM revoked. */
    data object ExactAlarmDenied : StartResult
}
