package com.animai.rafiq

import android.content.Context
import android.net.Uri
import android.provider.DocumentsContract
import androidx.documentfile.provider.DocumentFile

/** The human name of a content URI, for a picker result with no display name. */
object DocumentName {
    fun of(context: Context, uri: Uri): String? = try {
        if (uri.scheme == "file") {
            uri.lastPathSegment
        } else if (DocumentsContract.isDocumentUri(context, uri)) {
            val tree = DocumentsContract.getDocumentId(uri)
            val cut = tree.lastIndexOf(':')
            if (cut >= 0) tree.substring(cut + 1) else tree
        } else {
            DocumentFile.fromSingleUri(context, uri)?.name
        }
    } catch (e: Exception) {
        null
    }
}
