package com.example.orbito

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File

/**
 * Android `Share -> Orbito` (`ACTION_SEND` / `ACTION_SEND_MULTIPLE`) trampoline receiver.
 * - URLs & text from Chrome, WhatsApp, or Docs -> opens pre-filled Quick Capture.
 * - Single or batch PDFs, Docs, Images & files (`EXTRA_STREAM`) -> stages safely in
 *   `cache/shared_inbox` and opens Orbito's Document & PDF Vault intake dialog.
 */
class OrbitoShareReceiverActivity : Activity() {
    companion object {
        private const val MAX_VAULT_BYTES = 25 * 1024 * 1024
        private const val MAX_BATCH_FILES = 10
    }

    @Suppress("DEPRECATION")
    private fun extractStreamUris(intent: Intent?): List<Uri> {
        if (intent == null) return emptyList()
        val action = intent.action
        val out = LinkedHashSet<Uri>()

        if (action == Intent.ACTION_SEND_MULTIPLE) {
            val list = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
            }
            if (list != null) {
                for (u in list) {
                    out.add(u)
                    if (out.size >= MAX_BATCH_FILES) break
                }
            }
        } else if (action == Intent.ACTION_SEND) {
            val single = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
            }
            if (single != null) out.add(single)
        }

        if (out.isEmpty()) {
            val clip = intent.clipData
            if (clip != null) {
                for (i in 0 until clip.itemCount) {
                    val u = clip.getItemAt(i)?.uri
                    if (u != null) out.add(u)
                    if (out.size >= MAX_BATCH_FILES) break
                }
            }
        }
        return out.toList()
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

    private data class StagedShareFile(
        val path: String,
        val name: String,
        val mime: String,
    )

    private fun stageStreamUri(uri: Uri, fallbackMime: String?): Pair<StagedShareFile?, Boolean> {
        val displayName = resolveFileName(uri)
        val mimeType = contentResolver.getType(uri)
            ?: fallbackMime
            ?: "application/octet-stream"
        try {
            val buffer = ByteArrayOutputStream()
            var totalBytes = 0
            var tooLarge = false
            contentResolver.openInputStream(uri)?.use { input ->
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
            if (tooLarge) return Pair(null, true)
            if (totalBytes <= 0) return Pair(null, false)

            val inboxDir = File(cacheDir, "shared_inbox").apply { mkdirs() }
            val safeName = displayName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
            val staged = File(inboxDir, "${System.nanoTime()}_$safeName")
            staged.writeBytes(buffer.toByteArray())
            return Pair(StagedShareFile(staged.absolutePath, displayName, mimeType), false)
        } catch (t: Throwable) {
            Log.w("OrbitoShare", "Failed staging shared stream URI", t)
            return Pair(null, false)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val action = intent?.action
        val sharedText = intent?.getStringExtra(Intent.EXTRA_TEXT)?.trim() ?: ""
        val sharedSubject = intent?.getStringExtra(Intent.EXTRA_SUBJECT)?.trim() ?: ""
        val streamUris = if (action == Intent.ACTION_SEND || action == Intent.ACTION_SEND_MULTIPLE) {
            extractStreamUris(intent)
        } else {
            emptyList()
        }

        val targetUri: Uri = if (streamUris.isNotEmpty()) {
            val stagedFiles = mutableListOf<StagedShareFile>()
            var skippedTooLarge = 0
            for (uri in streamUris) {
                val (staged, tooLarge) = stageStreamUri(uri, intent?.type)
                if (tooLarge) {
                    skippedTooLarge++
                } else if (staged != null) {
                    stagedFiles.add(staged)
                }
            }

            val builder = Uri.Builder()
                .scheme("orbito")
                .authority("vault")
            if (sharedSubject.isNotEmpty() || sharedText.isNotEmpty()) {
                builder.appendQueryParameter("title", sharedSubject.ifEmpty { sharedText })
            }
            if (skippedTooLarge > 0) {
                builder.appendQueryParameter("skippedTooLarge", skippedTooLarge.toString())
                if (stagedFiles.isEmpty()) {
                    builder.appendQueryParameter("tooLarge", "true")
                }
            }
            if (stagedFiles.size == 1) {
                val only = stagedFiles.first()
                builder.appendQueryParameter("sharedPath", only.path)
                builder.appendQueryParameter("sharedName", only.name)
                builder.appendQueryParameter("sharedMime", only.mime)
            } else if (stagedFiles.size > 1) {
                val arr = JSONArray()
                for (item in stagedFiles) {
                    arr.put(
                        JSONObject().apply {
                            put("path", item.path)
                            put("name", item.name)
                            put("mime", item.mime)
                        }
                    )
                }
                builder.appendQueryParameter("sharedBatch", arr.toString())
            }
            builder.build()
        } else {
            var extractedUrl = ""
            var titleText = sharedSubject

            if ((action == Intent.ACTION_SEND || action == Intent.ACTION_SEND_MULTIPLE) && sharedText.isNotEmpty()) {
                val urlMatch = Regex("https?://\\S+").find(sharedText)
                if (urlMatch != null) {
                    extractedUrl = urlMatch.value.trimEnd(',', '.', ';', ')')
                    if (titleText.isEmpty()) {
                        titleText = sharedText.replace(urlMatch.value, "").replace(Regex("\\s+"), " ").trim()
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
