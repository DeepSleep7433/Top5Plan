package com.t5plan.app

import android.content.Intent
import android.media.MediaPlayer
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
import java.io.IOException
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.t5plan.app/installer"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "installApk" -> installApk(call.argument<String>("path"), result)
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.t5plan.app/sound"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "playAchievement" -> playAchievement(result)
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.t5plan.app/ocr"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "recognizeImage" -> recognizeImage(call.argument<String>("path"), result)
                else -> result.notImplemented()
            }
        }
    }

    private val textRecognizer by lazy {
        TextRecognition.getClient(ChineseTextRecognizerOptions.Builder().build())
    }

    private fun recognizeImage(path: String?, result: MethodChannel.Result) {
        if (path.isNullOrEmpty()) {
            result.error("invalid_path", "Image path is empty", null)
            return
        }
        try {
            val image = InputImage.fromFilePath(this, Uri.fromFile(File(path)))
            textRecognizer.process(image)
                .addOnSuccessListener { text ->
                    result.success(mapOf("text" to text.text))
                }
                .addOnFailureListener { e ->
                    result.error("ocr_failed", e.message, null)
                }
        } catch (e: IOException) {
            result.error("ocr_failed", e.message, null)
        } catch (e: Exception) {
            result.error("ocr_failed", e.message, null)
        }
    }

    private var achievementPlayer: MediaPlayer? = null

    private fun playAchievement(result: MethodChannel.Result) {
        try {
            achievementPlayer?.release()
            val afd = assets.openFd("flutter_assets/assets/sounds/mission_complete.wav")
            val player = MediaPlayer()
            player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
            player.setOnCompletionListener {
                it.release()
                if (achievementPlayer === it) achievementPlayer = null
            }
            player.prepare()
            player.start()
            achievementPlayer = player
            result.success(true)
        } catch (e: Exception) {
            result.error("sound_failed", e.message, null)
        }
    }

    private fun installApk(path: String?, result: MethodChannel.Result) {
        if (path.isNullOrEmpty()) {
            result.error("invalid_path", "APK path is empty", null)
            return
        }
        val file = try {
            File(path).canonicalFile
        } catch (e: Exception) {
            result.error("invalid_path", "Invalid APK path", null)
            return
        }
        val cacheRoot = cacheDir.canonicalFile
        val insideCache = file.path.startsWith(cacheRoot.path + File.separator)
        if (!file.exists() || !file.isFile || !insideCache || !file.name.endsWith(".apk")) {
            result.error("invalid_apk", "APK is missing or outside the update cache", null)
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !packageManager.canRequestPackageInstalls()
        ) {
            val settingsIntent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName")
            )
            startActivity(settingsIntent)
            result.success(mapOf("status" to "permission_required"))
            return
        }

        val uri = FileProvider.getUriForFile(
            this,
            "$packageName.fileprovider",
            file
        )
        val installIntent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(installIntent)
        result.success(mapOf("status" to "launched"))
    }
}
