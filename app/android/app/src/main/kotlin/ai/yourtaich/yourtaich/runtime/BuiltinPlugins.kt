package ai.yourtaich.yourtaich.runtime

import android.content.Context
import org.json.JSONObject
import java.io.File

/**
 * Ships small community plugins inside the runtime image and makes them
 * available in the learning data directory on first start.
 *
 * The plugins live read-only under /opt/yourtaich/builtin-plugins. Copying
 * them into /root/.yourtaich/data/plugins keeps the stock LearnHarness plugin
 * contract (dist/ + data/) and survives runtime reinstalls, because the
 * installer carries the whole .yourtaich directory over.
 */
object BuiltinPlugins {
    private const val ID = "zh-cn-ui"

    fun ensure(context: Context) {
        try {
            val rootfs = File(context.filesDir, "runtime/rootfs")
            val source = File(rootfs, "opt/yourtaich/builtin-plugins/$ID")
            val sourceManifest = File(source, "dist/manifest.json")
            if (!sourceManifest.isFile) return

            val data = File(rootfs, "root/.yourtaich/data")
            val plugins = File(data, "plugins").apply { mkdirs() }
            val installed = File(plugins, ID)
            val installedManifest = File(installed, "dist/manifest.json")

            val bundled = manifestVersion(sourceManifest)
            val current = manifestVersion(installedManifest)
            if (current == null || (bundled != null && isNewer(bundled, current))) {
                copyDist(installed, source)
            }
            enable(data)
        } catch (_: Exception) {
            // A broken built-in plugin must never stop the runtime.
        }
    }

    private fun copyDist(installed: File, source: File) {
        installed.mkdirs()
        val target = File(installed, "dist")
        val staging = File(installed, ".dist-new")
        staging.deleteRecursively()
        File(source, "dist").copyRecursively(staging, overwrite = true)
        target.deleteRecursively()
        if (!staging.renameTo(target)) {
            // Fallback for filesystems that refuse the directory rename.
            staging.copyRecursively(target, overwrite = true)
            staging.deleteRecursively()
        }
    }

    /** Adds the plugin to plugins-state.json only when the user has never
     *  expressed a preference for it, so an explicit "off" is preserved. */
    private fun enable(data: File) {
        val stateFile = File(data, "plugins-state.json")
        val json = when {
            !stateFile.isFile -> JSONObject()
            else -> try {
                JSONObject(stateFile.readText())
            } catch (_: Exception) {
                return // Corrupt state is the server's to report, not ours to overwrite.
            }
        }
        var changed = false
        if (!json.has("version")) {
            json.put("version", 1)
            changed = true
        }
        val enabled = json.optJSONObject("enabled") ?: JSONObject().also {
            json.put("enabled", it)
            changed = true
        }
        if (!enabled.has(ID)) {
            enabled.put(ID, true)
            changed = true
        }
        if (!json.has("communityEnabled")) {
            json.put("communityEnabled", true)
            changed = true
        }
        if (!json.has("catalog")) {
            json.put("catalog", JSONObject())
            changed = true
        }
        if (!changed) return
        data.mkdirs()
        val tmp = File(data, ".plugins-state.json.tmp")
        tmp.writeText(json.toString())
        if (!tmp.renameTo(stateFile)) {
            stateFile.writeText(json.toString())
            tmp.delete()
        }
    }

    private fun manifestVersion(file: File): String? = try {
        if (file.isFile) JSONObject(file.readText()).optString("version").takeIf { it.isNotEmpty() } else null
    } catch (_: Exception) {
        null
    }

    private fun isNewer(candidate: String, current: String): Boolean {
        val a = candidate.split('.').map { it.toIntOrNull() ?: 0 }
        val b = current.split('.').map { it.toIntOrNull() ?: 0 }
        for (i in 0 until maxOf(a.size, b.size)) {
            val x = a.getOrElse(i) { 0 }
            val y = b.getOrElse(i) { 0 }
            if (x != y) return x > y
        }
        return false
    }
}
