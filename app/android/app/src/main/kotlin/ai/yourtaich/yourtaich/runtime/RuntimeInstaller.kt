package ai.yourtaich.yourtaich.runtime

import android.content.Context
import org.apache.commons.compress.archivers.tar.TarArchiveEntry
import org.apache.commons.compress.archivers.tar.TarArchiveInputStream
import org.tukaani.xz.XZInputStream
import java.io.BufferedInputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.nio.file.Files
import java.nio.file.Paths
import java.security.MessageDigest

/**
 * Installs the packaged rootfs into filesDir/runtime/rootfs.
 *
 * The archive is a plain Ubuntu userland plus Node and the YourTaich server.
 * Extraction is staging-first: a failed install never destroys the working
 * rootfs, and /root/.yourtaich (learning data + auth) is carried across
 * reinstalls.
 */
class RuntimeInstaller(private val context: Context) {

    private val runtimeDir = File(context.filesDir, "runtime")
    private val rootfs = File(runtimeDir, "rootfs")
    private val staging = File(runtimeDir, "staging")
    private val carry = File(runtimeDir, "home.carry")
    private val versionFile = File(runtimeDir, "rootfs.version")

    fun isInstalled(manifest: RuntimeManifest?): Boolean {
        if (manifest == null) return false
        val server = File(rootfs, "opt/yourtaich/app/server.js")
        if (!server.isFile) return false
        val installed = try {
            versionFile.readText().trim()
        } catch (_: Exception) {
            ""
        }
        return installed == manifest.version
    }

    fun installedVersion(): String? = try {
        versionFile.readText().trim().ifBlank { null }
    } catch (_: Exception) {
        null
    }

