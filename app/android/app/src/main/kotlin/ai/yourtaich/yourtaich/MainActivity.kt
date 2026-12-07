package ai.yourtaich.yourtaich

import android.app.Activity
import android.content.Intent
import ai.yourtaich.yourtaich.runtime.RuntimeManager
import ai.yourtaich.yourtaich.runtime.RuntimePlugin
import ai.yourtaich.yourtaich.runtime.WorkspaceImporter
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var folderResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        RuntimeManager.init(applicationContext)
        RuntimePlugin(applicationContext).attach(flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WORKSPACE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickFolder" -> openFolderPicker(result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun openFolderPicker(result: MethodChannel.Result) {
        if (folderResult != null) {
            result.error("busy", "A folder picker is already open", null)
            return
        }
        folderResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
            )
        }
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, FOLDER_REQUEST)
        } catch (e: Exception) {
            folderResult = null
            result.error("unavailable", e.message ?: "No folder picker on this device", null)
        }
    }

    @Deprecated("FlutterActivity is not a ComponentActivity; the result callback uses the legacy hook")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != FOLDER_REQUEST) return
        val pending = folderResult ?: return
        folderResult = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            pending.success(mapOf("ok" to false, "canceled" to true))
            return
        }
        Thread {
            try {
                contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            } catch (_: Exception) {
            }
            val outcome = WorkspaceImporter.copyTree(applicationContext, uri)
            runOnUiThread { pending.success(outcome) }
        }.start()
    }

    companion object {
        private const val WORKSPACE_CHANNEL = "ai.yourtaich/workspace"
        private const val FOLDER_REQUEST = 4127
    }
}
