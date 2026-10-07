package com.animai.rafiq

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.EventChannel
import android.content.pm.PackageManager
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val vaultChannel = "rafiq/model_vault"
    private val vaultDir = "RafiqModels"
    private val permissionsChannel = "rafiq/permissions"
    private val systemChannel = "rafiq/system"
    private val senseChannel = "rafiq/sense"
    private var sense: WorldSense? = null
    private var pendingActivityResult: MethodChannel.Result? = null
    private val activityRequestCode = 4711

    /// Copying a 500 MB+ model takes many seconds: it must never run on the
    /// main thread (that is an ANR). One background thread, results posted
    /// back to the main looper as the Flutter channel requires.
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, vaultChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "exportModel" -> background(result) { exportModel(call) }
                    "listVault" -> background(result) { listVault() }
                    "deleteVaultFile" -> background(result) { deleteVaultFile(call) }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, permissionsChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "activityRecognition" -> requestActivityRecognition(result)
                    else -> result.notImplemented()
                }
            }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, senseChannel)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    sense?.stop()
                    sense = WorldSense(this@MainActivity, events).also { it.start() }
                }

                override fun onCancel(arguments: Any?) {
                    sense?.stop()
                    sense = null
                }
            })
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, systemChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // ACTION_DIAL only opens the dialer with the number typed
                    // in; the user presses call. No CALL_PHONE permission.
                    "dial" -> startSafely(
                        Intent(Intent.ACTION_DIAL, Uri.parse("tel:" + (call.argument<String>("number") ?: ""))),
                        result,
                    )
                    "openUrl" -> startSafely(
                        Intent(Intent.ACTION_VIEW, Uri.parse(call.argument<String>("url") ?: "")),
                        result,
                    )
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        sense?.stop()
        sense = null
        super.onDestroy()
    }

    private fun startSafely(intent: Intent, result: MethodChannel.Result) {
        try {
            startActivity(intent)
            result.success(true)
        } catch (e: ActivityNotFoundException) {
            result.success(false)
        }
    }

    /// Step counting needs ACTIVITY_RECOGNITION on Android 10+; asked only
    /// when the user turns on walks with the pet.
    private fun requestActivityRecognition(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.success(true)
            return
        }
        val permission = Manifest.permission.ACTIVITY_RECOGNITION
        if (checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED) {
            result.success(true)
            return
        }
        pendingActivityResult?.success(false)
        pendingActivityResult = result
        requestPermissions(arrayOf(permission), activityRequestCode)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == activityRequestCode) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingActivityResult?.success(granted)
            pendingActivityResult = null
        }
    }

    override fun onDestroy() {
        io.shutdown()
        super.onDestroy()
    }

    private class VaultError(val code: String, message: String) : Exception(message)

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        io.execute {
            try {
                val value = work()
                main.post { result.success(value) }
            } catch (e: VaultError) {
                main.post { result.error(e.code, e.message, null) }
            } catch (e: Exception) {
                main.post { result.error("IO", e.message, null) }
            }
        }
    }

    private fun jsonString(value: String): String =
        "\"" + value.replace("\\", "\\\\").replace("\"", "\\\"") + "\""

    /// Streams an installed `.litertlm` file into shared storage
    /// (`Download/RafiqModels`) plus a small `.json` sidecar recording where
    /// it came from. The entry stays IS_PENDING (invisible) until the copy is
    /// complete, and is deleted if the copy fails, so a half-written model
    /// can never be linked back later.
    private fun exportModel(call: MethodCall): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            throw VaultError("UNSUPPORTED", "Shared model vault needs Android 10+.")
        }
        val sourcePath = call.argument<String>("sourcePath")
            ?: throw VaultError("ARGS", "sourcePath missing")
        val fileName = call.argument<String>("fileName")
            ?: throw VaultError("ARGS", "fileName missing")
        val sourceUrl = call.argument<String>("sourceUrl") ?: ""
        val resolver = applicationContext.contentResolver

        // An earlier export of the same file is replaced, not duplicated.
        deleteByName(fileName)
        deleteByName("$fileName.json")

        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, fileName)
            put(MediaStore.Downloads.MIME_TYPE, "application/octet-stream")
            put(MediaStore.Downloads.RELATIVE_PATH, "${Environment.DIRECTORY_DOWNLOADS}/$vaultDir")
            put(MediaStore.Downloads.IS_PENDING, 1)
        }
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            ?: throw VaultError("IO", "MediaStore insert failed")
        try {
            FileInputStream(File(sourcePath)).use { input ->
                val output = resolver.openOutputStream(uri)
                    ?: throw VaultError("IO", "Could not open vault output")
                output.use { input.copyTo(it, 1 shl 20) }
            }
            values.clear()
            values.put(MediaStore.Downloads.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }

        val sidecar = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, "$fileName.json")
            put(MediaStore.Downloads.MIME_TYPE, "application/json")
            put(MediaStore.Downloads.RELATIVE_PATH, "${Environment.DIRECTORY_DOWNLOADS}/$vaultDir")
        }
        resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, sidecar)?.let { sidecarUri ->
            resolver.openOutputStream(sidecarUri)?.use { out ->
                val json = "{\"fileName\":${jsonString(fileName)}," +
                    "\"sourceUrl\":${jsonString(sourceUrl)}," +
                    "\"exportedAt\":${System.currentTimeMillis()}}"
                out.write(json.toByteArray())
            }
        }
        return uri.toString()
    }

    /// Lists `.litertlm` files previously exported to the shared vault.
    private fun listVault(): List<Map<String, Any>> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return emptyList()
        val found = mutableListOf<Map<String, Any>>()
        applicationContext.contentResolver.query(
            MediaStore.Downloads.EXTERNAL_CONTENT_URI,
            arrayOf(MediaStore.Downloads.DISPLAY_NAME, MediaStore.Downloads.SIZE),
            "${MediaStore.Downloads.RELATIVE_PATH} LIKE ?",
            arrayOf("%$vaultDir%"),
            null,
        )?.use { cursor ->
            val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Downloads.DISPLAY_NAME)
            val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Downloads.SIZE)
            while (cursor.moveToNext()) {
                val name = cursor.getString(nameCol) ?: continue
                if (!name.endsWith(".litertlm", ignoreCase = true)) continue
                found.add(mapOf("name" to name, "sizeBytes" to cursor.getLong(sizeCol)))
            }
        }
        return found
    }

    private fun deleteByName(name: String): Int {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return 0
        val resolver = applicationContext.contentResolver
        var deleted = 0
        resolver.query(
            MediaStore.Downloads.EXTERNAL_CONTENT_URI,
            arrayOf(MediaStore.Downloads._ID),
            "${MediaStore.Downloads.DISPLAY_NAME} = ? AND ${MediaStore.Downloads.RELATIVE_PATH} LIKE ?",
            arrayOf(name, "%$vaultDir%"),
            null,
        )?.use { cursor ->
            val idCol = cursor.getColumnIndexOrThrow(MediaStore.Downloads._ID)
            while (cursor.moveToNext()) {
                val uri = android.net.Uri.withAppendedPath(
                    MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                    cursor.getLong(idCol).toString(),
                )
                deleted += resolver.delete(uri, null, null)
            }
        }
        return deleted
    }

    /// Deletes a vault `.litertlm` file and its sidecar by display name.
    private fun deleteVaultFile(call: MethodCall): Int {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            throw VaultError("UNSUPPORTED", "Shared model vault needs Android 10+.")
        }
        val fileName = call.argument<String>("fileName")
            ?: throw VaultError("ARGS", "fileName missing")
        return deleteByName(fileName) + deleteByName("$fileName.json")
    }
}
