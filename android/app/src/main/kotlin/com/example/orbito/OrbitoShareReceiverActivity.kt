package com.example.orbito

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle

/**
 * #19 Android `Share -> Orbito` (`ACTION_SEND`) trampoline receiver.
 * Extracts shared URL / text / subject from Chrome, YouTube, or Docs and opens
 * Orbito's pre-filled Quick Capture sheet cleanly.
 */
class OrbitoShareReceiverActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val action = intent?.action
        val sharedText = intent?.getStringExtra(Intent.EXTRA_TEXT)?.trim() ?: ""
        val sharedSubject = intent?.getStringExtra(Intent.EXTRA_SUBJECT)?.trim() ?: ""

        var extractedUrl = ""
        var titleText = sharedSubject

        if (action == Intent.ACTION_SEND && sharedText.isNotEmpty()) {
            val urlMatch = Regex("https?://\\S+").find(sharedText)
            if (urlMatch != null) {
                extractedUrl = urlMatch.value
                if (titleText.isEmpty()) {
                    titleText = sharedText.replace(extractedUrl, "").trim()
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

        val mainIntent = Intent(this, MainActivity::class.java).apply {
            this.action = "es.antonborri.home_widget.action.LAUNCH"
            data = uriBuilder.build()
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        startActivity(mainIntent)
        finish()
    }
}
