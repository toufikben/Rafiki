package com.animai.rafiq

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.documentfile.provider.DocumentFile
import java.io.File
import java.util.Locale

/**
 * Walks the folders a person has granted, and answers "which of my files
 * mention this word".
 *
 * Two access paths, on purpose, because they fail differently:
 *
 *  - **SAF (default).** The person picks a folder in the system picker and
 *    Android hands this app a revocable grant to that subtree only. Nothing
 *    else on the phone is reachable, so a mistake here cannot become a
 *    privacy incident, and the grant survives a reboot because it is taken
 *    with `FLAG_GRANT_PERSISTABLE_URI_PERMISSION` and persisted by the caller.
 *
 *  - **Full storage (opt-in).** `MANAGE_EXTERNAL_STORAGE`, which reads every
 *    shared file. Play only accepts it for a narrow list of app purposes, and
 *    "personal document search" is not one of them without a declaration
 *    form. It exists because it is fast and reaches folders a picker cannot
 *    offer; it is off unless the person turns it on in Settings, and the
 *    toggle says what it means.
 *
 * The walk itself is deliberately conservative:
 *
 *  - A depth cap and a file cap, so a granted root of `/` cannot turn into a
 *    ten minute ANR.
 *  - Skipped directories for the usual noise (thumbnails, caches, Android's
 *    own trees), because indexing them costs battery and returns files
 *    nobody wants.
 *  - Only extensions this app can actually read are reported: a word list of
 *    every `.jpg` on the phone is not a search feature.
 */
class FileArchive(private val context: Context) {

    companion object {
        /** Folders deeper than this are not walked. */
        private const val MAX_DEPTH = 8

        /** Files considered per search, before the walk stops. */
        private const val MAX_FILES = 4000

        /** Bytes read out of one file when looking for the query. */
        private const val MAX_BYTES_PER_FILE = 2L * 1024 * 1024

        /** Extension -> true when the bytes are text this app can read. */
        private val TEXT_EXTENSIONS = setOf(
            "txt", "md", "csv", "json", "log", "rtf", "html", "htm", "xml", "srt", "vtt",
        )

        /** Directories never worth descending into. */
        private val SKIP_DIRS = setOf(
            "android", "thumbnails", "cache", "caches", "tmp", "temp",
            "lost.dir", ".thumbnails", "whatsapp databases", "telegram",
        )

        /** Usable extensions, PDF included. */
        private fun readable(extension: String) = extension == "pdf" || TEXT_EXTENSIONS.contains(extension)

        private fun extensionOf(name: String): String {
            val dot = name.lastIndexOf('.')
            if (dot < 0 || dot == name.length - 1) return ""
            return name.substring(dot + 1).lowercase(Locale.ROOT)
        }
    }

    /**
     * Files under every granted folder whose name or text matches [query].
     *
     * An empty query lists instead of filtering, which is how "what do I have
     * in this folder" is asked.
     */
    fun search(
        query: String,
        includeText: Boolean,
        alsoFullStorage: Boolean,
    ): List<Map<String, Any>> {
        val needle = query.trim().lowercase(Locale.ROOT)
        val hits = mutableListOf<Map<String, Any>>()
        var budget = MAX_FILES

        for (granted in context.contentResolver.persistedUriPermissions) {
            if (!granted.isReadPermission || budget <= 0) continue
            val root = DocumentFile.fromTreeUri(context, granted.uri) ?: continue
            budget = walk(ArrayDeque(listOf(Triple(root, "", 0))), needle, includeText, hits, budget)
        }

        if (alsoFullStorage && budget > 0) {
            val root = android.os.Environment.getExternalStorageDirectory()
            val stack = ArrayDeque<Triple<File, String, Int>>()
            stack.add(Triple(root, "", 0))
            budget = walkFiles(stack, needle, includeText, hits, budget)
        }
        return hits
    }

    /** Releases a folder grant. Returns true when the grant existed. */
    fun forget(uriString: String): Boolean {
        val target = Uri.parse(uriString)
        var removed = false
        for (granted in context.contentResolver.persistedUriPermissions) {
            if (granted.uri.toString() != target.toString()) continue
            context.contentResolver.releasePersistableUriPermission(
                target,
                Intent.FLAG_GRANT_READ_URI_PERMISSION,
            )
            removed = true
        }
        return removed
    }

    /** Every folder this app still holds a grant for. */
    fun grantedRoots(): List<Map<String, Any>> = context.contentResolver
        .persistedUriPermissions
        .filter { it.isReadPermission }
        .mapNotNull { granted ->
            val name = DocumentFile.fromTreeUri(context, granted.uri)?.name
                ?: return@mapNotNull null
            // Two keys only. An earlier version also published
            // `UriPermission.isPersistable`, which is not a member of that
            // class: the Kotlin compiler rejected it and every APK build
            // failed while the Dart tests stayed green, because the flag was
            // read into a field nothing ever consulted.
            mapOf<String, Any>(
                "uri" to granted.uri.toString(),
                "name" to name,
            )
        }

    /**
     * Whether the bytes of [file] contain [needle].
     *
     * A single boolean rather than the text itself: the Dart side re-reads the
     * file through its own extractor when the person actually opens it, so
     * shipping megabytes of a stranger's file across the channel to decide a
     * filter would be wasted memory on a phone that has little.
     */
    private fun containsUri(file: DocumentFile, needle: String): Boolean = try {
        context.contentResolver.openInputStream(file.uri)?.use { input ->
            scan(input, needle)
        } ?: false
    } catch (e: Exception) {
        // Unreadable is not a match. One locked file must not fail a search.
        false
    }

