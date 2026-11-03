package com.spiltapp.splitit

import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {

    companion object {
        private const val CHANNEL = "com.spiltapp/share"

        // Known UPI apps: display name -> package name
        val KNOWN_UPI_APPS = listOf(
            Pair("Google Pay",  "com.google.android.apps.nbu.paisa.user"),
            Pair("PhonePe",    "com.phonepe.app"),
            Pair("Paytm",      "net.one97.paytm"),
            Pair("BHIM",       "in.org.npci.upiapp"),
            Pair("Amazon Pay", "com.amazon.mShop.android.shopping"),
            Pair("FamPay",     "com.fampay.in"),
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "shareToGPay" -> {
                        val base64: String = call.argument("base64") ?: run {
                            result.error("MISSING_ARG", "base64 is required", null); return@setMethodCallHandler
                        }
                        val text: String = call.argument("text") ?: ""
                        shareQRToApp(base64, text, "com.google.android.apps.nbu.paisa.user", result)
                    }
                    "shareQRToApp" -> {
                        val base64: String = call.argument("base64") ?: run {
                            result.error("MISSING_ARG", "base64 is required", null); return@setMethodCallHandler
                        }
                        val text: String = call.argument("text") ?: ""
                        val packageName: String = call.argument("package") ?: run {
                            result.error("MISSING_ARG", "package is required", null); return@setMethodCallHandler
                        }
                        shareQRToApp(base64, text, packageName, result)
                    }
                    "getInstalledUPIApps" -> {
                        getInstalledUPIApps(result)
                    }
                    "playClickSound" -> {
                        playMechanicalClick()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /** Returns a JSON array of installed UPI apps: [{name, package}] */
    private fun getInstalledUPIApps(result: MethodChannel.Result) {
        try {
            val pm = packageManager
            val arr = JSONArray()
            for ((name, pkg) in KNOWN_UPI_APPS) {
                try {
                    pm.getPackageInfo(pkg, 0) // throws if not installed
                    val obj = JSONObject()
                    obj.put("name", name)
                    obj.put("package", pkg)
                    arr.put(obj)
                } catch (_: Exception) { /* app not installed */ }
            }
            result.success(arr.toString())
        } catch (e: Exception) {
            result.error("UPI_APPS_ERROR", e.message, null)
        }
    }

    /** Saves QR to cache and fires a targeted ACTION_SEND intent at the specified package */
    private fun shareQRToApp(base64: String, text: String, targetPackage: String, result: MethodChannel.Result) {
        try {
            val bytes = android.util.Base64.decode(base64, android.util.Base64.DEFAULT)
            val cacheDir = File(cacheDir, "qr_share").apply { mkdirs() }
            val file = File(cacheDir, "pay-qr.png")
            FileOutputStream(file).use { it.write(bytes) }

            val authority = "${applicationContext.packageName}.fileprovider"
            val uri: Uri = FileProvider.getUriForFile(this, authority, file)

            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_TEXT, text)
                clipData = android.content.ClipData.newRawUri("QR Code", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            val pm = packageManager
            val appAvailable = try { pm.getPackageInfo(targetPackage, 0); true } catch (_: Exception) { false }

            if (appAvailable) {
                grantUriPermission(targetPackage, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                shareIntent.setPackage(targetPackage)
                startActivity(shareIntent)
                result.success(true)
            } else {
                startActivity(Intent.createChooser(shareIntent, "Share QR via…"))
                result.success(false)
            }
        } catch (e: Exception) {
            result.error("SHARE_ERROR", e.message, null)
        }
    }

    private fun playMechanicalClick() {
        try {
            val sampleRate = 44100
            val durationMs = 18
            val numSamples = (sampleRate * durationMs / 1000)
            val buffer = ShortArray(numSamples)

            for (i in 0 until numSamples) {
                val t = i.toDouble() / sampleRate
                val decay = Math.exp(-t * 380.0)
                val wave1 = Math.sin(2.0 * Math.PI * 2600.0 * t)
                val wave2 = Math.sin(2.0 * Math.PI * 1300.0 * t)
                val sample = (decay * (0.75 * wave1 + 0.25 * wave2) * Short.MAX_VALUE * 0.95).toInt()
                buffer[i] = sample.coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
            }

            val audioTrack = android.media.AudioTrack(
                android.media.AudioManager.STREAM_MUSIC,
                sampleRate,
                android.media.AudioFormat.CHANNEL_OUT_MONO,
                android.media.AudioFormat.ENCODING_PCM_16BIT,
                numSamples * 2,
                android.media.AudioTrack.MODE_STATIC
            )
            audioTrack.write(buffer, 0, numSamples)
            audioTrack.setVolume(1.0f)
            audioTrack.play()

            android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
                audioTrack.release()
            }, 120)
        } catch (_: Exception) {
            try {
                window.decorView.playSoundEffect(android.view.SoundEffectConstants.CLICK)
            } catch (_: Exception) {}
        }
    }
}
