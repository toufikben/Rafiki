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
    private val callChannel = "rafiq/call"
    private var call: CallListener? = null
    private var hear: HearWindow? = null
    private var nearby: NearbyPlay? = null
    private var pendingNearbyResult: MethodChannel.Result? = null
    private val nearbyRequestCode = 4712
    private var systemMethods: MethodChannel? = null

    /// A visit link that opened the app, kept until Flutter asks for it.
    private var pendingLink: String? = null

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val link = intent.dataString ?: return
        if (link.startsWith("animai://")) {
            pendingLink = link
            systemMethods?.invokeMethod("link", link)
        }
    }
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
                    "nearby" -> requestNearby(result)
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
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, callChannel)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    call?.stop()
                    call = CallListener(this@MainActivity, events).also { it.start() }
                }

                override fun onCancel(arguments: Any?) {
                    hear?.stop()
                    call?.stop()
                    call = null
                }
            })
        val nearbyChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rafiq/nearby")
        nearby = NearbyPlay(this, nearbyChannel)
        nearbyChannel.setMethodCallHandler { request, result ->
            val play = nearby
            if (play == null) {
                result.error("unavailable", null, null)
                return@setMethodCallHandler
            }
            try {
                when (request.method) {
                    "start" -> play.start(request.argument<String>("name") ?: "AnimAi")
                    "connect" -> play.connect(request.argument<String>("id")!!)
                    "accept" -> play.accept(request.argument<String>("id")!!)
                    "reject" -> play.reject(request.argument<String>("id")!!)
                    "send" -> play.send(request.argument<String>("id")!!, request.argument<String>("text")!!)
                    "stop" -> play.stop()
                    else -> {
                        result.notImplemented()
                        return@setMethodCallHandler
                    }
                }
                result.success(null)
            } catch (e: Exception) {
                result.error("nearby", e.message, null)
            }
        }
        val hearChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rafiq/hear")
        hear = HearWindow(this, hearChannel)
        hearChannel.setMethodCallHandler { request, result ->
            when (request.method) {
                "start" -> {
                    val listener = call
                    val locale = request.argument<String>("locale") ?: "ar-SA"
                    val seconds = request.argument<Int>("seconds") ?: 7
                    val also = request.argument<List<String>>("also") ?: emptyList()
                    result.success(listener != null && hear?.start(listener, locale, seconds, also) == true)
                }
                "stop" -> {
                    hear?.stop()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        intent?.dataString?.takeIf { it.startsWith("animai://") }?.let { pendingLink = it }
        systemMethods = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, systemChannel)
        systemMethods!!
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "takeLink" -> {
                        result.success(pendingLink)
                        pendingLink = null
                    }
                    "shareText" -> startSafely(
                        Intent.createChooser(
                            Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_TEXT, call.argument<String>("text") ?: "")
                            },
                            null,
                        ),
                        result,
                    )
                    // ACTION_DIAL only opens the dialer with the number typed
                    // in; the user presses call. No CALL_PHONE permission.
                    "dial" -> startSafely(
                        Intent(Intent.ACTION_DIAL, Uri.parse("tel:" + (call.argument<String>("number") ?: ""))),
                        result,
                    )
                    "shareImage" -> shareImage(call, result)
                    "screenTimeToday" -> background(result) { screenTimeToday() }
                    "openUsageAccess" -> startSafely(
                        Intent(android.provider.Settings.ACTION_USAGE_ACCESS_SETTINGS),
                        result,
                    )
                    "openUrl" -> startSafely(
                        Intent(Intent.ACTION_VIEW, Uri.parse(call.argument<String>("url") ?: "")),
                        result,
                    )
                    // Google Play's in-app review sheet. Play decides whether
                    // it actually shows (quota); the app never learns the rating.
                    "requestReview" -> {
                        val manager = com.google.android.play.core.review.ReviewManagerFactory.create(this@MainActivity)
                        manager.requestReviewFlow().addOnCompleteListener { request ->
                            if (request.isSuccessful) {
                                manager.launchReviewFlow(this@MainActivity, request.result)
                                    .addOnCompleteListener { result.success(true) }
                            } else {
                                result.success(false)
                            }
                        }
                    }
                    // The store page, for the "Rate AnimAi" button.
                    "openStore" -> {
                        val market = Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$packageName"))
                        try {
                            startActivity(market)
                            result.success(true)
                        } catch (e: ActivityNotFoundException) {
                            startSafely(
                                Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=$packageName")),
                                result,
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /// Minutes the phone was used today (all apps in the foreground), or -1
    /// when the user has not allowed usage access.
    private fun screenTimeToday(): Int {
        val ops = getSystemService(APP_OPS_SERVICE) as android.app.AppOpsManager
        @Suppress("DEPRECATION")
        val mode = ops.checkOpNoThrow(
            android.app.AppOpsManager.OPSTR_GET_USAGE_STATS,
            android.os.Process.myUid(),
            packageName,
        )
        if (mode != android.app.AppOpsManager.MODE_ALLOWED) return -1
        val usage = getSystemService(USAGE_STATS_SERVICE) as android.app.usage.UsageStatsManager
        val start = java.util.Calendar.getInstance().apply {
            set(java.util.Calendar.HOUR_OF_DAY, 0)
            set(java.util.Calendar.MINUTE, 0)
            set(java.util.Calendar.SECOND, 0)
            set(java.util.Calendar.MILLISECOND, 0)
        }.timeInMillis
        val now = System.currentTimeMillis()
        // Foreground time per app from today's events; the launcher is not
        // "using the phone".
        val launcher = packageManager.resolveActivity(
            Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), 0,
        )?.activityInfo?.packageName
        val events = usage.queryEvents(start, now)
        val event = android.app.usage.UsageEvents.Event()
        val open = HashMap<String, Long>()
        var total = 0L
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val pkg = event.packageName ?: continue
            if (pkg == launcher) continue
            when (event.eventType) {
                android.app.usage.UsageEvents.Event.ACTIVITY_RESUMED -> open[pkg] = event.timeStamp
                android.app.usage.UsageEvents.Event.ACTIVITY_PAUSED -> {
                    val from = open.remove(pkg)
                    if (from != null) total += event.timeStamp - from
                }
            }
        }
        for (from in open.values) total += now - from
        return (total / 60000L).toInt()
    }

    /// Shares a PNG from the app's cache through the system share sheet.
    private fun shareImage(call: MethodCall, result: MethodChannel.Result) {
        try {
            val path = call.argument<String>("path") ?: return result.success(false)
            val text = call.argument<String>("text")
            val uri = androidx.core.content.FileProvider.getUriForFile(
                this, "$packageName.share", File(path),
            )
            val send = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, uri)
                if (text != null) putExtra(Intent.EXTRA_TEXT, text)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(send, null))
            result.success(true)
        } catch (e: Exception) {
            result.success(false)
        }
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

    /// Nearby needs Bluetooth and nearby-Wi-Fi permissions (Android 12+/13+),
    /// or location on older phones, where the radios required it.
    private fun nearbyPermissions(): Array<String> {
        val list = mutableListOf<String>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            list += Manifest.permission.BLUETOOTH_SCAN
            list += Manifest.permission.BLUETOOTH_ADVERTISE
            list += Manifest.permission.BLUETOOTH_CONNECT
        } else {
            list += Manifest.permission.ACCESS_FINE_LOCATION
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            list += Manifest.permission.NEARBY_WIFI_DEVICES
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            list += Manifest.permission.ACCESS_FINE_LOCATION
        }
        return list.toTypedArray()
    }

    private fun requestNearby(result: MethodChannel.Result) {
        val missing = nearbyPermissions().filter {
            checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED
        }
        if (missing.isEmpty()) {
            result.success(true)
            return
        }
        pendingNearbyResult?.success(false)
        pendingNearbyResult = result
        requestPermissions(missing.toTypedArray(), nearbyRequestCode)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == nearbyRequestCode) {
            val granted = grantResults.isNotEmpty() &&
                grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            pendingNearbyResult?.success(granted)
            pendingNearbyResult = null
        }
        if (requestCode == activityRequestCode) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingActivityResult?.success(granted)
            pendingActivityResult = null
        }
    }

    override fun onDestroy() {
        sense?.stop()
        sense = null
        hear?.stop(notify = false)
        nearby?.stop()
        call?.stop()
        call = null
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