    fun install(
        manifest: RuntimeManifest,
        onProgress: (Double) -> Unit,
        onLog: (String) -> Unit,
    ) {
        runtimeDir.mkdirs()

        // 1) Copy the archive out of assets (progress 0..0.18).
        val archive = File(context.cacheDir, "yourtaich-runtime.tar.xz")
        if (archive.exists()) archive.delete()
        try {
            context.assets.open("${RuntimeManifest.ASSET_DIR}/${manifest.archive}").use { input ->
                FileOutputStream(archive).use { output ->
                    val total = manifest.bytes.takeIf { it > 0 } ?: input.available().toLong()
                    val buffer = ByteArray(1 shl 16)
                    var copied = 0L
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) break
                        output.write(buffer, 0, read)
                        copied += read
                        if (total > 0) onProgress(0.18 * (copied.toDouble() / total))
                    }
                }
            }
        } catch (e: Exception) {
            throw IllegalStateException("runtime_missing: no packaged runtime archive (${manifest.archive})", e)
        }

        // 2) Verify the pinned digest before touching anything.
        manifest.sha256?.let { expected ->
            onLog("verifying runtime archive…")
            val actual = sha256(archive)
            if (!actual.equals(expected, ignoreCase = true)) {
                archive.delete()
                throw IllegalStateException("runtime_corrupt: archive sha256 $actual != $expected")
            }
        }

        // 3) Carry learning data across the swap.
        val data = File(rootfs, "root/.yourtaich")
        if (data.exists()) {
            onLog("preserving learning data…")
            carry.deleteRecursively()
            copyRecursively(data, File(carry, ".yourtaich"))
        }

        // 4) Extract into staging.
        staging.deleteRecursively()
        staging.mkdirs()
        val totalBytes = manifest.uncompressedBytes.takeIf { it > 0 } ?: archive.length()
        var extracted = 0L
        var lastProgress = 0.0
        try {
            FileInputStream(archive).use { fileIn ->
                BufferedInputStream(fileIn).use { buffered ->
                    XZInputStream(buffered).use { xz ->
                        TarArchiveInputStream(xz).use { tar ->
                            while (true) {
                                val entry = tar.nextEntry as? TarArchiveEntry ?: break
                                val target = safeTarget(staging, entry.name)
                                when {
                                    entry.isDirectory -> {
                                        target.mkdirs()
                                        applyMode(target, entry.mode)
                                    }

                                    entry.isSymbolicLink -> {
                                        target.parentFile?.mkdirs()
                                        try {
                                            target.delete()
                                            Files.createSymbolicLink(
                                                target.toPath(),
                                                Paths.get(entry.linkName),
                                            )
                                        } catch (e: Exception) {
                                            onLog("symlink skipped ${entry.name}: ${e.message}")
                                        }
                                    }

                                    entry.isLink -> {
                                        val linked = safeTarget(staging, entry.linkName)
                                        try {
                                            target.parentFile?.mkdirs()
                                            target.delete()
                                            if (linked.isFile) {
                                                linked.copyTo(target, overwrite = true)
                                            }
                                        } catch (e: Exception) {
                                            onLog("hardlink skipped ${entry.name}: ${e.message}")
                                        }
                                    }

                                    else -> {
                                        target.parentFile?.mkdirs()
                                        FileOutputStream(target).use { out ->
                                            tar.copyTo(out)
                                        }
                                        applyMode(target, entry.mode)
                                        extracted += entry.size.coerceAtLeast(0)
                                    }
                                }
                                if (!entry.isDirectory && entry.size > 0) {
                                    val p = 0.18 + 0.78 * (extracted.toDouble() / totalBytes.coerceAtLeast(1))
                                    if (p - lastProgress > 0.004) {
                                        lastProgress = p
                                        onProgress(p.coerceAtMost(0.97))
                                    }
                                }
                            }
                        }
                    }
                }
            }
        } catch (e: Exception) {
            staging.deleteRecursively()
            throw IllegalStateException("runtime_extract_failed: ${e.message}", e)
        }

        // 5) Restore carried data, stamp the version, swap atomically.
        if (carry.exists()) {
            val restored = File(staging, "root/.yourtaich")
            restored.parentFile?.mkdirs()
            if (restored.exists()) restored.deleteRecursively()
            copyRecursively(File(carry, ".yourtaich"), restored)
        }
        File(staging, "opt/yourtaich/app/server.js").let {
            if (!it.isFile) {
                staging.deleteRecursively()
                throw IllegalStateException("runtime_invalid: server.js missing from archive")
            }
        }
        rootfs.deleteRecursively()
        if (!staging.renameTo(rootfs)) {
            // renameTo can fail across filesystems; fall back to a copy.
            copyRecursively(staging, rootfs)
            staging.deleteRecursively()
        }
        versionFile.writeText(manifest.version)
        archive.delete()
        onProgress(1.0)
        onLog("runtime ${manifest.version} installed")
    }

    fun uninstall() {
        rootfs.deleteRecursively()
        staging.deleteRecursively()
        versionFile.delete()
    }

    private fun safeTarget(root: File, name: String): File {
        val clean = name.trimStart('/')
        val target = File(root, clean)
        val rootPath = root.canonicalPath + File.separator
        val targetPath = target.canonicalPath
        if (!targetPath.startsWith(rootPath) && targetPath != root.canonicalPath) {
            throw IllegalStateException("unsafe path in archive: $name")
        }
        return target
    }

    private fun applyMode(file: File, mode: Int) {
        try {
            file.setReadable(true, false)
            file.setWritable(true, false)
            // Any of the three POSIX execute bits (0o111 = 73).
            file.setExecutable(mode and 73 != 0, false)
        } catch (_: Exception) {
        }
    }

    private fun copyRecursively(from: File, to: File) {
        if (from.isDirectory) {
            to.mkdirs()
            from.listFiles()?.forEach { copyRecursively(it, File(to, it.name)) }
        } else if (from.isFile) {
            to.parentFile?.mkdirs()
            from.copyTo(to, overwrite = true)
        }
    }

    private fun sha256(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        FileInputStream(file).use { input ->
            val buffer = ByteArray(1 shl 16)
            while (true) {
                val read = input.read(buffer)
                if (read < 0) break
                digest.update(buffer, 0, read)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }
}
