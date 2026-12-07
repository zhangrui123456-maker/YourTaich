package ai.yourtaich.yourtaich.runtime

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class RuntimePlugin(private val context: Context) {
    fun attach(messenger: BinaryMessenger) {
        RuntimeManager.init(context)
        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            RuntimeManager.handleMethod(call, result)
        }
        EventChannel(messenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    RuntimeManager.attachSink(events)
                }

                override fun onCancel(arguments: Any?) {
                    RuntimeManager.attachSink(null)
                }
            },
        )
    }

    companion object {
        const val METHOD_CHANNEL = "ai.yourtaich/runtime"
        const val EVENT_CHANNEL = "ai.yourtaich/runtime_events"
    }
}
