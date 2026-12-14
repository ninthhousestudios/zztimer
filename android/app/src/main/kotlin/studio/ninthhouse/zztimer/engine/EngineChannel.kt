package studio.ninthhouse.zztimer.engine

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Binds SessionController to the method channel
 * `studio.ninthhouse.zztimer/engine` (start, pause, resume, skip, stop,
 * previewChime, requestNotificationPermission) and the event channel
 * `studio.ninthhouse.zztimer/session` (encoded SessionState).
 *
 * start replies "started" | "exactAlarmDenied"; previewChime takes {soundId}.
 * Malformed arguments reply
 * error code "bad_args".
 */
class EngineChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val methods = MethodChannel(messenger, METHOD_CHANNEL)
    private val events = EventChannel(messenger, EVENT_CHANNEL)
    private var sinkListener: SessionController.Listener? = null
    private var pendingPermission: MethodChannel.Result? = null

    init {
        methods.setMethodCallHandler(::onCall)
        events.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
                detachSink()
                val listener = SessionController.Listener { sink.success(Wire.encodeState(it)) }
                sinkListener = listener
                SessionController.addListener(listener)
            }

            override fun onCancel(arguments: Any?) = detachSink()
        })
    }

    fun dispose() {
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        detachSink()
        pendingPermission?.success(false)
        pendingPermission = null
    }

    /** Forwarded from MainActivity.onRequestPermissionsResult. */
    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != PERMISSION_REQUEST) return false
        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        pendingPermission?.success(granted)
        pendingPermission = null
        return true
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> {
                val sequence = Wire.decodeSequence(call.argument<Any>("sequence"))
                val settings = Wire.decodeSettings(call.argument<Any>("settings"))
                if (sequence == null || settings == null) {
                    result.error("bad_args", "malformed start arguments", call.arguments)
                    return
                }
                result.success(
                    when (SessionController.start(sequence, settings)) {
                        StartResult.Started -> "started"
                        StartResult.ExactAlarmDenied -> "exactAlarmDenied"
                    },
                )
            }
            "pause" -> command(result, SessionController::pause)
            "resume" -> command(result, SessionController::resume)
            "skip" -> command(result, SessionController::skip)
            "stop" -> command(result, SessionController::stop)
            "previewChime" -> {
                val soundId = call.argument<Any>("soundId") as? String
                if (soundId == null) {
                    result.error("bad_args", "malformed previewChime arguments", call.arguments)
                    return
                }
                command(result) { SessionController.previewChime(soundId) }
            }
            "requestNotificationPermission" -> requestNotificationPermission(result)
            else -> result.notImplemented()
        }
    }

    /** Commands reply null; Unit isn't encodable by StandardMessageCodec. */
    private fun command(result: MethodChannel.Result, run: () -> Unit) {
        run()
        result.success(null)
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        // A second request while one is pending supersedes it.
        pendingPermission?.success(false)
        pendingPermission = result
        activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), PERMISSION_REQUEST)
    }

    private fun detachSink() {
        sinkListener?.let(SessionController::removeListener)
        sinkListener = null
    }

    private companion object {
        const val METHOD_CHANNEL = "studio.ninthhouse.zztimer/engine"
        const val EVENT_CHANNEL = "studio.ninthhouse.zztimer/session"
        const val PERMISSION_REQUEST = 7301
    }
}
