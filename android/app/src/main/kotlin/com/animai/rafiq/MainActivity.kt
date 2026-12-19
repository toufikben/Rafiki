package com.animai.rafiq

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.EventChannel
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.pdf.PdfRenderer
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val vaultChannel = "rafiq/model_vault"
    private val vaultDir = "RafiqModels"
    private val permissionsChannel = "rafiq/permissions"
    private val filesChannel = "rafiq/files"
    private var archive: FileArchive? = null
    private val systemChannel = "rafiq/system"
    private val pdfChannel = "rafiq/pdf"
    private val senseChannel = "rafiq/sense"
    private var sense: WorldSense? = null
    private val callChannel = "rafiq/call"
    private var call: CallListener? = null
    private var hear: HearWindow? = null
    private var systemMethods: MethodChannel? = null

    /// A visit link that opened the app, kept until Flutter asks for it.
    private var pendingLink: String? = null

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val link = intent.dataString ?: return
        // Two schemes reach this activity: `animai://visit` from a shared QR
        // code, and `rafiq://feed` from the home-screen widget's button. The
        // widget's URI used to be dropped here because only the first scheme
        // was accepted, so tapping "feed" opened the app and nothing else.
        if (link.startsWith("animai://") || link.startsWith("rafiq://")) {
            pendingLink = link
            systemMethods?.invokeMethod("link", link)
        }
    }
    private var pendingActivityResult: MethodChannel.Result? = null
    private val activityRequestCode = 4711

    /// The Android 8-10 half of the all-files opt-in: an ordinary runtime
    /// storage grant, kept apart from the step counter's request above because
    /// both are one system dialog each.
    private var pendingStorageResult: MethodChannel.Result? = null
    private val storageRequestCode = 4714

    /// The folder picker, kept apart from the permission request above: they
    /// can both be open and each has its own pending result.
    private var pendingFolderResult: MethodChannel.Result? = null
    private val folderRequestCode = 4712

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
                    "allFiles" -> result.success(hasAllFiles())
                    "requestAllFiles" -> requestAllFiles(result)
                    "openAllFiles" -> result.success(openAllFilesSettings())
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, filesChannel)
            .setMethodCallHandler { request, result ->
                when (request.method) {
                    "pickFolder" -> pickFolder(result)
                    "roots" -> background(result) { files().grantedRoots() }
                    "forget" -> background(result) {
                        files().forget(
                            request.argument<String>("uri")
                                ?: throw VaultError("ARGS", "uri missing"),
                        )
                    }
                    "search" -> background(result) {
                        files().search(
                            request.argument<String>("query") ?: "",
                            request.argument<Boolean>("includeText") ?: true,
                            request.argument<Boolean>("fullStorage") ?: false,
                        )
                    }
                    // Copies a found file into the app's own cache so the
                    // existing extractor can read it through a plain path. The
                    // copy is deleted by the caller once it is extracted; a
                    // document the person keeps is stored in the database, not
                    // as a duplicate of their 40 MB PDF.
                    "materialise" -> background(result) { materialise(request) }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, pdfChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "rasterPages" -> background(result) { rasterPdf(call) }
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
        intent?.dataString
            ?.takeIf { it.startsWith("animai://") || it.startsWith("rafiq://") }
            ?.let { pendingLink = it }
        systemMethods = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, systemChannel)
        systemMethods!!
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "takeLink" -> {
                        result.success(pendingLink)
                        pendingLink = null
                    }
                    // The tz database cannot resolve Android's abbreviated
                    // zone name ("CET"), only an IANA id. Reminders pinned to
                    // UTC fire at the wrong local hour, so the real id is
                    // asked for here.
                    "timeZone" -> result.success(java.util.TimeZone.getDefault().id)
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
                    // The number is validated and encoded: a raw string could
                    // carry `*`/`#` (legal in `tel:`) but also anything else a
                    // model produced, and an unencoded space or `?` would make
                    // the URI parse fail or change its meaning.
                    "dial" -> {
                        val raw = call.argument<String>("number") ?: ""
                        val clean = raw.filter { it.isDigit() || it == '+' || it == '*' || it == '#' }
                        if (clean.count { it.isDigit() } < 3) {
                            result.error("BAD_NUMBER", "No usable phone number.", null)
                        } else {
                            startSafely(
                                Intent(Intent.ACTION_DIAL, Uri.parse("tel:" + Uri.encode(clean))),
                                result,
                            )
                        }
                    }
                    "shareImage" -> shareImage(call, result)
                    // A file the person found in their own storage: hand a
                    // readable URI to another app rather than copying the
                    // bytes into the message. Content URIs already carry the
                    // read grant the app holds; a plain file path is wrapped
                    // by our own FileProvider, which is the only way another
                    // app can read it.
                    "openFile" -> openFile(call, result)
                    "shareFile" -> shareFile(call, result)
                    "screenTimeToday" -> background(result) { screenTimeToday() }
                    "openUsageAccess" -> startSafely(
                        Intent(android.provider.Settings.ACTION_USAGE_ACCESS_SETTINGS),
                        result,
                    )
                    "openUrl" -> startSafely(
                        Intent(Intent.ACTION_VIEW, Uri.parse(call.argument<String>("url") ?: "")),
                        result,
                    )
                    // An alarm has to be seen on a sleeping phone. The window
                    // flags are set here rather than in the manifest because
                    // the manifest ones applied to the whole app: every screen
                    // stayed lit over the lock screen. Scoped to the call that
                    // actually needs it, the rest of the app sleeps as usual.
                    "wakeScreen" -> {
                        val on = call.argument<Boolean>("on") ?: false
                        if (Build.VERSION.SDK_INT >= 27) {
                            setShowWhenLocked(on)
                            setTurnScreenOn(on)
                        } else {
                            @Suppress("DEPRECATION")
                            if (on) {
                                window.addFlags(
                                    android.view.WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                                        android.view.WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
                                )
                            } else {
                                window.clearFlags(
                                    android.view.WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                                        android.view.WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
                                )
                            }
                        }
                        result.success(null)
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
        // Foreground time per app activity from today's events; the launcher
        // is not "using the phone". Keyed by package *and* activity class:
        // most apps open several activities, and tracking one start per
        // package lost every minute between the first activity's pause and
        // the last one's pause (or undercounted whenever a second activity
        // resumed on top of the first).
        val launcher = packageManager.resolveActivity(
            Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), 0,
        )?.activityInfo?.packageName
        // Start a day early so an app already open at midnight still has a
        // RESUMED event to pair with its later pause; time before `start` is
        // clamped out below.
        val events = usage.queryEvents(start - 24L * 3600L * 1000L, now)
        val event = android.app.usage.UsageEvents.Event()
        val open = HashMap<String, Long>()
        var total = 0L
        fun close(key: String, at: Long) {
            val from = open.remove(key) ?: return
            val lo = maxOf(from, start)
            val hi = minOf(at, now)
            if (hi > lo) total += hi - lo
        }
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val pkg = event.packageName ?: continue
            if (pkg == launcher) continue
            val key = pkg + "/" + (event.className ?: "")
            when (event.eventType) {
                android.app.usage.UsageEvents.Event.ACTIVITY_RESUMED -> open[key] = event.timeStamp
                android.app.usage.UsageEvents.Event.ACTIVITY_PAUSED,
                android.app.usage.UsageEvents.Event.ACTIVITY_STOPPED -> close(key, event.timeStamp)
            }
        }
        for (key in open.keys.toList()) close(key, now)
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

    /// Shares a file the person found in their own storage through the system
    /// share sheet.
    ///
    /// The URI is handed over directly: a content URI already names one file
    /// under a provider this app may read, and FLAG_GRANT_READ_URI_PERMISSION
    /// passes that one read to whichever app the person picks. A plain file
    /// path is wrapped by our own FileProvider, because no other app can be
    /// given a raw path. Nothing is copied into the share message.
    private fun shareFile(call: MethodCall, result: MethodChannel.Result) {
        try {
            val uri = readableUriOf(call.argument<String>("raw") ?: return result.success(false))
            val send = Intent(Intent.ACTION_SEND).apply {
                type = mimeOfUri(uri)
                putExtra(Intent.EXTRA_STREAM, uri)
                call.argument<String>("text")?.let { putExtra(Intent.EXTRA_TEXT, it) }
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(send, null))
            result.success(true)
        } catch (e: Exception) {
            result.success(false)
        }
    }

    /// Opens a file the person found in their own storage with whichever app
    /// claims its type: a PDF in the PDF reader, a video in the player.
    private fun openFile(call: MethodCall, result: MethodChannel.Result) {
        try {
            val uri = readableUriOf(call.argument<String>("raw") ?: return result.success(false))
            val view = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, mimeOfUri(uri))
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(view)
            result.success(true)
        } catch (e: Exception) {
            result.success(false)
        }
    }

    /// Turns a URI from the search walk into one another app may read.
    ///
    /// Both shapes arrive here: `content://` from a granted tree (already
    /// readable) and `file://` from the full-storage walk, which no other app
    /// can be given a path to, so it goes through our FileProvider under the
    /// cache copy the archive already made.
    private fun readableUriOf(raw: String): Uri {
        val parsed = Uri.parse(raw)
        if (parsed.scheme == "file") {
            return androidx.core.content.FileProvider.getUriForFile(
                this, "$packageName.share", File(parsed.path ?: throw IllegalArgumentException("bad path")),
            )
        }
        return parsed
    }

    /// The platform's own guess at a file's type, with fallbacks for the text
    /// formats this app searches that Android's table leaves unmapped.
    private fun mimeOfUri(uri: Uri): String {
        val name = uri.lastPathSegment ?: ""
        val dot = name.lastIndexOf('.')
        val ext = if (dot < 0) "" else name.substring(dot + 1).lowercase()
        return android.webkit.MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext)
            ?: when (ext) {
                "md" -> "text/markdown"
                "log", "srt", "vtt" -> "text/plain"
                "json" -> "application/json"
                "csv" -> "text/csv"
                "rtf" -> "application/rtf"
                else -> "application/octet-stream"
            }
    }

    private fun files(): FileArchive = archive ?: FileArchive(applicationContext).also { archive = it }

    /// Opens the system folder picker. The grant is persisted here, not in
    /// Dart, because `takePersistableUriPermission` needs the flags the result
    /// itself carries — reconstructing them on the other side is guesswork.
    private fun pickFolder(result: MethodChannel.Result) {
        if (pendingFolderResult != null) {
            result.error("BUSY", "A folder picker is already open.", null)
            return
        }
        pendingFolderResult = result
        try {
            startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                    addFlags(
                        Intent.FLAG_GRANT_READ_URI_PERMISSION or
                            Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
                    )
                },
                folderRequestCode,
            )
        } catch (e: ActivityNotFoundException) {
            pendingFolderResult = null
            result.success(null)
        }
    }

    /// Whether this build can read every shared file.
    ///
    /// Two answers, not one, because the permission changed at Android 11 and
    /// the screen has to show the truth on both: below R it is the ordinary
    /// storage grant, from R on it is the all-files manager flag.
    private fun hasAllFiles(): Boolean {
        return if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            checkSelfPermission(Manifest.permission.READ_EXTERNAL_STORAGE) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            android.os.Environment.isExternalStorageManager()
        }
    }

    private fun requestAllFiles(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            // Android 8-10: the old storage permission, which is an ordinary
            // runtime grant with a system dialog. There is no settings page to
            // open and the screen cannot read the answer from `allFiles`
            // before the person grants it.
            val permission = Manifest.permission.READ_EXTERNAL_STORAGE
            if (checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED) {
                result.success(true)
                return
            }
            pendingStorageResult?.success(false)
            pendingStorageResult = result
            requestPermissions(arrayOf(permission), storageRequestCode)
            return
        }
        try {
            startActivity(
                Intent(
                    android.provider.Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                    Uri.parse("package:$packageName"),
                ),
            )
            result.success(true)
        } catch (e: ActivityNotFoundException) {
            result.success(false)
        }
    }

    /// Opens the app's own entry in Android's all-files list, without asking
    /// for the permission.
    ///
    /// The "off" half of the switch needs this: [requestAllFiles] on Android
    /// 8–10 is a runtime dialog that *grants* the permission, which would be
    /// the opposite of what the person asked for. Those versions have no list
    /// entry either, so the answer is false and the screen says so.
    private fun openAllFilesSettings(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return false
        return try {
            startActivity(
                Intent(
                    android.provider.Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                    Uri.parse("package:$packageName"),
                ),
            )
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }

    /// Copies one granted URI into `cache/archive/` and answers with the path,
    /// its size and the extension.
    private fun materialise(request: MethodCall): Map<String, Any?> {
        val uriString = request.argument<String>("uri")
            ?: throw VaultError("ARGS", "uri missing")
        val uri = Uri.parse(uriString)
        val name = request.argument<String>("name") ?: "file"
        val dir = File(cacheDir, "archive").apply { mkdirs() }
        // The copy keeps the original name, extension included: the Dart
        // extractor picks its parser from the suffix, so a PDF that arrived as
        // `1730000000-water` would be handed to the plain-text reader. It also
        // carries a short prefix derived from the URI, because two files named
        // `report.pdf` in two folders are two files: a shared file stays in the
        // cache while another app reads it, and a second copy landing on the
        // same path would swap its bytes underneath. A dot in the name is kept
        // at the end; `.` and `..` alone become a placeholder so the write can
        // never step out of the directory.
        val cleaned = name.replace('/', '_').replace('\\', '_')
        val placeholder = if (cleaned == "." || cleaned == ".." || cleaned.isEmpty()) "file" else cleaned
        // Emulated storage caps a file name at 255 bytes; adding the prefix
        // to an already-long original name would fail the cache copy with
        // ENAMETOOLONG even though the original file is perfectly readable.
        val safe = if (placeholder.toByteArray(Charsets.UTF_8).size <= 200) {
            placeholder
        } else {
            val dot = placeholder.lastIndexOf('.')
            val ext =
                if (dot > 0 && placeholder.length - dot <= 12) placeholder.substring(dot) else ""
            val stem = if (ext.isEmpty()) placeholder else placeholder.substring(0, dot)
            val room = (200 - ext.toByteArray(Charsets.UTF_8).size).coerceAtLeast(0)
            truncateUtf8(stem, room) + ext
        }
        val prefix = Integer.toHexString(uriString.hashCode())
        val target = File(dir, "$prefix-$safe")
        val input = if (uri.scheme == "file") {
            File(uri.path ?: throw VaultError("ARGS", "bad file uri")).inputStream()
        } else {
            applicationContext.contentResolver.openInputStream(uri)
                ?: throw VaultError("IO", "Could not open the file")
        }
        try {
            input.use { source ->
                target.outputStream().use { sink -> source.copyTo(sink, 1 shl 16) }
            }
        } catch (e: Exception) {
            // A failed copy must not leave half a file in cache under a name
            // the next hand-off or import could pick up.
            target.delete()
            throw e
        }
        return mapOf(
            "path" to target.absolutePath,
            "sizeBytes" to target.length(),
            "name" to name,
        )
    }

    private fun startSafely(intent: Intent, result: MethodChannel.Result) {
        try {
            startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.success(false)
        }
    }

    /// Trims [text] to at most [maxBytes] of UTF-8 without splitting a
    /// character, for cache file names.
    private fun truncateUtf8(text: String, maxBytes: Int): String {
        if (maxBytes <= 0) return ""
        val out = StringBuilder()
        var bytes = 0
        var i = 0
        while (i < text.length) {
            val cp = text.codePointAt(i)
            val piece = String(Character.toChars(cp))
            val size = piece.toByteArray(Charsets.UTF_8).size
            if (bytes + size > maxBytes) break
            out.append(piece)
            bytes += size
            i += Character.charCount(cp)
        }
        return out.toString()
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
        if (requestCode == storageRequestCode) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingStorageResult?.success(granted)
            pendingStorageResult = null
            return
        }
        if (requestCode == activityRequestCode) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingActivityResult?.success(granted)
            pendingActivityResult = null
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        val uri = data?.data
        when (requestCode) {
            folderRequestCode -> {
                val pending = pendingFolderResult
                pendingFolderResult = null
                if (resultCode != RESULT_OK || uri == null) {
                    pending?.success(null)
                    return
                }
                // Without this the grant dies with the process and the person
                // has to pick the same folder again every launch.
                var persisted = false
                try {
                    applicationContext.contentResolver.takePersistableUriPermission(
                        uri,
                        Intent.FLAG_GRANT_READ_URI_PERMISSION,
                    )
                    persisted = true
                } catch (e: SecurityException) {
                    // The provider did not offer a persistable grant. The
                    // session still works; it just will not survive a restart.
                    // Told to Dart so the screen can say so instead of claiming
                    // the folder was remembered.
                }
                val name = DocumentName.of(applicationContext, uri) ?: uri.lastPathSegment ?: ""
                pending?.success(
                    mapOf(
                        "uri" to uri.toString(),
                        "name" to name,
                        "persisted" to persisted,
                    ),
                )
            }
            else -> Unit
        }
    }

    override fun onDestroy() {
        sense?.stop()
        sense = null
        hear?.stop(notify = false)
        call?.stop()
        call = null
        // An activity can be destroyed while a picker or a permission dialog is
        // open. Those channel calls never answered, so the Dart future awaiting
        // them hung for the life of the process. Answering "no" is the truth:
        // nothing was granted.
        pendingFolderResult?.success(null)
        pendingFolderResult = null
        pendingStorageResult?.success(false)
        pendingStorageResult = null
        pendingActivityResult?.success(false)
        pendingActivityResult = null
        io.shutdown()
        super.onDestroy()
    }

    /// Rasterises a PDF into temporary JPEG pages so the OCR reader can read a
    /// scan that has no text layer. Android's own PdfRenderer does the work:
    /// no extra native library and no growth in the APK.
    private fun rasterPdf(call: MethodCall): Map<String, Any> {
        val path = call.argument<String>("path") ?: throw VaultError("ARGS", "path missing")
        val maxPages = (call.argument<Int>("maxPages") ?: 20).coerceIn(1, 100)
        val outDir = File(cacheDir, "pdfocr")
        if (!outDir.exists() && !outDir.mkdirs()) throw VaultError("IO", "No cache folder")
        // A crashed run can leave pages behind; a day is longer than any live
        // reading can still need them.
        val cutoff = System.currentTimeMillis() - 24L * 3600L * 1000L
        outDir.listFiles()?.forEach { if (it.lastModified() < cutoff) it.delete() }

        val pages = ArrayList<String>()
        val written = ArrayList<File>()
        var total = 0
        var descriptor: ParcelFileDescriptor? = null
        var renderer: PdfRenderer? = null
        try {
            val fd = ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY)
            descriptor = fd
            val opened = PdfRenderer(fd)
            renderer = opened
            total = opened.pageCount
            val count = minOf(total, maxPages)
            for (index in 0 until count) {
                val page = opened.openPage(index)
                val out = File(outDir, "${System.nanoTime()}-$index.jpg")
                try {
                    // A4 is 595 pt wide; 1800 px is about 216 dpi, in the range
                    // the LSTM models read well, and one ARGB bitmap of that
                    // size is ~18 MB transient. Very tall pages are bounded too.
                    var scale = (1800f / page.width.toFloat()).coerceIn(0.5f, 4f)
                    if (page.height * scale > 4200f) scale = 4200f / page.height.toFloat()
                    val width = maxOf(1, (page.width * scale).toInt())
                    val height = maxOf(1, (page.height * scale).toInt())
                    val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                    try {
                        // Unpainted pixels are transparent; paper margins are white.
                        bitmap.eraseColor(Color.WHITE)
                        val matrix = Matrix()
                        matrix.setScale(scale, scale)
                        page.render(bitmap, null, matrix, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                        FileOutputStream(out).use { stream ->
                            bitmap.compress(Bitmap.CompressFormat.JPEG, 90, stream)
                        }
                    } finally {
                        bitmap.recycle()
                    }
                    written.add(out)
                    pages.add(out.absolutePath)
                } finally {
                    page.close()
                }
            }
        } catch (e: Exception) {
            // Partial pages are useless without the call's answer; do not keep them.
            written.forEach { it.delete() }
            throw e
        } finally {
            try {
                renderer?.close()
            } catch (_: Exception) {
            }
            try {
                descriptor?.close()
            } catch (_: Exception) {
            }
        }
        return mapOf(
            "pages" to pages,
            "total" to total,
            "truncated" to (total > pages.size),
        )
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
