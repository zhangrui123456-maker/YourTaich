package ai.yourtaich.yourtaich.runtime

import android.content.Context
import org.json.JSONObject

/**
 * The manifest that ships beside the runtime archive in assets/runtime/.
 *
 * schema 1: one rootfs archive for the device ABI.
 */
data class RuntimeManifest(
    val schema: Int,
    val version: String,
    val abi: String,
    val archive: String,
    val sha256: String?,
    val bytes: Long,
    val uncompressedBytes: Long,
) {
    companion object {
        const val ASSET_DIR = "runtime"

        fun load(context: Context): RuntimeManifest? {
            return try {
                context.assets.open("$ASSET_DIR/manifest.json").use { input ->
                    val json = JSONObject(input.bufferedReader().readText())
                    RuntimeManifest(
                        schema = json.optInt("schema", 1),
                        version = json.optString("version", "0"),
                        abi = json.optString("abi", ""),
                        archive = json.optString("archive", "rootfs.tar.xz"),
                        sha256 = json.optString("sha256").takeIf { it.isNotBlank() },
                        bytes = json.optLong("bytes", 0L),
                        uncompressedBytes = json.optLong("uncompressedBytes", 0L),
                    )
                }
            } catch (_: Exception) {
                null
            }
        }
    }
}
