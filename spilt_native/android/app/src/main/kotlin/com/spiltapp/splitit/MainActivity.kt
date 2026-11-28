package com.spiltapp.splitit

import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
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
                    "getAppFilesDirectory" -> {
                        result.success(filesDir.absolutePath)
                    }
                    "getAppCacheDirectory" -> {
                        result.success(cacheDir.absolutePath)
                    }
                    "getAppVersion" -> {
                        try {
                            val pInfo = packageManager.getPackageInfo(packageName, 0)
                            val versionName = pInfo.versionName ?: "1.0.0"
                            result.success(mapOf(
                                "versionName" to versionName,
                                "versionCode" to getVersionCodeCompat(pInfo)
                            ))
                        } catch (e: Exception) {
                            result.error("VERSION_ERROR", e.message, null)
                        }
                    }
                    "getApkVersion" -> {
                        val filePath: String = call.argument("filePath") ?: run {
                            result.error("MISSING_ARG", "filePath is required", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val file = File(filePath)
                            if (file.exists()) {
                                val archiveInfo = packageManager.getPackageArchiveInfo(file.absolutePath, 0)
                                if (archiveInfo != null) {
                                    result.success(mapOf(
                                        "packageName" to (archiveInfo.packageName ?: ""),
                                        "versionName" to (archiveInfo.versionName ?: ""),
                                        "versionCode" to getVersionCodeCompat(archiveInfo)
                                    ))
                                    return@setMethodCallHandler
                                }
                            }
                            result.success(null)
                        } catch (e: Exception) {
                            result.success(null)
                        }
                    }
                    "canInstallPackages" -> {
                        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                            result.success(packageManager.canRequestPackageInstalls())
                        } else {
                            result.success(true)
                        }
                    }
                    "cleanUpUpdateApk" -> {
                        try {
                            val updatesDir = File(cacheDir, "updates")
                            if (updatesDir.exists()) {
                                updatesDir.deleteRecursively()
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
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
                    "shareSummaryImage" -> {
                        val base64: String = call.argument("base64") ?: run {
                            result.error("MISSING_ARG", "base64 is required", null); return@setMethodCallHandler
                        }
                        val fileName: String = call.argument("fileName") ?: "Trip_Summary_${System.currentTimeMillis()}"
                        shareSummaryImage(base64, fileName, result)
                    }
                    "shareSummaryPdf" -> {
                        val jsonData: String = call.argument("jsonData") ?: run {
                            result.error("MISSING_ARG", "jsonData is required", null); return@setMethodCallHandler
                        }
                        val fileName: String = call.argument("fileName") ?: "Trip_Summary_${System.currentTimeMillis()}"
                        shareSummaryPdfFromData(jsonData, fileName, result)
                    }
                    "saveSummaryPdf" -> {
                        val jsonData: String = call.argument("jsonData") ?: run {
                            result.error("MISSING_ARG", "jsonData is required", null); return@setMethodCallHandler
                        }
                        val fileName: String = call.argument("fileName") ?: "Trip_Summary_${System.currentTimeMillis()}"
                        saveSummaryPdfFromData(jsonData, fileName, result)
                    }
                    "installApk" -> {
                        val filePath: String = call.argument("filePath") ?: run {
                            result.error("MISSING_ARG", "filePath is required", null); return@setMethodCallHandler
                        }
                        installApk(filePath, result)
                    }
                    "openInstallSettings" -> {
                        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                            val manageIntent = Intent(android.provider.Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                                data = Uri.parse("package:$packageName")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(manageIntent)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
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
                runOnUiThread {
                    android.widget.Toast.makeText(applicationContext, "Photo saved to gallery", android.widget.Toast.LENGTH_LONG).show()
                }
                result.success(true)
            } else {
                result.success(false)
            }
        } catch (e: Exception) {
            result.error("SAVE_GALLERY_ERROR", e.message, null)
        }
    }

    private fun bitmapToPdf(bitmap: Bitmap): ByteArray {
        val pdfDocument = android.graphics.pdf.PdfDocument()
        val pageInfo = android.graphics.pdf.PdfDocument.PageInfo.Builder(bitmap.width, bitmap.height, 1).create()
        val page = pdfDocument.startPage(pageInfo)
        val canvas = page.canvas
        canvas.drawBitmap(bitmap, 0f, 0f, null)
        pdfDocument.finishPage(page)
        val stream = ByteArrayOutputStream()
        pdfDocument.writeTo(stream)
        pdfDocument.close()
        return stream.toByteArray()
    }

    private fun shareSummaryImage(base64: String, fileName: String, result: MethodChannel.Result) {
        try {
            val bytes = Base64.decode(base64, Base64.DEFAULT)
            val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_").let {
                if (it.endsWith(".png", ignoreCase = true)) it else "$it.png"
            }
            val cacheDir = File(cacheDir, "shared_files").apply { mkdirs() }
            val file = File(cacheDir, safeName)
            FileOutputStream(file).use { it.write(bytes) }

            val authority = "${applicationContext.packageName}.fileprovider"
            val uri = FileProvider.getUriForFile(this, authority, file)

            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, uri)
                clipData = android.content.ClipData.newUri(contentResolver, safeName, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            val resInfoList = packageManager.queryIntentActivities(shareIntent, PackageManager.MATCH_DEFAULT_ONLY)
            for (resolveInfo in resInfoList) {
                grantUriPermission(resolveInfo.activityInfo.packageName, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            val chooser = Intent.createChooser(shareIntent, "Share Summary via…")
            startActivity(chooser)
            result.success(true)
        } catch (e: Exception) {
            result.error("SHARE_IMAGE_ERROR", e.message, null)
        }
    }

    private fun buildInvoicePdf(jsonData: String): ByteArray {
        val root = JSONObject(jsonData)
        val title = root.optString("title", "Trip Expense Summary")
        val date = root.optString("date", "")
        val grandTotal = root.optString("grandTotal", "₹0.00")
        val payers = root.optJSONArray("payers") ?: JSONArray()
        val shares = root.optJSONArray("shares") ?: JSONArray()
        val splits = root.optJSONArray("splits") ?: JSONArray()

        val pdfDocument = android.graphics.pdf.PdfDocument()
        val pageW = 595
        val pageH = 842
        var pageNum = 1

        var pageInfo = android.graphics.pdf.PdfDocument.PageInfo.Builder(pageW, pageH, pageNum).create()
        var page = pdfDocument.startPage(pageInfo)
        var canvas = page.canvas

        fun initPage(c: Canvas) {
            c.drawColor(Color.WHITE)
            // Top accent brand stripe
            val stripePaint = Paint().apply { color = Color.rgb(0xE5, 0x39, 0x35) }
            c.drawRect(0f, 0f, pageW.toFloat(), 5f, stripePaint)
        }
        initPage(canvas)

        val paintText = Paint().apply {
            isAntiAlias = true
            color = Color.rgb(0x18, 0x18, 0x1E)
        }
        val paintMuted = Paint().apply {
            isAntiAlias = true
            color = Color.rgb(0x66, 0x66, 0x77)
        }
        val paintLine = Paint().apply {
            color = Color.rgb(0xE5, 0xE5, 0xEA)
            strokeWidth = 1f
        }
        val paintRed = Paint().apply {
            isAntiAlias = true
            color = Color.rgb(0xE5, 0x39, 0x35)
        }
        val paintHeaderBar = Paint().apply {
            color = Color.rgb(0xF5, 0xF5, 0xF8)
        }
        val paintZebra = Paint().apply {
            color = Color.rgb(0xFA, 0xFA, 0xFC)
        }

        var y = 46f
        val margin = 36f
        val rightEdge = pageW - margin

        fun checkNewPage(needed: Float) {
            if (y + needed > pageH - 45f) {
                paintMuted.textSize = 8.5f
                paintMuted.typeface = Typeface.DEFAULT
                canvas.drawLine(margin, pageH - 32f, rightEdge, pageH - 32f, paintLine)
                canvas.drawText("Generated with SplitIt • Symmetrical Ledger", margin, pageH - 20f, paintMuted)
                val pgStr = "Page $pageNum"
                canvas.drawText(pgStr, rightEdge - paintMuted.measureText(pgStr), pageH - 20f, paintMuted)

                pdfDocument.finishPage(page)
                pageNum++
                pageInfo = android.graphics.pdf.PdfDocument.PageInfo.Builder(pageW, pageH, pageNum).create()
                page = pdfDocument.startPage(pageInfo)
                canvas = page.canvas
                initPage(canvas)
                y = 46f
            }
        }

        // Header
        paintRed.textSize = 20f
        paintRed.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        canvas.drawText("SplitIt", margin, y, paintRed)

        paintMuted.textSize = 8.5f
        paintMuted.typeface = Typeface.DEFAULT
        val subLabel = "EXPENSE SETTLEMENT STATEMENT"
        canvas.drawText(subLabel, margin + paintRed.measureText("SplitIt") + 10f, y - 2f, paintMuted)

        if (date.isNotEmpty()) {
            paintMuted.textSize = 9.5f
            paintMuted.typeface = Typeface.DEFAULT
            val dateWidth = paintMuted.measureText(date)
            canvas.drawText(date, rightEdge - dateWidth, y, paintMuted)
        }
        y += 24f

        paintText.textSize = 17f
        paintText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        canvas.drawText(title, margin, y, paintText)
        y += 12f

        canvas.drawLine(margin, y, rightEdge, y, paintLine)
        y += 18f

        fun drawSectionTable(sectionTitle: String, items: JSONArray) {
            if (items.length() == 0) return
            checkNewPage(44f)

            // Section Header Bar
            canvas.drawRoundRect(margin, y - 11f, rightEdge, y + 9f, 6f, 6f, paintHeaderBar)
            paintMuted.textSize = 9.5f
            paintMuted.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            canvas.drawText(sectionTitle, margin + 8f, y + 3f, paintMuted)
            y += 20f

            for (i in 0 until items.length()) {
                checkNewPage(24f)
                val item = items.optJSONObject(i) ?: continue
                val name = item.optString("name", "")
                val amount = item.optString("amount", "")

                // Subtle alternating zebra fill
                if (i % 2 == 1) {
                    canvas.drawRect(margin, y - 12f, rightEdge, y + 6f, paintZebra)
                }

                paintText.textSize = 10.5f
                paintText.typeface = Typeface.DEFAULT
                canvas.drawText(name, margin + 8f, y, paintText)

                paintText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                val amtW = paintText.measureText(amount)
                canvas.drawText(amount, rightEdge - 8f - amtW, y, paintText)

                y += 6f
                canvas.drawLine(margin, y, rightEdge, y, paintLine)
                y += 14f
            }
            y += 14f
        }

        drawSectionTable("WHO PAID", payers)
        drawSectionTable("EACH PERSON'S SHARE", shares)
        drawSectionTable("SELECTED SPLITS (${splits.length()})", splits)

        // Grand Total Box at the bottom of the document
        checkNewPage(85f)
        val boxPaint = Paint().apply {
            color = Color.rgb(0xFF, 0xF1, 0xF1)
        }
        val borderPaint = Paint().apply {
            color = Color.rgb(0xE5, 0x39, 0x35)
            style = Paint.Style.STROKE
            strokeWidth = 1.2f
        }
        val accentStripPaint = Paint().apply {
            color = Color.rgb(0xE5, 0x39, 0x35)
        }
        canvas.drawRoundRect(margin, y, rightEdge, y + 54f, 10f, 10f, boxPaint)
        canvas.drawRoundRect(margin, y, rightEdge, y + 54f, 10f, 10f, borderPaint)
        // Red accent indicator on left border of the box
        canvas.drawRoundRect(margin, y, margin + 6f, y + 54f, 6f, 6f, accentStripPaint)

        paintMuted.textSize = 10f
        paintMuted.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        canvas.drawText("GRAND TOTAL", margin + 18f, y + 32f, paintMuted)

        paintRed.textSize = 19f
        paintRed.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        val gtWidth = paintRed.measureText(grandTotal)
        canvas.drawText(grandTotal, rightEdge - 16f - gtWidth, y + 34f, paintRed)
        y += 76f

        // Footer on final page
        paintMuted.textSize = 8.5f
        paintMuted.typeface = Typeface.DEFAULT
        canvas.drawLine(margin, pageH - 32f, rightEdge, pageH - 32f, paintLine)
        canvas.drawText("Generated with SplitIt • Symmetrical Ledger", margin, pageH - 20f, paintMuted)
        val finalPgStr = "Page $pageNum"
        canvas.drawText(finalPgStr, rightEdge - paintMuted.measureText(finalPgStr), pageH - 20f, paintMuted)

        pdfDocument.finishPage(page)
        val out = ByteArrayOutputStream()
        pdfDocument.writeTo(out)
        pdfDocument.close()
        return out.toByteArray()
    }

    private fun shareSummaryPdfFromData(jsonData: String, fileName: String, result: MethodChannel.Result) {
        try {
            val pdfBytes = buildInvoicePdf(jsonData)
            val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_").let {
                if (it.endsWith(".pdf", ignoreCase = true)) it else "$it.pdf"
            }
            val cacheDir = File(cacheDir, "shared_files").apply { mkdirs() }
            val file = File(cacheDir, safeName)
            FileOutputStream(file).use { it.write(pdfBytes) }

            val authority = "${applicationContext.packageName}.fileprovider"
            val uri = FileProvider.getUriForFile(this, authority, file)

            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = "application/pdf"
                putExtra(Intent.EXTRA_STREAM, uri)
                clipData = android.content.ClipData.newUri(contentResolver, safeName, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            val resInfoList = packageManager.queryIntentActivities(shareIntent, PackageManager.MATCH_DEFAULT_ONLY)
            for (resolveInfo in resInfoList) {
                grantUriPermission(resolveInfo.activityInfo.packageName, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            val chooser = Intent.createChooser(shareIntent, "Share PDF Summary via…")
            startActivity(chooser)
            result.success(true)
        } catch (e: Exception) {
            result.error("SHARE_PDF_ERROR", e.message, null)
        }
    }

    private fun saveSummaryPdfFromData(jsonData: String, fileName: String, result: MethodChannel.Result) {
        try {
            val pdfBytes = buildInvoicePdf(jsonData)
            val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_").let {
                if (it.endsWith(".pdf", ignoreCase = true)) it else "$it.pdf"
            }

            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.Q) {
                val resolver = contentResolver
                val contentValues = android.content.ContentValues().apply {
                    put(android.provider.MediaStore.MediaColumns.DISPLAY_NAME, safeName)
                    put(android.provider.MediaStore.MediaColumns.MIME_TYPE, "application/pdf")
                    put(android.provider.MediaStore.MediaColumns.RELATIVE_PATH, android.os.Environment.DIRECTORY_DOWNLOADS + "/SplitIt")
                    put(android.provider.MediaStore.MediaColumns.IS_PENDING, 1)
                }
                val uri = resolver.insert(android.provider.MediaStore.Downloads.EXTERNAL_CONTENT_URI, contentValues)
                if (uri != null) {
                    resolver.openOutputStream(uri)?.use { it.write(pdfBytes) }
                    contentValues.clear()
                    contentValues.put(android.provider.MediaStore.MediaColumns.IS_PENDING, 0)
                    resolver.update(uri, contentValues, null, null)
                    runOnUiThread {
                        android.widget.Toast.makeText(applicationContext, "PDF saved to Downloads", android.widget.Toast.LENGTH_LONG).show()
                    }
                    result.success(true)
                } else {
                    result.success(false)
                }
            } else {
                val dir = File(android.os.Environment.getExternalStoragePublicDirectory(android.os.Environment.DIRECTORY_DOWNLOADS), "SplitIt")
                if (!dir.exists()) dir.mkdirs()
                val file = File(dir, safeName)
                FileOutputStream(file).use { it.write(pdfBytes) }
                runOnUiThread {
                    android.widget.Toast.makeText(applicationContext, "PDF saved to Downloads", android.widget.Toast.LENGTH_LONG).show()
                }
                result.success(true)
            }
        } catch (e: Exception) {
            result.error("SAVE_PDF_ERROR", e.message, null)
        }
    }

    private fun getVersionCodeCompat(info: android.content.pm.PackageInfo): Long {
        return if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }
    }

    private fun installApk(filePath: String, result: MethodChannel.Result) {
        try {
            android.util.Log.d("SplitItInstaller", "installApk called with $filePath")
            val file = File(filePath)
            if (!file.exists()) {
                android.util.Log.e("SplitItInstaller", "File does not exist at $filePath")
                result.error("FILE_NOT_FOUND", "APK file not found at $filePath", null)
                return
            }
            android.util.Log.d("SplitItInstaller", "File size: ${file.length()} bytes")

            // Validate APK archive before prompting permission or invoking system installer
            val archiveInfo = packageManager.getPackageArchiveInfo(file.absolutePath, 0)
            if (archiveInfo == null) {
                android.util.Log.e("SplitItInstaller", "Invalid or corrupted APK at $filePath")
                try { file.delete() } catch (_: Exception) {}
                result.success("INVALID_APK")
                return
            }
            if (archiveInfo.packageName != packageName) {
                android.util.Log.e("SplitItInstaller", "APK package mismatch: ${archiveInfo.packageName}")
                try { file.delete() } catch (_: Exception) {}
                result.success("PACKAGE_MISMATCH")
                return
            }
            val installedInfo = packageManager.getPackageInfo(packageName, 0)
            val installedCode = getVersionCodeCompat(installedInfo)
            val incomingCode = getVersionCodeCompat(archiveInfo)
            if (incomingCode <= installedCode) {
                android.util.Log.w("SplitItInstaller", "Incoming versionCode ($incomingCode) <= installed ($installedCode)")
                result.success("VERSION_NOT_NEWER")
                return
            }

            // Check if app has permission to install unknown apps (Android 8.0+)
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                if (!packageManager.canRequestPackageInstalls()) {
                    android.util.Log.d("SplitItInstaller", "Permission not granted, requesting Settings")
                    val manageIntent = Intent(android.provider.Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                        data = Uri.parse("package:$packageName")
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(manageIntent)
                    result.success("PERMISSION_REQUIRED")
                    return
                }
            }

            // Use Android's official PackageInstaller Session API so the APK is staged and fsynced
            // into system storage BEFORE the user confirmation dialog launches (no FileProvider handoff race).
            Thread {
                var session: android.content.pm.PackageInstaller.Session? = null
                try {
                    val installer = packageManager.packageInstaller
                    for (existing in installer.mySessions) {
                        try {
                            installer.abandonSession(existing.sessionId)
                        } catch (_: Exception) {}
                    }

                    val params = android.content.pm.PackageInstaller.SessionParams(
                        android.content.pm.PackageInstaller.SessionParams.MODE_FULL_INSTALL
                    ).apply {
                        setAppPackageName(packageName)
                        setSize(file.length())
                        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.S) {
                            setRequireUserAction(android.content.pm.PackageInstaller.SessionParams.USER_ACTION_REQUIRED)
                        }
                    }

                    val sessionId = installer.createSession(params)
                    session = installer.openSession(sessionId)

                    session.openWrite("SplitIt.apk", 0, file.length()).use { out ->
                        file.inputStream().use { input ->
                            val buffer = ByteArray(65536)
                            var read: Int
                            while (input.read(buffer).also { read = it } != -1) {
                                out.write(buffer, 0, read)
                            }
                        }
                        session.fsync(out)
                    }

                    val action = "$packageName.INSTALL_COMMIT_$sessionId"
                    var replied = false
                    val receiver = object : android.content.BroadcastReceiver() {
                        override fun onReceive(context: android.content.Context?, intent: Intent?) {
                            if (intent == null) {
                                try { applicationContext.unregisterReceiver(this) } catch (_: Exception) {}
                                if (!replied) {
                                    replied = true
                                    runOnUiThread { result.error("INSTALL_ERROR", "Empty installer response", null) }
                                }
                                return
                            }
                            val status = intent.getIntExtra(
                                android.content.pm.PackageInstaller.EXTRA_STATUS,
                                android.content.pm.PackageInstaller.STATUS_FAILURE
                            )
                            val msg = intent.getStringExtra(android.content.pm.PackageInstaller.EXTRA_STATUS_MESSAGE) ?: ""
                            android.util.Log.d("SplitItInstaller", "Session status=$status msg=$msg")

                            when (status) {
                                android.content.pm.PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                                    // Keep receiver registered so we receive the final SUCCESS / FAILURE result
                                    // after the user finishes confirming in the system installer.
                                    val confirmIntent = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.TIRAMISU) {
                                        intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
                                    } else {
                                        @Suppress("DEPRECATION")
                                        intent.getParcelableExtra(Intent.EXTRA_INTENT)
                                    }
                                    if (confirmIntent != null) {
                                        confirmIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                        try {
                                            startActivity(confirmIntent)
                                        } catch (e: Exception) {
                                            android.util.Log.e("SplitItInstaller", "Failed to launch confirmIntent: ${e.message}", e)
                                            try { applicationContext.unregisterReceiver(this) } catch (_: Exception) {}
                                            if (!replied) {
                                                replied = true
                                                runOnUiThread { installApkViaViewIntent(file, result) }
                                            }
                                        }
                                    } else {
                                        try { applicationContext.unregisterReceiver(this) } catch (_: Exception) {}
                                        if (!replied) {
                                            replied = true
                                            runOnUiThread { installApkViaViewIntent(file, result) }
                                        }
                                    }
                                }
                                android.content.pm.PackageInstaller.STATUS_SUCCESS -> {
                                    try { applicationContext.unregisterReceiver(this) } catch (_: Exception) {}
                                    if (!replied) {
                                        replied = true
                                        runOnUiThread { result.success("SUCCESS") }
                                    }
                                }
                                android.content.pm.PackageInstaller.STATUS_FAILURE_ABORTED -> {
                                    try { applicationContext.unregisterReceiver(this) } catch (_: Exception) {}
                                    if (!replied) {
                                        replied = true
                                        runOnUiThread { result.success("CANCELLED") }
                                    }
                                }
                                android.content.pm.PackageInstaller.STATUS_FAILURE_CONFLICT -> {
                                    android.util.Log.e("SplitItInstaller", "Signature/package conflict: $msg")
                                    try { applicationContext.unregisterReceiver(this) } catch (_: Exception) {}
                                    if (!replied) {
                                        replied = true
                                        runOnUiThread { result.success("SIGNATURE_CONFLICT:$msg") }
                                    }
                                }
                                else -> {
                                    android.util.Log.e("SplitItInstaller", "Session failed: $status $msg")
                                    try { applicationContext.unregisterReceiver(this) } catch (_: Exception) {}
                                    if (!replied) {
                                        replied = true
                                        val detail = if (msg.isNotEmpty()) msg else "Installation failed (code $status)"
                                        runOnUiThread { result.success("INSTALL_FAILED:$detail") }
                                    }
                                }
                            }
                        }
                    }

                    val filter = android.content.IntentFilter(action)
                    if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.TIRAMISU) {
                        applicationContext.registerReceiver(receiver, filter, android.content.Context.RECEIVER_NOT_EXPORTED)
                    } else {
                        @Suppress("DEPRECATION")
                        applicationContext.registerReceiver(receiver, filter)
                    }

                    val callbackIntent = Intent(action).setPackage(packageName)
                    val flags = android.app.PendingIntent.FLAG_UPDATE_CURRENT or
                        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.S) {
                            android.app.PendingIntent.FLAG_MUTABLE
                        } else {
                            0
                        }
                    val pendingIntent = android.app.PendingIntent.getBroadcast(this, sessionId, callbackIntent, flags)
                    session.commit(pendingIntent.intentSender)
                    session.close()
                    session = null
                } catch (e: Exception) {
                    android.util.Log.e("SplitItInstaller", "PackageInstaller session failed, falling back: ${e.message}", e)
                    try { session?.abandon() } catch (_: Exception) {}
                    runOnUiThread { installApkViaViewIntent(file, result) }
                }
            }.start()
        } catch (e: Exception) {
            android.util.Log.e("SplitItInstaller", "Exception in installApk: ${e.message}", e)
            result.error("INSTALL_ERROR", e.message, null)
        }
    }

    private fun installApkViaViewIntent(file: File, result: MethodChannel.Result) {
        try {
            val updatesDir = File(cacheDir, "updates").apply { mkdirs() }
            val cacheTarget = File(updatesDir, file.name)
            val targetFile = if (file.absolutePath != cacheTarget.absolutePath) {
                file.copyTo(cacheTarget, overwrite = true)
                cacheTarget
            } else {
                file
            }
            targetFile.setReadable(true, false)

            val authority = "${applicationContext.packageName}.fileprovider"
            val uri = FileProvider.getUriForFile(this, authority, targetFile)
            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                clipData = android.content.ClipData.newRawUri("Split It Update", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_ACTIVITY_CLEAR_TASK)
            }
            startActivity(installIntent)
            result.success("SUCCESS")
        } catch (e: Exception) {
            result.error("INSTALL_ERROR", e.message, null)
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
