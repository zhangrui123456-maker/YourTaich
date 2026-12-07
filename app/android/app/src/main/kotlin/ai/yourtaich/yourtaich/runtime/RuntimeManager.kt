package ai.yourtaich.yourtaich.runtime

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.text.SimpleDateFormat
import java.util.ArrayDeque
import java.util.Date
import java.util.Locale

/**
 * Single process-wide owner of the on-device runtime state. The Flutter side
 * observes it through events; method calls only kick work off and return the
 * current status immediately.
 */
object RuntimeManager {
    private const val MAX_LOG_LINES = 500
    private val main = Handler(Looper.getMainLooper())
    private val lock = Any()
    private val logs = ArrayDeque<String>()
    private val timeFormat = SimpleDateFormat("HH:mm:ss", Locale.US)

    private var appContext: Context? = null
    private var sink: EventChannel.EventSink? = null
    private var manifest: RuntimeManifest? = null
    private var installer: RuntimeInstaller? = null
    private var launcher: RuntimeLauncher? = null

    @Volatile private var phase = "unknown"
    @Volatile private var progress = 0.0
    @Volatile private var url: String? = null
    @Volatile private var message: String? = null
    @Volatile private var version: String? = null

    private var installRunning = false
    private var startRunning = false
    private var stopRequested = false

    fun init(context: Context) {
        synchronized(lock) {
            if (appContext != null) return
            val app = context.applicationContext
            appContext = app
            installer = RuntimeInstaller(app)
            manifest = RuntimeManifest.load(app)
            version = manifest?.version
            phase = when {
                manifest == null -> "not_installed"
                installer!!.isInstalled(manifest) -> "installed"
                else -> "not_installed"
            }
            if (manifest == null) {
                message = "runtime_missing: this APK has no bundled runtime"
            }
        }
    }

    fun attachSink(eventSink: EventChannel.EventSink?) {
        sink = eventSink
        eventSink?.let { s ->
            main.post { s.success(statusEnvelope()) }
        }
    }

    fun statusEnvelope(): Map<String, Any?> = mapOf(
        "type" to "status",
        "status" to statusMap(),
    )

    fun statusMap(): Map<String, Any?> = mapOf(
        "phase" to phase,
        "progress" to progress,
        "url" to url,
        "message" to message,
        "version" to version,
        "abi" to manifest?.abi,
    )

    fun install(): Map<String, Any?> {
        val app = appContext ?: return statusMap()
        val man = manifest
        if (man == null) {
            setError("runtime_missing: this APK has no bundled runtime")
            return statusMap()
        }
        synchronized(lock) {
            if (installRunning) return statusMap()
            installRunning = true
        }
        setStatus("installing", 0.0, null, null)
        Thread {
            try {
                RuntimeService.stop(app)
                installer?.install(
                    man,
                    onProgress = { value -> setStatus("installing", value, null, null) },
                    onLog = { line -> log(line) },
                )
                setStatus("installed", 1.0, null, null)
            } catch (e: Exception) {
                log("install failed: ${e.message}")
                setError(e.message ?: "install failed")
            } finally {
                synchronized(lock) { installRunning = false }
            }
        }.also { it.isDaemon = true; it.start() }
        return statusMap()
    }

    fun start(): Map<String, Any?> {
        val app = appContext ?: return statusMap()
        synchronized(lock) {
            if (startRunning || phase == "running") return statusMap()
            val man = manifest ?: run {
                setError("runtime_missing: this APK has no bundled runtime")
                return statusMap()
            }
            if (installer?.isInstalled(man) != true) {
                setError("runtime_not_installed: install the runtime first")
                return statusMap()
            }
            startRunning = true
            stopRequested = false
        }
        setStatus("starting", 0.0, null, null)
        try {
            RuntimeService.start(app)
        } catch (e: Exception) {
            log("foreground service failed: ${e.message}")
        }
        Thread {
            try {
                val launcher = launcher ?: RuntimeLauncher(app).also { launcher = it }
                val address = launcher.start { line -> log(line) }
                if (stopRequested) {
                    launcher.stop()
                    setStatus("installed", 1.0, null, null)
                } else {
                    setStatus("running", 1.0, address, null)
                }
            } catch (e: Exception) {
                log("start failed: ${e.message}")
                launcher?.stop()
                setError(e.message ?: "start failed")
            } finally {
                synchronized(lock) { startRunning = false }
            }
        }.also { it.isDaemon = true; it.start() }
        return statusMap()
    }

