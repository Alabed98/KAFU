package com.kafu.kafu

import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.security.MessageDigest
import java.util.concurrent.Executors

/**
 * Hosts the Flutter UI and the `com.kafu.kafu/app_update` channel used by the
 * GitHub Releases in-app updater. Only APKs inside `cacheDir/updates` can be
 * handed to the system installer; Android itself enforces that the APK is
 * signed with the same key as the installed app.
 */
class MainActivity : FlutterActivity() {
    private val backgroundExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler(::onMethodCall)
    }

    override fun onDestroy() {
        backgroundExecutor.shutdown()
        super.onDestroy()
    }

    private fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getAppVersion" -> getAppVersion(result)
            "getUpdateCacheDir" -> result.success(updatesDir().absolutePath)
            "canInstallPackages" -> result.success(canInstallPackages())
            "openInstallSettings" -> openInstallSettings(result)
            "installApk" -> installApk(call.argument<String>("filePath"), result)
            "computeSha256" -> computeSha256(call.argument<String>("filePath"), result)
            else -> result.notImplemented()
        }
    }

    private fun updatesDir(): File = File(cacheDir, UPDATES_DIR).apply { mkdirs() }

    private fun getAppVersion(result: MethodChannel.Result) {
        try {
            val info: PackageInfo =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    packageManager.getPackageInfo(
                        packageName,
                        PackageManager.PackageInfoFlags.of(0),
                    )
                } else {
                    @Suppress("DEPRECATION")
                    packageManager.getPackageInfo(packageName, 0)
                }
            val versionCode: Long =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    info.longVersionCode
                } else {
                    @Suppress("DEPRECATION")
                    info.versionCode.toLong()
                }
            result.success(
                mapOf(
                    "versionName" to (info.versionName ?: ""),
                    "versionCode" to versionCode.toInt(),
                ),
            )
        } catch (error: PackageManager.NameNotFoundException) {
            result.error("version_unavailable", "Package info unavailable", null)
        }
    }

    private fun canInstallPackages(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            packageManager.canRequestPackageInstalls()
        } else {
            true
        }

    private fun openInstallSettings(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            result.success(null)
            return
        }
        try {
            val intent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName"),
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            result.success(null)
        } catch (error: ActivityNotFoundException) {
            result.error("settings_unavailable", "Install settings unavailable", null)
        }
    }

    /** Resolves [filePath] only when it is an existing APK inside cache/updates. */
    private fun resolveUpdateApk(filePath: String?): File? {
        if (filePath.isNullOrBlank()) return null
        val baseDir = updatesDir().canonicalFile
        val file = File(filePath).canonicalFile
        val insideUpdates = file.parentFile?.canonicalFile == baseDir
        val isApk = file.name.endsWith(".apk", ignoreCase = true)
        return if (insideUpdates && isApk && file.isFile) file else null
    }

    private fun installApk(filePath: String?, result: MethodChannel.Result) {
        val apk = resolveUpdateApk(filePath)
        if (apk == null) {
            result.error("invalid_apk", "APK path rejected", null)
            return
        }
        if (!canInstallPackages()) {
            result.error("install_permission_missing", "Install permission missing", null)
            return
        }
        try {
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", apk)
            val intent = Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, APK_MIME_TYPE)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            result.success(null)
        } catch (error: IllegalArgumentException) {
            result.error("invalid_apk", "APK path rejected", null)
        } catch (error: ActivityNotFoundException) {
            result.error("installer_unavailable", "Package installer unavailable", null)
        }
    }

    private fun computeSha256(filePath: String?, result: MethodChannel.Result) {
        val apk = resolveUpdateApk(filePath)
        if (apk == null) {
            result.error("invalid_apk", "APK path rejected", null)
            return
        }
        backgroundExecutor.execute {
            try {
                val digest = MessageDigest.getInstance("SHA-256")
                FileInputStream(apk).use { input ->
                    val buffer = ByteArray(DEFAULT_BUFFER_SIZE * 8)
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) break
                        digest.update(buffer, 0, read)
                    }
                }
                val hex = digest.digest().joinToString("") { "%02x".format(it) }
                mainHandler.post { result.success(hex) }
            } catch (error: Exception) {
                mainHandler.post { result.error("hash_failed", "SHA-256 failed", null) }
            }
        }
    }

    private companion object {
        const val CHANNEL = "com.kafu.kafu/app_update"
        const val UPDATES_DIR = "updates"
        const val APK_MIME_TYPE = "application/vnd.android.package-archive"
    }
}
