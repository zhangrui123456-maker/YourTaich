package ai.yourtaich.yourtaich.runtime

import android.content.ContentResolver
import android.content.Context
import android.net.Uri
import android.provider.DocumentsContract
import java.io.File
import java.util.Locale

/**
 * Copies a folder picked through the Storage Access Framework into the PRoot
 * runtime's /root/workspace. SAF grants read access to that one tree, so no
 * broad storage permission is requested and nothing else on the phone is
 * exposed. The copy is bounded to keep a runaway folder from filling /data.
 */
object WorkspaceImporter {
    private const val MAX_FILES = 20_000
    private const val MAX_BYTES = 2L * 1024 * 1024 * 1024

    private class LimitExceeded(message: String) : Exception(message)

    private class Stats {
        var files = 0
        var bytes = 0L
    }

    fun copyTree(context: Context, tree: Uri): Map<String, Any?> {
        val resolver = context.contentResolver
        val workspaceRoot = File(context.filesDir, "runtime/rootfs/root/workspace")
        var destination: File? = null
        return try {
            workspaceRoot.mkdirs()
            val rootId = DocumentsContract.getTreeDocumentId(tree)
            val rootUri = DocumentsContract.buildDocumentUriUsingTree(tree, rootId)
            val display = resolver.query(rootUri, arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME), null, null, null)
                ?.use { if (it.moveToFirst()) it.getString(0) else null }
                ?: "workspace"
            val base = safeName(display)
            var dest = File(workspaceRoot, base)
            var index = 1
            while (dest.exists()) {
                dest = File(workspaceRoot, "$base-$index")
                index++
            }
            destination = dest
            if (!dest.mkdirs()) throw IllegalStateException("cannot create the workspace folder")

            val stats = Stats()
            copyChildren(resolver, tree, rootId, dest, stats)

            if (stats.files == 0) {
                dest.deleteRecursively()
                return mapOf("ok" to false, "empty" to true, "message" to "folder is empty")
            }
            mapOf(
                "ok" to true,
                "path" to "/root/workspace/${dest.name}/",
                "files" to stats.files,
                "bytes" to stats.bytes,
            )
        } catch (e: LimitExceeded) {
            destination?.deleteRecursively()
            mapOf("ok" to false, "message" to (e.message ?: "folder is too large"))
        } catch (e: Exception) {
            destination?.deleteRecursively()
            mapOf("ok" to false, "message" to (e.message ?: "copy failed"))
        }
    }

    private fun copyChildren(
        resolver: ContentResolver,
        tree: Uri,
        parentId: String,
        dir: File,
        stats: Stats,
    ) {
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(tree, parentId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
            DocumentsContract.Document.COLUMN_SIZE,
        )
        val used = HashSet<String>()
        resolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            while (cursor.moveToNext()) {
                val id = cursor.getString(0) ?: continue
                val name = uniqueName(used, safeName(cursor.getString(1) ?: "file"))
                val mime = cursor.getString(2) ?: ""
                val size = if (cursor.isNull(3)) 0L else cursor.getLong(3)
                val target = File(dir, name)
                if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                    if (!target.mkdirs()) continue
                    copyChildren(resolver, tree, id, target, stats)
                } else {
                    stats.files++
                    if (stats.files > MAX_FILES) throw LimitExceeded("folder has too many files")
                    if (stats.bytes + size > MAX_BYTES) throw LimitExceeded("folder is too large")
                    val documentUri = DocumentsContract.buildDocumentUriUsingTree(tree, id)
                    resolver.openInputStream(documentUri)?.use { input ->
                        target.outputStream().use { output -> input.copyTo(output, 1 shl 16) }
                    } ?: continue
                    stats.bytes += target.length()
                }
            }
        }
    }

    private fun safeName(raw: String): String {
        val cleaned = raw
            .replace(Regex("[\\\\/:*?\"<>|\u0000-\u001f]"), "_")
            .trim()
            .trim('.')
            .take(120)
        return cleaned.ifBlank { "file" }
    }

    private fun uniqueName(used: MutableSet<String>, raw: String): String {
        var name = raw
        var index = 1
        while (!used.add(name.lowercase(Locale.ROOT))) {
            val stem = raw.substringBeforeLast('.', raw)
            val ext = raw.substringAfterLast('.', "")
            name = if (ext.isEmpty() || stem == raw) "$raw-$index" else "$stem-$index.$ext"
            index++
        }
        return name
    }
}