    fun stop(): Map<String, Any?> {
        synchronized(lock) {
            stopRequested = true
        }
        Thread {
            launcher?.stop()
            launcher = null
            appContext?.let { RuntimeService.stop(it) }
            setStatus("installed", 1.0, null, null)
            synchronized(lock) { stopRequested = false }
        }.also { it.isDaemon = true; it.start() }
        return statusMap()
    }

    fun reset(): Map<String, Any?> {
        synchronized(lock) {
            stopRequested = true
        }
        Thread {
            launcher?.stop()
            launcher = null
            appContext?.let { RuntimeService.stop(it) }
            installer?.uninstall()
            setStatus("not_installed", 0.0, null, null)
        }.also { it.isDaemon = true; it.start() }
        return statusMap()
    }

    fun logs(): String {
        synchronized(lock) {
            return logs.joinToString("\n")
        }
    }

    /** Copies picked phone files into the runtime's /root/imports and returns
     * the guest paths the agent can read. */
    private fun importFiles(paths: List<String>): List<String> {
        val app = appContext ?: return emptyList()
        val root = File(app.filesDir, "runtime/rootfs/root/imports").apply { mkdirs() }
        val guest = mutableListOf<String>()
        for (raw in paths) {
            val src = File(raw)
            if (!src.isFile) continue
            val safe = src.name
                .replace(Regex("[^A-Za-z0-9._\\-\\u4e00-\\u9fff]"), "_")
                .ifBlank { "file" }
            var dest = File(root, safe)
            var index = 1
            while (dest.exists()) {
                val stem = safe.substringBeforeLast('.', safe)
                val ext = safe.substringAfterLast('.', "")
                dest = File(root, if (ext.isEmpty()) "$stem-$index" else "$stem-$index.$ext")
                index++
            }
            try {
                src.copyTo(dest)
                guest.add("/root/imports/${dest.name}")
            } catch (_: Exception) {
            }
        }
        return guest
    }

