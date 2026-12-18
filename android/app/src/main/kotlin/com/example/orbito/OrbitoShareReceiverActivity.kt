package com.example.orbito

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import android.util.Log
import java.io.ByteArrayOutputStream
import java.io.File

/**
 * Android `Share -> Orbito` (`ACTION_SEND`) trampoline receiver.
 * - URLs & text from Chrome, WhatsApp, or Docs -> opens pre-filled Quick Capture.
 * - PDFs, Docs, Images & files (`EXTRA_STREAM`) -> stages safely in cache/shared_inbox
 *   and opens Orbito's Document & PDF Vault save dialog.
 */
class OrbitoShareReceiverActivity : Activity() {
    companion object {
        private const val MAX_VAULT_BYTES = 25 * 1024 * 1024
    }

    @Suppress("DEPRECATION")
    private fun extractStreamUri(intent: Intent?): Uri? {
        if (intent == null) return null
        val fromExtra = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
        }
        if (fromExtra != null) return fromExtra
        val clip = intent.clipData ?: return null
        if (clip.itemCount > 0) {
            return clip.getItemAt(0)?.uri
        }
        return null
    }

    private fun resolveFileName(uri: Uri): String {
        var name = "shared_document"
        try {
            contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0 && cursor.moveToFirst()) {
                    val found = cursor.getString(idx)
                    if (!found.isNullOrBlank()) {
                        name = found
                    }
                }
            }
        } catch (_: Throwable) {
        }
        if (name == "shared_document") {
            val seg = uri.lastPathSegment?.substringAfterLast('/')?.trim()
            if (!seg.isNullOrBlank()) name = seg
        }
        return name
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val action = intent?.action
        val sharedText = intent?.getStringExtra(Intent.EXTRA_TEXT)?.trim() ?: ""
        val sharedSubject = intent?.getStringExtra(Intent.EXTRA_SUBJECT)?.trim() ?: ""
        val streamUri = if (action == Intent.ACTION_SEND) extractStreamUri(intent) else null

        val targetUri: Uri = if (streamUri != null) {
            val displayName = resolveFileName(streamUri)
            val mimeType = contentResolver.getType(streamUri)
                ?: intent?.type
                ?: "application/octet-stream"
            val builder = Uri.Builder()
                .scheme("orbito")
                .authority("vault")
                .appendQueryParameter("sharedName", displayName)
                .appendQueryParameter("sharedMime", mimeType)
            if (sharedSubject.isNotEmpty() || sharedText.isNotEmpty()) {
                builder.appendQueryParameter(
                    "title",
                    sharedSubject.ifEmpty { sharedText }
                )
            }

            try {
                val buffer = ByteArrayOutputStream()
                var totalBytes = 0
                var tooLarge = false
                contentResolver.openInputStream(streamUri)?.use { input ->
                    val chunk = ByteArray(16 * 1024)
                    while (true) {
                        val n = input.read(chunk)
                        if (n <= 0) break
                        totalBytes += n
                        if (totalBytes > MAX_VAULT_BYTES) {
                            tooLarge = true
                            break
                        }
                        buffer.write(chunk, 0, n)
                    }
                }
                if (tooLarge) {
                    builder.appendQueryParameter("tooLarge", "true")
                } else if (totalBytes > 0) {
                    val inboxDir = File(cacheDir, "shared_inbox").apply { mkdirs() }
                    val safeName = displayName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
                    val staged = File(inboxDir, "${System.currentTimeMillis()}_$safeName")
                    staged.writeBytes(buffer.toByteArray())
                    builder.appendQueryParameter("sharedPath", staged.absolutePath)
                }
            } catch (t: Throwable) {
                Log.w("OrbitoShare", "Failed staging shared stream URI", t)
            }
            builder.build()
        } else {
            var extractedUrl = ""
            var titleText = sharedSubject

            if (action == Intent.ACTION_SEND && sharedText.isNotEmpty()) {
                val urlMatch = Regex("https?://\\S+").find(sharedText)
                if (urlMatch != null) {
                    extractedUrl = urlMatch.value.trimEnd(',', '.', ';', ')')
                    if (titleText.isEmpty()) {
                        titleText = sharedText.replace(urlMatch.value, "").trim()
                    }
                } else if (titleText.isEmpty()) {
                    titleText = sharedText
                }
            }

            val uriBuilder = Uri.Builder()
                .scheme("orbito")
                .authority("share")
            if (extractedUrl.isNotEmpty()) {
                uriBuilder.appendQueryParameter("url", extractedUrl)
            }
            if (titleText.isNotEmpty()) {
                uriBuilder.appendQueryParameter("title", titleText)
            }
            if (sharedText.isNotEmpty() && extractedUrl.isEmpty()) {
                uriBuilder.appendQueryParameter("text", sharedText)
            }
            uriBuilder.build()
        }

        val mainIntent = Intent(this, MainActivity::class.java).apply {
            this.action = "es.antonborri.home_widget.action.LAUNCH"
            data = targetUri
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        startActivity(mainIntent)
        finish()
    }
}
