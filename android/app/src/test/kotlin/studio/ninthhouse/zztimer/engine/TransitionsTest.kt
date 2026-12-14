package studio.ninthhouse.zztimer.engine

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Test

class TransitionsTest {
    private val settings = SessionSettings(vibrate = true, defaultSoundId = "bell")
    private val seq = Sequence.of(
        listOf(
            TimerSpec("a", "a", 30_000, null),
            TimerSpec("b", "b", 20_000, "bowl"),
            TimerSpec("c", "c", 10_000, null),
        ),
    ) ?: error("test sequence is valid")

    private fun running(index: Int, endsAt: Long) = SessionState.Running(seq, settings, index, endsAt)

    @Test
    fun `sequence rejects empty and non-positive durations`() {
        assertNull(Sequence.of(emptyList()))
        assertNull(Sequence.of(listOf(TimerSpec("x", "x", 0, null))))
        assertNull(Sequence.of(listOf(TimerSpec("x", "x", 1000, null), TimerSpec("y", "y", -1, null))))
    }

    @Test
    fun `start runs the first timer from now`() {
        assertEquals(running(0, 1_030_000), Transitions.start(seq, settings, 1_000_000))
    }

    @Test
    fun `boundary chains from the scheduled end, not from now`() {
        // Alarm delivered 300ms late: the next end ignores the lateness.
        val out = Transitions.onBoundary(running(0, 1_030_000), 1_030_300, 0)
        assertEquals(running(1, 1_050_000), out.next)
        assertEquals(Chime("bell", true), out.chime)
    }

    @Test
    fun `next timer starts when the chime ends`() {
        val out = Transitions.onBoundary(running(0, 1_030_000), 1_030_300, 2_500)
        assertEquals(running(1, 1_052_500), out.next)
    }

    @Test
    fun `pause during the chime keeps the next timer's full duration`() {
        // Timer b (20s) ends at 1_052_500 after a 2.5s chime from 1_030_000.
        val paused = Transitions.pause(running(1, 1_052_500), 1_031_000)
        assertEquals(SessionState.Paused(seq, settings, 1, 20_000), paused)
    }

    @Test
    fun `time until start is positive only during the chime`() {
        // Timer b (20s) starts at 1_032_500, after a 2.5s chime.
        val state = running(1, 1_052_500)
        assertEquals(1_500, state.untilStartMs(1_031_000))
        assertEquals(0, state.untilStartMs(1_032_500))
        assertEquals(0, state.untilStartMs(1_040_000))
    }

    @Test
    fun `due chime is null when nothing is due`() {
        assertNull(Transitions.dueChime(running(1, 1_050_000), 1_040_000))
        assertEquals(Chime("bowl", true), Transitions.dueChime(running(1, 1_050_000), 1_050_000))
    }

    @Test
    fun `boundary chimes with the ending timer's own sound`() {
        val out = Transitions.onBoundary(running(1, 1_050_000), 1_050_000, 0)
        assertEquals(Chime("bowl", true), out.chime)
        assertEquals(running(2, 1_060_000), out.next)
    }

    @Test
    fun `last boundary chimes and ends the session`() {
        val out = Transitions.onBoundary(running(2, 1_060_000), 1_060_010, 0)
        assertEquals(SessionState.Idle, out.next)
        assertEquals(Chime("bell", true), out.chime)
    }

    @Test
    fun `boundary advances at most one timer even when several are overdue`() {
        // Only reachable through a wall-clock jump; don't catch up.
        val out = Transitions.onBoundary(running(0, 1_030_000), 2_000_000, 0)
        assertEquals(running(1, 1_050_000), out.next)
    }

    @Test
    fun `early or duplicate boundary is a no-op`() {
        val state = running(1, 1_050_000)
        val out = Transitions.onBoundary(state, 1_040_000, 0)
        assertSame(state, out.next)
        assertNull(out.chime)
    }

    @Test
    fun `boundary within slack counts as due`() {
        val out = Transitions.onBoundary(running(1, 1_050_000), 1_050_000 - Transitions.DUE_SLACK_MS, 0)
        assertEquals(running(2, 1_060_000), out.next)
    }

    @Test
    fun `boundary while paused or idle is a no-op`() {
        val paused = SessionState.Paused(seq, settings, 0, 5_000)
        assertEquals(BoundaryOutcome(paused, null), Transitions.onBoundary(paused, 9_999_999, 0))
        assertEquals(BoundaryOutcome(SessionState.Idle, null), Transitions.onBoundary(SessionState.Idle, 0, 0))
    }

    @Test
    fun `pause stores remaining and resume recomputes the end`() {
        val paused = Transitions.pause(running(1, 1_050_000), 1_040_000)
        assertEquals(SessionState.Paused(seq, settings, 1, 10_000), paused)
        assertEquals(running(1, 2_010_000), Transitions.resume(paused, 2_000_000))
    }

    @Test
    fun `pause after the end clamps remaining at zero`() {
        val paused = Transitions.pause(running(0, 1_000), 1_200)
        assertEquals(SessionState.Paused(seq, settings, 0, 0), paused)
    }

    @Test
    fun `commands that don't apply are no-ops`() {
        val r = running(0, 1_030_000)
        val p = SessionState.Paused(seq, settings, 0, 5_000)
        assertSame(p, Transitions.pause(p, 0))
        assertSame(r, Transitions.resume(r, 0))
        assertSame(SessionState.Idle, Transitions.pause(SessionState.Idle, 0))
        assertSame(SessionState.Idle, Transitions.resume(SessionState.Idle, 0))
        assertSame(SessionState.Idle, Transitions.skip(SessionState.Idle, 0))
    }

    @Test
    fun `skip starts the next timer in full from now`() {
        assertEquals(running(1, 1_020_000), Transitions.skip(running(0, 1_030_000), 1_000_000))
    }

    @Test
    fun `skip while paused stays paused on the next timer`() {
        val p = SessionState.Paused(seq, settings, 0, 5_000)
        assertEquals(SessionState.Paused(seq, settings, 1, 20_000), Transitions.skip(p, 0))
    }

    @Test
    fun `skip on the last timer ends the session`() {
        assertEquals(SessionState.Idle, Transitions.skip(running(2, 1_060_000), 1_055_000))
    }

    @Test
    fun `restore keeps a live session and drops a dead one`() {
        val r = running(1, 1_050_000)
        assertSame(r, Transitions.restore(r, 1_050_000 + Transitions.STALE_AFTER_MS))
        assertEquals(SessionState.Idle, Transitions.restore(r, 1_050_001 + Transitions.STALE_AFTER_MS))
        val p = SessionState.Paused(seq, settings, 0, 5_000)
        assertSame(p, Transitions.restore(p, Long.MAX_VALUE))
    }

    @Test
    fun `session end sums the remaining durations`() {
        assertEquals(1_060_000, running(1, 1_050_000).sessionEndsAtMs)
        assertEquals(1_060_000, running(2, 1_060_000).sessionEndsAtMs)
    }
}