    /** Installs a community plugin ZIP into <runtime>/root/.yourtaich/plugins.
     * Accepts either a built package (dist/manifest.json at the ZIP root) or a
     * repository archive with one top-level folder. Existing data/ survives. */
    private fun installPlugin(zipPath: String): Map<String, Any?> {
        val app = appContext ?: return mapOf("ok" to false, "message" to "runtime not ready")
        val pluginsDir = File(app.filesDir, "runtime/rootfs/root/.yourtaich/plugins").apply { mkdirs() }
        val staging = File(app.cacheDir, "plugin-staging")
        staging.deleteRecursively()
        staging.mkdirs()
        try {
            var entries = 0
            var total = 0L
            java.util.zip.ZipInputStream(File(zipPath).inputStream().buffered()).use { zip ->
                while (true) {
                    val entry = zip.nextEntry ?: break
                    entries++
                    if (entries > 20000) throw IllegalStateException("plugin zip has too many entries")
                    val target = File(staging, entry.name.trimStart('/'))
                    if (!target.canonicalPath.startsWith(staging.canonicalPath + File.separator)) {
                        throw IllegalStateException("unsafe path in plugin zip: ${entry.name}")
                    }
                    if (entry.isDirectory) {
                        target.mkdirs()
                    } else {
                        target.parentFile?.mkdirs()
                        target.outputStream().use { out ->
                            val buffer = ByteArray(1 shl 16)
                            while (true) {
                                val read = zip.read(buffer)
                                if (read < 0) break
                                total += read
                                if (total > 200L * 1024 * 1024) throw IllegalStateException("plugin zip is too large")
                                out.write(buffer, 0, read)
                            }
                        }
                    }
                    zip.closeEntry()
                }
            }

            val manifest = findPluginManifest(staging)
                ?: return mapOf("ok" to false, "message" to "no dist/manifest.json in the zip")
            val pluginRoot = manifest.parentFile!!.parentFile!! // .../dist/manifest.json -> package root
            val json = org.json.JSONObject(manifest.readText())
            val id = json.optString("id")
            if (!Regex("^[a-z0-9][a-z0-9-]{0,63}$").matches(id)) {
                return mapOf("ok" to false, "message" to "invalid plugin id: $id")
            }
            val dest = File(pluginsDir, id)
            val keepData = File(dest, "data")
            // Keep the carry outside the staging tree: when the ZIP root is
            // the package root, pluginRoot === staging and would copy it in.
            val dataCarry = File(app.cacheDir, "plugin-data-carry").apply {
                deleteRecursively()
                mkdirs()
            }
            if (keepData.exists()) {
                keepData.copyRecursively(dataCarry, overwrite = true)
            }
            dest.deleteRecursively()
            pluginRoot.copyRecursively(dest, overwrite = true)
            if (dataCarry.exists()) {
                dataCarry.copyRecursively(File(dest, "data"), overwrite = true)
            }
            return mapOf("ok" to true, "id" to id, "name" to json.optString("name", id))
        } catch (e: Exception) {
            return mapOf("ok" to false, "message" to (e.message ?: "install failed"))
        } finally {
            staging.deleteRecursively()
            try { File(zipPath).delete() } catch (_: Exception) {}
        }
    }

    private fun findPluginManifest(root: File): File? {
        val direct = File(root, "dist/manifest.json")
        if (direct.isFile) return direct
        root.listFiles()?.forEach { child ->
            if (child.isDirectory) {
                val nested = File(child, "dist/manifest.json")
                if (nested.isFile) return nested
            }
        }
        return null
    }

    private fun setStatus(
        newPhase: String,
        newProgress: Double,
        newUrl: String?,
        newMessage: String?,
    ) {
        phase = newPhase
        progress = newProgress.coerceIn(0.0, 1.0)
        url = newUrl
        message = newMessage
        emit()
    }

    private fun setError(text: String) {
        phase = "error"
        message = text
        emit()
    }

    private fun emit() {
        val s = sink ?: return
        main.post {
            try {
                s.success(statusEnvelope())
            } catch (_: Exception) {
            }
        }
    }

    private fun log(line: String) {
        val stamped = "${timeFormat.format(Date())}  $line"
        synchronized(lock) {
            logs.addLast(stamped)
            while (logs.size > MAX_LOG_LINES) logs.removeFirst()
        }
        persist(stamped)
        val s = sink
        if (s != null) {
            main.post {
                try {
                    s.success(mapOf("type" to "log", "line" to stamped))
                } catch (_: Exception) {
                }
            }
        }
    }

    private fun persist(line: String) {
        try {
            val app = appContext ?: return
            val file = File(app.filesDir, "runtime/logs/server.log")
            file.parentFile?.mkdirs()
            if (file.length() > 512 * 1024) {
                val tail = file.readLines().takeLast(2000)
                file.writeText(tail.joinToString("\n") + "\n")
            }
            file.appendText(line + "\n")
        } catch (_: Exception) {
        }
    }

    fun handleMethod(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> result.success(statusMap())
            "install" -> result.success(install())
            "start" -> result.success(start())
            "stop" -> result.success(stop())
            "reset" -> result.success(reset())
            "logs" -> result.success(logs())
            "importFiles" -> {
                val paths = call.argument<List<String>>("paths") ?: emptyList()
                result.success(importFiles(paths))
            }
            "installPlugin" -> {
                val path = call.argument<String>("path")
                result.success(if (path == null) mapOf("ok" to false, "message" to "missing path") else installPlugin(path))
            }
            else -> result.notImplemented()
        }
    }
}
