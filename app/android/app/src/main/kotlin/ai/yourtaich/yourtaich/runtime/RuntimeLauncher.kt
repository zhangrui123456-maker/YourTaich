package ai.yourtaich.yourtaich.runtime

import android.content.Context
import java.io.File
import java.net.HttpURLConnection
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.Socket
import java.net.URL

/**
 * Starts the packaged Next.js server inside the PRoot Ubuntu userland.
 *
 * Everything the server needs is inside the rootfs: Node at /opt/node, the
 * standalone LearnHarness build at /opt/yourtaich/app, and writable data at
 * /root/.yourtaich. The phone side only provides PRoot and its loader from
 * nativeLibraryDir, plus a loopback port.
 */
class RuntimeLauncher(private val context: Context) {

    private var process: Process? = null
    private var port: Int = 0
    private var readerThread: Thread? = null

    @Volatile private var stopped = false

    fun start(onLog: (String) -> Unit): String {
        stopped = false
        val runtimeDir = File(context.filesDir, "runtime")
        val rootfs = File(runtimeDir, "rootfs")
        if (!File(rootfs, "opt/yourtaich/app/server.js").isFile) {
            throw IllegalStateException("runtime_missing: server.js not found — install the runtime first")
        }

        BuiltinPlugins.ensure(context)

        val nativeLib = context.applicationInfo.nativeLibraryDir
        val proot = File(nativeLib, "libproot.so")
        val loader = File(nativeLib, "libproot-loader.so")
        if (!proot.isFile) {
            throw IllegalStateException("runtime_missing: libproot.so missing from the APK")
        }

        val tmp = File(context.cacheDir, "proot-tmp").apply { mkdirs() }
        val l2s = File(rootfs, "root/.l2s").apply { mkdirs() }
        val shm = File(rootfs, "var/lib/yourtaich/shm").apply { mkdirs() }
        val empty = File(rootfs, "var/lib/yourtaich/empty").apply { mkdirs() }
        File(rootfs, "root/.yourtaich/data").mkdirs()
        File(rootfs, "root/.yourtaich/auth.json").let { if (!it.exists()) it.writeText("{}") }
        File(rootfs, "root/.yourtaich/logs").mkdirs()

        port = freePort()

        val guestEnv = mutableListOf(
            "HOME=/root",
            "USER=root",
            "LOGNAME=root",
            "SHELL=/bin/bash",
            "PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin",
            "LANG=C.UTF-8",
            "LC_ALL=C.UTF-8",
            "TERM=xterm-256color",
            "TMPDIR=/tmp",
            "NODE_ENV=production",
            "PORT=$port",
            "HOSTNAME=127.0.0.1",
            "LH_DATA_DIR=/root/.yourtaich/data",
            "LH_AUTH_FILE=/root/.yourtaich/auth.json",
            "NODE_OPTIONS=--dns-result-order=ipv4first --max-old-space-size=${maxHeapMb()}",
        )

        val cmd = mutableListOf(
            proot.absolutePath,
            "--kill-on-exit",
            "--link2symlink",
            "--sysvipc",
            "-L",
            "-0",
            "--rootfs=${rootfs.absolutePath}",
            "--cwd=/root",
            "-b", "/dev",
            "-b", "/proc",
            "-b", "/sys",
            "-b", "${shm.absolutePath}:/dev/shm",
        )
        if (File("/system").exists()) {
            cmd.addAll(listOf("-b", "/system"))
        }
        if (File("/apex").exists()) {
            cmd.addAll(listOf("-b", "/apex"))
        }
        cmd.addAll(
            listOf(
                "/usr/bin/env",
                "-i",
            ),
        )
        cmd.addAll(guestEnv)
        cmd.addAll(
            listOf(
                "/opt/node/bin/node",
                "/opt/yourtaich/app/server.js",
            ),
        )

        onLog("starting runtime on 127.0.0.1:$port")
        val builder = ProcessBuilder(cmd)
            .directory(rootfs)
            .redirectErrorStream(true)
        val env = builder.environment()
        env.clear()
        env["PATH"] = "/system/bin:/system/xbin"
        env["HOME"] = context.filesDir.absolutePath
        env["TMPDIR"] = tmp.absolutePath
        env["ANDROID_ROOT"] = System.getenv("ANDROID_ROOT") ?: "/system"
        env["ANDROID_DATA"] = System.getenv("ANDROID_DATA") ?: "/data"
        env["PROOT_TMP_DIR"] = tmp.absolutePath
        env["PROOT_LOADER"] = loader.absolutePath
        env["PROOT_L2S_DIR"] = l2s.absolutePath
        env["LD_LIBRARY_PATH"] = nativeLib
        env["PROOT_NO_SECCOMP"] = "1"

        val proc = builder.start()
        process = proc

        readerThread = Thread {
            try {
                proc.inputStream.bufferedReader().useLines { lines ->
                    lines.forEach { line ->
                        if (!stopped) onLog(line)
                    }
                }
            } catch (_: Exception) {
            }
        }.also { it.isDaemon = true; it.start() }

        // Wait for Next to answer HTTP. A cold start on a phone can take a
        // while; the budget matches the desktop shell's patience.
        val deadline = System.currentTimeMillis() + 180_000
        var lastError: String? = null
        while (System.currentTimeMillis() < deadline) {
            if (!proc.isAlive) {
                throw IllegalStateException(
                    "runtime_exited: the server process exited (${proc.exitValue()}). See logs.",
                )
            }
            if (healthy(port)) {
                onLog("runtime ready at http://127.0.0.1:$port")
                return "http://127.0.0.1:$port"
            }
            try {
                Thread.sleep(700)
            } catch (_: InterruptedException) {
                break
            }
            lastError = "waiting for the server on 127.0.0.1:$port"
        }
        stop()
        throw IllegalStateException("runtime_timeout: ${lastError ?: "server did not become ready"}")
    }

    fun stop() {
        stopped = true
        val proc = process ?: return
        process = null
        try {
            proc.destroy()
            if (!proc.waitFor(5, java.util.concurrent.TimeUnit.SECONDS)) {
                proc.destroyForcibly()
            }
        } catch (_: Exception) {
            try {
                proc.destroyForcibly()
            } catch (_: Exception) {
            }
        }
        readerThread = null
    }

    fun isRunning(): Boolean = process?.isAlive == true

    fun port(): Int = port

    private fun healthy(port: Int): Boolean {
        // PRoot needs the TCP connect to succeed first; an HTTP probe alone
        // can hang on a half-started socket.
        try {
            Socket().use { socket ->
                socket.connect(InetSocketAddress("127.0.0.1", port), 500)
            }
        } catch (_: Exception) {
            return false
        }
        return try {
            val connection = URL("http://127.0.0.1:$port/").openConnection() as HttpURLConnection
            connection.connectTimeout = 1500
            connection.readTimeout = 2500
            connection.instanceFollowRedirects = false
            val code = connection.responseCode
            connection.disconnect()
            code in 200..499
        } catch (_: Exception) {
            false
        }
    }

    private fun freePort(): Int {
        ServerSocket(0).use { socket ->
            socket.reuseAddress = true
            return socket.localPort
        }
    }

    private fun maxHeapMb(): Int {
        val mb = (Runtime.getRuntime().maxMemory() / (1024 * 1024)).toInt()
        return (mb / 3).coerceIn(256, 1536)
    }
}
