package studio.ninthhouse.zztimer.engine

import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/**
 * Channel codec (StandardMessageCodec maps/lists) and persistence codec
 * (JSON). Decoding returns null on a malformed payload: from Dart that's a
 * channel error reply; from disk the stored session is discarded.
 *
 * Map shape:
 *   {kind: "idle"|"running"|"paused",
 *    sequence: [{id, name, durationMs, soundId?}], index,
 *    currentEndsAtMs (running) | currentRemainingMs (paused)}
 * settings are not sent to Dart; it doesn't need them. Persistence adds
 * {settings: {vibrate, defaultSoundId?}}.
 */
object Wire {
    fun encodeState(state: SessionState): Map<String, Any?> = when (state) {
        SessionState.Idle -> mapOf("kind" to "idle")
        is SessionState.Running -> activeMap("running", state) + ("currentEndsAtMs" to state.currentEndsAtMs)
        is SessionState.Paused -> activeMap("paused", state) + ("currentRemainingMs" to state.currentRemainingMs)
    }

    fun decodeSequence(wire: Any?): Sequence? {
        val list = wire as? List<*> ?: return null
        val timers = list.map { item ->
            val map = item as? Map<*, *> ?: return null
            TimerSpec(
                id = map["id"] as? String ?: return null,
                name = map["name"] as? String ?: return null,
                durationMs = (map["durationMs"] as? Number)?.toLong() ?: return null,
                soundId = (optString(map["soundId"]) ?: return null).value,
            )
        }
        return Sequence.of(timers)
    }

    fun decodeSettings(wire: Any?): SessionSettings? {
        val map = wire as? Map<*, *> ?: return null
        return SessionSettings(
            vibrate = map["vibrate"] as? Boolean ?: return null,
            defaultSoundId = (optString(map["defaultSoundId"]) ?: return null).value,
        )
    }

    fun toJson(state: SessionState): JSONObject {
        val json = JSONObject(encodeState(state).mapValues { (_, v) -> toJsonValue(v) })
        if (state is SessionState.Active) {
            json.put(
                "settings",
                JSONObject()
                    .put("vibrate", state.settings.vibrate)
                    .put("defaultSoundId", state.settings.defaultSoundId ?: JSONObject.NULL),
            )
        }
        return json
    }

    fun fromJson(json: JSONObject): SessionState? = try {
        val map = fromJsonValue(json) as? Map<*, *>
        map?.let(::decodeState)
    } catch (e: JSONException) {
        null
    }

    /** Inverse of [encodeState] plus persisted settings. */
    private fun decodeState(map: Map<*, *>): SessionState? {
        val kind = map["kind"] as? String ?: return null
        if (kind == "idle") return SessionState.Idle
        val sequence = decodeSequence(map["sequence"]) ?: return null
        val settings = decodeSettings(map["settings"]) ?: return null
        val index = (map["index"] as? Number)?.toInt() ?: return null
        if (index !in sequence.timers.indices) return null
        return when (kind) {
            "running" -> SessionState.Running(
                sequence, settings, index,
                (map["currentEndsAtMs"] as? Number)?.toLong() ?: return null,
            )
            "paused" -> SessionState.Paused(
                sequence, settings, index,
                (map["currentRemainingMs"] as? Number)?.toLong() ?: return null,
            )
            else -> null
        }
    }

    private fun activeMap(kind: String, state: SessionState.Active): Map<String, Any?> = mapOf(
        "kind" to kind,
        "sequence" to state.sequence.timers.map {
            mapOf("id" to it.id, "name" to it.name, "durationMs" to it.durationMs, "soundId" to it.soundId)
        },
        "index" to state.index,
    )

    /**
     * Optional string field: absent/null → Opt(null), a string → Opt(it),
     * anything else → null (malformed). The holder lets `?: return null`
     * tell "absent" from "wrong type".
     */
    private fun optString(value: Any?): Opt? = when (value) {
        null -> Opt(null)
        is String -> Opt(value)
        else -> null
    }

    internal fun toJsonValue(value: Any?): Any = when (value) {
        null -> JSONObject.NULL
        is Map<*, *> -> JSONObject(value.entries.associate { (k, v) -> k.toString() to toJsonValue(v) })
        is List<*> -> JSONArray(value.map(::toJsonValue))
        else -> value
    }

    internal fun fromJsonValue(value: Any?): Any? = when (value) {
        JSONObject.NULL, null -> null
        is JSONObject -> value.keys().asSequence().associateWith { fromJsonValue(value.get(it)) }
        is JSONArray -> (0 until value.length()).map { fromJsonValue(value.get(it)) }
        else -> value
    }
}

/** See [Wire.optString]. */
@JvmInline
private value class Opt(val value: String?)