    private fun containsFile(file: File, needle: String): Boolean = try {
        file.inputStream().use { scan(it, needle) }
    } catch (e: Exception) {
        false
    }

    /**
     * Whether the stream contains [needle], case-folded.
     *
     * The carry is kept as *bytes*, not as characters. Decoding each read on its
     * own looks simpler and is wrong: a three-byte Arabic letter that lands
     * across a 64 KB boundary decodes as a replacement character on both sides,
     * so a word containing it can never match — and Arabic text search is the
     * main reason this walk exists. Twelve trailing bytes is the longest UTF-8
     * sequence, so carrying them over is enough to never split a character.
     */
    private fun scan(input: java.io.InputStream, needle: String): Boolean {
        val buffer = ByteArray(1 shl 16)
        val stream = java.io.ByteArrayOutputStream()
        var total = 0L
        while (total < MAX_BYTES_PER_FILE) {
            val read = input.read(buffer)
            if (read <= 0) break
            total += read
            stream.write(buffer, 0, read)
            val pending = stream.toByteArray()
            val chunk = String(pending, Charsets.UTF_8)
            if (chunk.lowercase(Locale.ROOT).contains(needle)) return true
            // Keep only the tail that could hold a split character or a match
            // straddling the boundary, and leave the rest behind: this stream
            // is read through, so nothing earlier can match any more.
            val keep = minOf(pending.size, (needle.length + 8) * 4 + 4)
            stream.reset()
            if (keep > 0) stream.write(pending, pending.size - keep, keep)
        }
        return false
    }

    /**
     * Decides one candidate, shared by both walks so the two paths cannot
     * disagree about what counts as a hit.
     */
    private fun accepts(
        name: String,
        needle: String,
        includeText: Boolean,
        readText: () -> Boolean,
    ): Boolean {
        if (needle.isEmpty()) return true
        if (name.lowercase(Locale.ROOT).contains(needle)) return true
        if (!includeText) return false
        return readText()
    }

    private fun walk(
        queue: ArrayDeque<Triple<DocumentFile, String, Int>>,
        needle: String,
        includeText: Boolean,
        hits: MutableList<Map<String, Any>>,
        budgetStart: Int,
    ): Int {
        var budget = budgetStart
        while (queue.isNotEmpty() && budget > 0) {
            val (dir, path, level) = queue.removeFirst()
            if (level > MAX_DEPTH) continue
            val children = try {
                dir.listFiles()
            } catch (e: Exception) {
                continue
            }
            for (child in children) {
                if (budget <= 0) break
                val name = child.name ?: continue
                val here = if (path.isEmpty()) name else "$path/$name"
                if (child.isDirectory) {
                    if (SKIP_DIRS.contains(name.lowercase(Locale.ROOT))) continue
                    queue.add(Triple(child, here, level + 1))
                    continue
                }
                val extension = extensionOf(name)
                // Charged only for a file this app can actually open. The old
                // order spent the budget on every `.jpg` and `.mp4` walked past,
                // so a Documents folder full of photos ate all 4,000 slots
                // before one document was looked at, and the search came back
                // empty while having read gigabytes it could not use. A budget
                // is only honest if it is charged for candidates.
                if (!readable(extension)) continue
                budget--
                val isPdf = extension == "pdf"
                // A PDF's text lives inside a compressed object stream, so
                // scanning its bytes for a word would only ever match the
                // metadata. Name matches still return it.
                if (!accepts(name, needle, includeText && !isPdf) { containsUri(child, needle) }) continue
                hits.add(
                    mapOf(
                        "uri" to child.uri.toString(),
                        "name" to name,
                        "folder" to path,
                        "sizeBytes" to child.length(),
                        "modifiedAtMs" to child.lastModified(),
                        "kind" to (if (isPdf) "pdf" else "text"),
                    ),
                )
            }
        }
        return budget
    }

    private fun walkFiles(
        stack: ArrayDeque<Triple<File, String, Int>>,
        needle: String,
        includeText: Boolean,
        hits: MutableList<Map<String, Any>>,
        budgetStart: Int,
    ): Int {
        var budget = budgetStart
        while (stack.isNotEmpty() && budget > 0) {
            val (dir, path, level) = stack.removeLast()
            if (level > MAX_DEPTH) continue
            val children = dir.listFiles() ?: continue
            for (child in children) {
                if (budget <= 0) break
                val name = child.name ?: continue
                val here = if (path.isEmpty()) name else "$path/$name"
                if (child.isDirectory) {
                    if (SKIP_DIRS.contains(name.lowercase(Locale.ROOT))) continue
                    stack.add(Triple(child, here, level + 1))
                    continue
                }
                val extension = extensionOf(name)
                if (!readable(extension)) continue
                budget--
                val isPdf = extension == "pdf"
                if (!accepts(name, needle, includeText && !isPdf) { containsFile(child, needle) }) continue
                hits.add(
                    mapOf(
                        "uri" to Uri.fromFile(child).toString(),
                        "name" to name,
                        "folder" to path,
                        "sizeBytes" to child.length(),
                        "modifiedAtMs" to child.lastModified(),
                        "kind" to (if (isPdf) "pdf" else "text"),
                    ),
                )
            }
        }
        return budget
    }
}
