package com.laqta.app

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/// Hands a saved ad to another app. Laqta does not publish the post.
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "share" -> {
                        val packages = call.argument<List<String>>("packages") ?: emptyList()
                        val text = call.argument<String>("text") ?: ""
                        val image = call.argument<ByteArray>("image")
                        val mime = call.argument<String>("mime") ?: "image/jpeg"
                        result.success(shareImage(packages, text, image, mime))
                    }
                    "open" -> {
                        val packages = call.argument<List<String>>("packages") ?: emptyList()
                        val url = call.argument<String>("url") ?: ""
                        result.success(openApp(packages, url))
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun shareImage(
        packages: List<String>,
        text: String,
        image: ByteArray?,
        mime: String,
    ): Boolean {
        if (image == null || image.isEmpty()) return false
        val probe = Intent(Intent.ACTION_SEND).apply { type = mime }
        val pkg = firstResolving(packages, probe) ?: return false
        return try {
            val dir = File(cacheDir, "post_images").apply { mkdirs() }
            dir.listFiles()?.forEach { it.delete() }
            val ext = if (mime == "image/png") "png" else "jpg"
            val file = File(dir, "ad.$ext")
            file.writeBytes(image)
            val uri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                file,
            )
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = mime
                putExtra(Intent.EXTRA_TEXT, text)
                putExtra(Intent.EXTRA_STREAM, uri)
                clipData = ClipData.newRawUri("ad", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                setPackage(pkg)
            }
            grantUriPermission(pkg, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            false
        } catch (e: IllegalArgumentException) {
            false
        } catch (e: SecurityException) {
            false
        }
    }

    private fun openApp(packages: List<String>, url: String): Boolean {
        for (pkg in packages) {
            val launch = packageManager.getLaunchIntentForPackage(pkg) ?: continue
            return try {
                startActivity(launch)
                true
            } catch (e: ActivityNotFoundException) {
                false
            }
        }
        if (url.isEmpty()) return false
        return try {
            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }

    private fun firstResolving(packages: List<String>, intent: Intent): String? {
        for (pkg in packages) {
            val probe = Intent(intent).setPackage(pkg)
            if (packageManager.resolveActivity(probe, 0) != null) return pkg
        }
        return null
    }

    companion object {
        private const val CHANNEL = "com.laqta.app/platform_post"
    }
}
