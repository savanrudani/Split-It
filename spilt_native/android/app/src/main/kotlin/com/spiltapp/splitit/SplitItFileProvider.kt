package com.spiltapp.splitit

import android.net.Uri
import androidx.core.content.FileProvider

class SplitItFileProvider : FileProvider() {
    override fun getType(uri: Uri): String? {
        val path = uri.path ?: ""
        if (path.endsWith(".pdf", ignoreCase = true)) {
            return "application/pdf"
        }
        if (path.endsWith(".apk", ignoreCase = true)) {
            return "application/vnd.android.package-archive"
        }
        if (path.endsWith(".png", ignoreCase = true)) {
            return "image/png"
        }
        if (path.endsWith(".jpg", ignoreCase = true) || path.endsWith(".jpeg", ignoreCase = true)) {
            return "image/jpeg"
        }
        return super.getType(uri)
    }
}
