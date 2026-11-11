package com.spiltapp.splitit

import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.net.Uri
import android.util.Base64
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {

    private var flutterChannel: MethodChannel? = null
    private var sensorManager: SensorManager? = null
    private var accelerometer: Sensor? = null
    private var shakeListener: SensorEventListener? = null
    private var lastShakeTimestamp: Long = 0

    companion object {
        private const val CHANNEL = "com.spiltapp/share"
        private const val PHONE_HINT_REQ_CODE = 10091

        // Known UPI apps: display name -> package name
        val KNOWN_UPI_APPS = listOf(
            Pair("Google Pay",   "com.google.android.apps.nbu.paisa.user"),
            Pair("PhonePe",      "com.phonepe.app"),
            Pair("Paytm",        "net.one97.paytm"),
            Pair("BHIM",         "in.org.npci.upiapp"),
            Pair("Amazon Pay",   "in.amazon.mShop.android.shopping"),
            Pair("Amazon Pay",   "com.amazon.mShop.android.shopping"),
            Pair("FamPay",       "com.fampay.in"),
            Pair("Slice",        "indwin.c3.shareapp"),
            Pair("Navi",         "com.naviapp"),
            Pair("POP UPI",      "com.popclub.android"),
            Pair("CRED",         "com.dreamplug.androidapp"),
            Pair("MobiKwik",     "com.mobikwik_new"),
            Pair("BharatPe",     "com.bharatpe.app"),
            Pair("PayZapp",      "com.hdfcbank.payzapp"),
            Pair("YONO SBI",     "com.sbi.lotusintouch"),
            Pair("BHIM SBI Pay", "com.sbi.upi"),
            Pair("iMobile Pay",  "com.csam.icici.bank.imobile"),
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val mChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        flutterChannel = mChannel
        setupShakeDetector()

        mChannel.setMethodCallHandler { call, result ->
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
                    "saveQRToGallery" -> {
                        val base64: String = call.argument("base64") ?: run {
                            result.error("MISSING_ARG", "base64 is required", null)
                            return@setMethodCallHandler
                        }
                        val fileName: String = call.argument("fileName") ?: "SplitIt_QR_${System.currentTimeMillis()}"
                        saveQRToGallery(base64, fileName, result)
                    }
                    "getInstalledUPIApps" -> {
                        getInstalledUPIApps(result)
                    }
                    "openApp" -> {
                        val packageName: String = call.argument("package") ?: run {
                            result.error("MISSING_ARG", "package is required", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
                            if (launchIntent != null) {
                                launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(launchIntent)
                                result.success(true)
                            } else {
                                result.success(false)
                            }
                        } catch (e: Exception) {
                            result.error("OPEN_APP_ERROR", e.message, null)
                        }
                    }
                    "getDevicePhoneNumbers" -> {
                        getDevicePhoneNumbers(result)
                    }
                    "requestPhoneNumberHint" -> {
                        requestPhoneNumberHint(result)
                    }
                    "playClickSound" -> {
                        playMechanicalClick()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun drawableToBitmap(drawable: Drawable): Bitmap {
        if (drawable is BitmapDrawable && drawable.bitmap != null) {
            return drawable.bitmap
        }
        val width = if (drawable.intrinsicWidth > 0) drawable.intrinsicWidth else 96
        val height = if (drawable.intrinsicHeight > 0) drawable.intrinsicHeight else 96
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        drawable.setBounds(0, 0, canvas.width, canvas.height)
        drawable.draw(canvas)
        return bitmap
    }

    /** Returns a JSON array of installed UPI apps: [{name, package, iconBase64}] */
    private fun getInstalledUPIApps(result: MethodChannel.Result) {
        try {
            val pm = packageManager
            val arr = JSONArray()
            val addedNames = mutableSetOf<String>()
            for ((name, pkg) in KNOWN_UPI_APPS) {
                if (addedNames.contains(name)) continue
                try {
                    val appInfo = pm.getApplicationInfo(pkg, 0) // throws if not installed
                    val drawable = pm.getApplicationIcon(appInfo)
                    val bmp = drawableToBitmap(drawable)
                    val stream = ByteArrayOutputStream()
                    val scaled = Bitmap.createScaledBitmap(bmp, 96, 96, true)
                    scaled.compress(Bitmap.CompressFormat.PNG, 90, stream)
                    val base64Icon = Base64.encodeToString(stream.toByteArray(), Base64.NO_WRAP)

                    val obj = JSONObject()
                    obj.put("name", name)
                    obj.put("package", pkg)
                    obj.put("iconBase64", base64Icon)
                    arr.put(obj)
                    addedNames.add(name)
                } catch (_: Exception) { /* app not installed */ }
            }
            result.success(arr.toString())
        } catch (e: Exception) {
            result.error("UPI_APPS_ERROR", e.message, null)
        }
    }

    /** Returns phone numbers directly from hardware SIM cards via SubscriptionManager / TelephonyManager */
    private fun getDevicePhoneNumbers(result: MethodChannel.Result) {
        val numbers = mutableListOf<String>()
        try {
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.LOLLIPOP_MR1) {
                val sm = getSystemService(android.content.Context.TELEPHONY_SUBSCRIPTION_SERVICE) as? android.telephony.SubscriptionManager
                if (checkSelfPermission(android.Manifest.permission.READ_PHONE_NUMBERS) == android.content.pm.PackageManager.PERMISSION_GRANTED ||
                    checkSelfPermission(android.Manifest.permission.READ_PHONE_STATE) == android.content.pm.PackageManager.PERMISSION_GRANTED) {
                    sm?.activeSubscriptionInfoList?.forEach { info ->
                        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.TIRAMISU) {
                            val num = sm.getPhoneNumber(info.subscriptionId)
                            if (!num.isNullOrBlank() && !numbers.contains(num)) numbers.add(num)
                        } else {
                            @Suppress("DEPRECATION")
                            val num = info.number
                            if (!num.isNullOrBlank() && !numbers.contains(num)) numbers.add(num)
                        }
                    }
                }
            }
        } catch (_: Exception) {}

        try {
            val tm = getSystemService(android.content.Context.TELEPHONY_SERVICE) as? android.telephony.TelephonyManager
            if (checkSelfPermission(android.Manifest.permission.READ_PHONE_NUMBERS) == android.content.pm.PackageManager.PERMISSION_GRANTED ||
                checkSelfPermission(android.Manifest.permission.READ_PHONE_STATE) == android.content.pm.PackageManager.PERMISSION_GRANTED) {
                @Suppress("DEPRECATION")
                val line1 = tm?.line1Number
                if (!line1.isNullOrBlank() && !numbers.contains(line1)) {
                    numbers.add(line1)
                }
            }
        } catch (_: Exception) {}

        result.success(numbers)
    }

    private var phoneHintResult: MethodChannel.Result? = null

    /** Launches Google Play Services Phone Number Hint bottom sheet (same as Blinkit, Porter, Zomato) */
    private fun requestPhoneNumberHint(result: MethodChannel.Result) {
        try {
            phoneHintResult = result
            val request = com.google.android.gms.auth.api.identity.GetPhoneNumberHintIntentRequest.builder().build()
            com.google.android.gms.auth.api.identity.Identity.getSignInClient(this)
                .getPhoneNumberHintIntent(request)
                .addOnSuccessListener { pendingIntent ->
                    try {
                        startIntentSenderForResult(
                            pendingIntent.intentSender,
                            PHONE_HINT_REQ_CODE,
                            null, 0, 0, 0
                        )
                    } catch (e: Exception) {
                        phoneHintResult?.error("HINT_INTENT_FAIL", e.message, null)
                        phoneHintResult = null
                    }
                }
                .addOnFailureListener { _ ->
                    // No phone number found or feature unavailable
                    phoneHintResult?.success(null)
                    phoneHintResult = null
                }
        } catch (e: Exception) {
            phoneHintResult?.error("HINT_ERROR", e.message, null)
            phoneHintResult = null
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == PHONE_HINT_REQ_CODE) {
            if (resultCode == RESULT_OK && data != null) {
                try {
                    val phoneNumber = com.google.android.gms.auth.api.identity.Identity.getSignInClient(this)
                        .getPhoneNumberFromIntent(data)
                    phoneHintResult?.success(phoneNumber)
                } catch (e: Exception) {
                    phoneHintResult?.success(null)
                }
            } else {
                phoneHintResult?.success(null)
            }
            phoneHintResult = null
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
                type = "image/*"
                putExtra(Intent.EXTRA_STREAM, uri)
                if (text.isNotBlank()) {
                    putExtra(Intent.EXTRA_TEXT, text)
                }
                clipData = android.content.ClipData.newUri(contentResolver, "QR Code", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            val pm = packageManager
            val appAvailable = try { pm.getPackageInfo(targetPackage, 0); true } catch (_: Exception) { false }

            if (appAvailable) {
                grantUriPermission(targetPackage, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                val resInfoList = pm.queryIntentActivities(shareIntent, PackageManager.MATCH_DEFAULT_ONLY)
                for (resolveInfo in resInfoList) {
                    grantUriPermission(resolveInfo.activityInfo.packageName, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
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

    /** Saves a QR image directly to the device MediaStore / Pictures Gallery */
    private fun saveQRToGallery(base64: String, fileName: String, result: MethodChannel.Result) {
        try {
            val bytes = Base64.decode(base64, Base64.DEFAULT)
            val resolver = contentResolver
            val contentValues = android.content.ContentValues().apply {
                put(android.provider.MediaStore.MediaColumns.DISPLAY_NAME, "$fileName.png")
                put(android.provider.MediaStore.MediaColumns.MIME_TYPE, "image/png")
                if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.Q) {
                    put(android.provider.MediaStore.MediaColumns.RELATIVE_PATH, android.os.Environment.DIRECTORY_PICTURES + "/SplitIt")
                    put(android.provider.MediaStore.MediaColumns.IS_PENDING, 1)
                }
            }

            val imageUri = resolver.insert(android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI, contentValues)
            if (imageUri != null) {
                resolver.openOutputStream(imageUri)?.use { out ->
                    out.write(bytes)
                }
                if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.Q) {
                    contentValues.clear()
                    contentValues.put(android.provider.MediaStore.MediaColumns.IS_PENDING, 0)
                    resolver.update(imageUri, contentValues, null, null)
                }
                result.success(true)
            } else {
                result.success(false)
            }
        } catch (e: Exception) {
            result.error("SAVE_GALLERY_ERROR", e.message, null)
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
                val sample = (decay * (0.75 * wave1 + 0.25 * wave2) * Short.MAX_VALUE * 0.38).toInt()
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
            audioTrack.setVolume(0.40f)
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

    private fun setupShakeDetector() {
        sensorManager = getSystemService(SENSOR_SERVICE) as? SensorManager
        accelerometer = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)

        shakeListener = object : SensorEventListener {
            // Gravity components for continuous low-pass filtering (isolating pure dynamic acceleration)
            private val gravity = FloatArray(3) { 0f }
            private var gravityInitialized = false

            // Reversal tracking for Motorola chop / deliberate shake gesture
            private var currentDirection = 0 // 1 = positive peak, -1 = negative peak
            private var reversalCount = 0
            private var gestureStartTime = 0L

            // Calibrated thresholds:
            // 12.5 m/s^2 (~1.27g dynamic linear acceleration above gravity) requires an intentional wrist chop/shake
            private val ACCEL_THRESHOLD = 12.5f
            private val RESET_THRESHOLD = 4.0f
            private val GESTURE_WINDOW_MS = 850L
            private val MIN_REVERSALS = 3
            private val COOLDOWN_MS = 1500L

            override fun onSensorChanged(event: SensorEvent?) {
                if (event == null) return
                val now = System.currentTimeMillis()

                if (now - lastShakeTimestamp < COOLDOWN_MS) {
                    return
                }

                val rawX = event.values[0]
                val rawY = event.values[1]
                val rawZ = event.values[2]

                // Initialize gravity filter baseline on first event
                if (!gravityInitialized) {
                    gravity[0] = rawX
                    gravity[1] = rawY
                    gravity[2] = rawZ
                    gravityInitialized = true
                    return
                }

                // Low-pass filter to continuously isolate gravity vector (alpha = 0.8)
                val alpha = 0.8f
                gravity[0] = alpha * gravity[0] + (1 - alpha) * rawX
                gravity[1] = alpha * gravity[1] + (1 - alpha) * rawY
                gravity[2] = alpha * gravity[2] + (1 - alpha) * rawZ

                // High-pass filter: pure dynamic linear acceleration without gravity
                val linearX = rawX - gravity[0]
                val linearY = rawY - gravity[1]
                val linearZ = rawZ - gravity[2]

                // Reject vertical drop / bed toss impact:
                // When tossing phone on bed or sofa, impact shock is concentrated on Z-axis (screen face).
                // Intentional chop or sideways shake occurs primarily in the phone's X-Y plane.
                val planarMagnitude = Math.hypot(linearX.toDouble(), linearY.toDouble()).toFloat()
                if (Math.abs(linearZ) > 1.8f * planarMagnitude && Math.abs(linearZ) > 10.0f) {
                    reversalCount = 0
                    currentDirection = 0
                    return
                }

                // Select dominant planar gesture axis (X for lateral sideways shake, Y for vertical chop)
                val dominantLinear = if (Math.abs(linearX) > Math.abs(linearY)) linearX else linearY

                // Discard stale gestures outside the time window
                if (reversalCount > 0 && (now - gestureStartTime > GESTURE_WINDOW_MS)) {
                    reversalCount = 0
                    currentDirection = 0
                }

                // Direction reversal state machine
                if (dominantLinear > ACCEL_THRESHOLD) {
                    if (currentDirection <= 0) {
                        if (reversalCount == 0) {
                            gestureStartTime = now
                        }
                        currentDirection = 1
                        reversalCount++
                    }
                } else if (dominantLinear < -ACCEL_THRESHOLD) {
                    if (currentDirection >= 0) {
                        if (reversalCount == 0) {
                            gestureStartTime = now
                        }
                        currentDirection = -1
                        reversalCount++
                    }
                } else if (Math.abs(dominantLinear) < RESET_THRESHOLD) {
                    // Signal passes through near-zero zone, ready for next peak
                }

                // Fire only after achieving deliberate direction reversals (Motorola chop style)
                if (reversalCount >= MIN_REVERSALS) {
                    lastShakeTimestamp = now
                    reversalCount = 0
                    currentDirection = 0
                    flutterChannel?.invokeMethod("onDeviceShake", null)
                }
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        }
    }

    override fun onResume() {
        super.onResume()
        accelerometer?.let {
            sensorManager?.registerListener(shakeListener, it, SensorManager.SENSOR_DELAY_GAME)
        }
    }

    override fun onPause() {
        super.onPause()
        sensorManager?.unregisterListener(shakeListener)
    }
}
