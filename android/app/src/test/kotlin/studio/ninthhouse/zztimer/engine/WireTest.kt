package studio.ninthhouse.zztimer.engine

import java.io.File
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** Contract tests against the fixtures shared with the Dart suite. */
class WireTest {
    private fun fixture(name: String): JSONObject {
        // Gradle runs unit tests with the module dir (android/app) as cwd.
        val file = File("../../test/fixtures/engine/$name")
        return JSONObject(file.readText())
    }

    private fun fixtureMap(name: String): Map<*, *> =
        Wire.fromJsonValue(fixture(name)) as? Map<*, *> ?: error("fixture $name is an object")

    private val seq = Sequence.of(
        listOf(TimerSpec("t1", "Wuji", 310_000, null), TimerSpec("t2", "Immortal post", 310_000, "bowl")),
    ) ?: error("test sequence is valid")
    private val settings = SessionSettings(vibrate = true, defaultSoundId = null)

    /** Ints and Longs compare unequal; the codecs only care about the value. */
    private fun normalize(value: Any?): Any? = when (value) {
        is Map<*, *> -> value.mapValues { (_, v) -> normalize(v) }
        is List<*> -> value.map(::normalize)
        is Int -> value.toLong()
        else -> value
    }

    private fun assertEncodes(state: SessionState, fixtureName: String) {
        assertEquals(normalize(fixtureMap(fixtureName)), normalize(Wire.encodeState(state)))
    }

    @Test
    fun `decodes start arguments from Dart`() {
        val args = fixtureMap("start_args.json")
        assertEquals(seq, Wire.decodeSequence(args["sequence"]))
        assertEquals(settings, Wire.decodeSettings(args["settings"]))
    }

    @Test
    fun `encodes states for Dart`() {
        assertEncodes(SessionState.Running(seq, settings, 1, 1_797_011_001_688), "running_state.json")
        assertEncodes(SessionState.Paused(seq, settings, 0, 125_500), "paused_state.json")
        assertEncodes(SessionState.Idle, "idle_state.json")
    }

    @Test
    fun `rejects malformed start arguments`() {
        assertNull(Wire.decodeSequence(null))
        assertNull(Wire.decodeSequence(emptyList<Any>()))
        assertNull(Wire.decodeSequence(listOf(mapOf("id" to "t", "name" to "x", "durationMs" to "10"))))
        assertNull(Wire.decodeSequence(listOf(mapOf("id" to "t", "name" to "x", "durationMs" to 10, "soundId" to 3))))
        assertNull(Wire.decodeSequence(listOf(mapOf("name" to "x", "durationMs" to 10))))
        assertNull(Wire.decodeSettings(mapOf("vibrate" to "yes")))
    }

    @Test
    fun `persistence round-trips every state, settings included`() {
        val states = listOf(
            SessionState.Running(seq, SessionSettings(false, "bell"), 1, 1_797_011_001_688),
            SessionState.Paused(seq, settings, 0, 125_500),
            SessionState.Idle,
        )
        for (state in states) {
            assertEquals(state, Wire.fromJson(JSONObject(Wire.toJson(state).toString())))
        }
    }

    @Test
    fun `persistence rejects an out-of-range index`() {
        val json = Wire.toJson(SessionState.Paused(seq, settings, 0, 1)).put("index", 2)
        assertNull(Wire.fromJson(json))
    }
}
