package com.animai.rafiq

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream

class MainActivity : FlutterActivity() {
    // flutter_overlay_window يدير كل شيء
    private val vaultChannel = "rafiq/model_vault"
    private val vaultDir = "RafiqModels"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, vaultChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "exportModel" -> exportModel(call, result)
                    "listVault" -> listVault(result)
                    "deleteVaultFile" -> deleteVaultFile(call, result)
                    else -> result.notImplemented()
                }
            }
    }

    /// Streams an installed `.litertlm` file into shared storage
    /// (`Download/RafiqModels`) so it survives app uninstall, plus a small
    /// `.json` sidecar recording where the file originally came from.
    /// Streaming (never whole-file-in-memory) keeps 500MB+ models safe.
    /// Shared Downloads need API 29+; older devices get a clean error.
    private fun exportModel(call: MethodCall, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.error("UNSUPPORTED", "Shared model vault needs Android 10+.", null)
            return
        }
        val sourcePath = call.argument<String>("sourcePath")
            ?: return result.error("ARGS", "sourcePath missing", null)
        val fileName = call.argument<String>("fileName")
            ?: return result.error("ARGS", "fileName missing", null)
        val sourceUrl = call.argument<String>("sourceUrl")
        try {
            val resolver = applicationContext.contentResolver
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                put(MediaStore.Downloads.MIME_TYPE, "application/octet-stream")
                put(
                    MediaStore.Downloads.RELATIVE_PATH,
                    "${Environment.DIRECTORY_DOWNLOADS}/$vaultDir",
                )
            }
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: return result.error("IO", "MediaStore insert failed", null)
            var copied = 0L
            val buffer = ByteArray(64 * 1024)
            FileInputStream(File(sourcePath)).use { input ->
                resolver.openOutputStream(uri)?.use { output ->
                    while (true) {
                        val read = input.read(buffer)
                        if (read <= 0) break
                        output.write(buffer, 0, read)
                        copied += read
                    }
                } ?: return result.error("IO", "Could not open vault output", null)
            }
            // MediaStore keeps SIZE at 0 for rows it never scanned, and the
            // vault list reads that column back — so every exported model
            // rendered as "(~0 MB)". Best effort: a refused column write must
            // not fail an export that already succeeded.
            try {
                resolver.update(
                    uri,
                    ContentValues().apply { put(MediaStore.Downloads.SIZE, copied) },
                    null,
                    null,
                )
            } catch (e: Exception) {
                android.util.Log.w("RafiqVault", "SIZE update refused", e)
            }
            val safeUrl = (sourceUrl ?: "").replace("\\", "\\\\").replace("\"", "\\\"")
            val sidecar = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, "$fileName.json")
                put(MediaStore.Downloads.MIME_TYPE, "application/json")
                put(
                    MediaStore.Downloads.RELATIVE_PATH,
                    "${Environment.DIRECTORY_DOWNLOADS}/$vaultDir",
                )
            }
            val sidecarUri =
                resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, sidecar)
            if (sidecarUri != null) {
                resolver.openOutputStream(sidecarUri)?.use { out ->
                    val json =
                        "{\"fileName\":\"$fileName\",\"sourceUrl\":\"$safeUrl\"," +
                            "\"exportedAt\":${System.currentTimeMillis()}}"
                    out.write(json.toByteArray())
                }
            }
            result.success(uri.toString())
        } catch (e: Exception) {
            result.error("IO", e.message, null)
        }
    }

    /// Lists `.litertlm` files previously exported to the shared vault.
    private fun listVault(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.success(emptyList<Map<String, Any>>())
            return
        }
        try {
            val resolver = applicationContext.contentResolver
            val found = mutableListOf<Map<String, Any>>()
            resolver.query(
                MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                arrayOf(
                    MediaStore.Downloads.DISPLAY_NAME,
                    MediaStore.Downloads.SIZE,
                    MediaStore.MediaColumns.DATA,
                ),
                "${MediaStore.Downloads.RELATIVE_PATH} LIKE ?",
                arrayOf("%$vaultDir%"),
                null,
            )?.use { cursor ->
                val nameCol =
                    cursor.getColumnIndexOrThrow(MediaStore.Downloads.DISPLAY_NAME)
                val sizeCol =
                    cursor.getColumnIndexOrThrow(MediaStore.Downloads.SIZE)
                val dataCol = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                while (cursor.moveToNext()) {
                    val name = cursor.getString(nameCol) ?: continue
                    if (!name.endsWith(".litertlm", ignoreCase = true)) continue
                    var sizeBytes = cursor.getLong(sizeCol)
                    if (sizeBytes <= 0L && dataCol >= 0) {
                        // Rows exported before SIZE was recorded still know
                        // where they sit on disk.
                        val path = cursor.getString(dataCol)
                        if (path != null) sizeBytes = File(path).length()
                    }
                    found.add(
                        mapOf(
                            "name" to name,
                            "sizeBytes" to sizeBytes,
                        ),
                    )
                }
            }
            result.success(found)
        } catch (e: Exception) {
            result.error("IO", e.message, null)
        }
    }

    /// Deletes a vault `.litertlm` file and its sidecar by display name.
    private fun deleteVaultFile(call: MethodCall, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.error("UNSUPPORTED", "Shared model vault needs Android 10+.", null)
            return
        }
        val fileName = call.argument<String>("fileName")
            ?: return result.error("ARGS", "fileName missing", null)
        try {
            val resolver = applicationContext.contentResolver
            var deleted = 0
            for (candidate in listOf(fileName, "$fileName.json")) {
                val found = resolver.query(
                    MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                    arrayOf(MediaStore.Downloads._ID),
                    "${MediaStore.Downloads.DISPLAY_NAME} = ? AND " +
                        "${MediaStore.Downloads.RELATIVE_PATH} LIKE ?",
                    arrayOf(candidate, "%$vaultDir%"),
                    null,
                )
                found?.use { cursor ->
                    val idCol =
                        cursor.getColumnIndexOrThrow(MediaStore.Downloads._ID)
                    while (cursor.moveToNext()) {
                        val uri = android.net.Uri.withAppendedPath(
                            MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                            cursor.getLong(idCol).toString(),
                        )
                        deleted += resolver.delete(uri, null, null)
                    }
                }
            }
            result.success(deleted)
        } catch (e: Exception) {
            result.error("IO", e.message, null)
        }
    }
}
