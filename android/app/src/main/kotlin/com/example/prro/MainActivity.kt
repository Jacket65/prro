package com.example.prro

import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val DEVICE_SECURITY_CHANNEL = "prro/device_security"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DEVICE_SECURITY_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "collect" -> result.success(collectDeviceSecurity())
                    else -> result.notImplemented()
                }
            }
    }

    private fun collectDeviceSecurity(): Map<String, Any> {
        return mapOf(
            "platform" to "android",
            "osVersion" to Build.VERSION.RELEASE,
            "androidSdkInt" to Build.VERSION.SDK_INT,
            "hasNfc" to packageManager.hasSystemFeature(PackageManager.FEATURE_NFC),
            "isCompromised" to isRooted(),
            "isDeveloperModeEnabled" to isGlobalSettingEnabled("development_settings_enabled"),
            "isDebugModeEnabled" to (
                isGlobalSettingEnabled("adb_enabled") ||
                    isGlobalSettingEnabled("adb_wifi_enabled")
                ),
        )
    }

    private fun isGlobalSettingEnabled(name: String): Boolean {
        return try {
            Settings.Global.getInt(contentResolver, name, 0) != 0
        } catch (_: Exception) {
            false
        }
    }

    private fun isRooted(): Boolean {
        val tags = Build.TAGS
        if (tags != null && tags.contains("test-keys")) return true

        val rootPaths = listOf(
            "/system/app/Superuser.apk",
            "/sbin/su",
            "/system/bin/su",
            "/system/xbin/su",
            "/data/local/xbin/su",
            "/data/local/bin/su",
            "/system/sd/xbin/su",
            "/system/bin/failsafe/su",
            "/data/local/su",
            "/su/bin/su",
            "/system/xbin/daemonsu",
            "/system/bin/daemonsu",
            "/system/bin/.ext/.su",
            "/system/xbin/sugote",
            "/system/bin/magisk",
            "/sbin/.magisk",
            "/data/adb/magisk",
            "/data/adb/modules",
            "/cache/.disable_magisk",
        )
        if (rootPaths.any { File(it).exists() }) return true

        val rootPackages = listOf(
            "com.topjohnwu.magisk",
            "com.topjohnwu.magisk.debug",
            "eu.chainfire.supersu",
            "com.noshufou.android.su",
            "com.noshufou.android.su.elite",
            "com.koushikdutta.superuser",
            "com.thirdparty.superuser",
            "com.yellowes.su",
            "com.devadvance.rootcloak",
            "com.devadvance.rootcloakplus",
            "com.formyhm.hideroot",
            "com.formyhm.hiderootPremium",
            "com.amphoras.hidemyroot",
            "com.amphoras.hidemyrootadfree",
            "com.saurik.substrate",
            "de.robv.android.xposed.installer",
            "com.kingroot.kinguser",
            "com.kingo.root",
            "com.ramdroid.appquarantine",
            "com.ramdroid.appquarantinepro",
        )
        return rootPackages.any { isPackageInstalled(it) }
    }

    @Suppress("DEPRECATION")
    private fun isPackageInstalled(packageName: String): Boolean {
        return try {
            packageManager.getApplicationInfo(packageName, 0)
            true
        } catch (_: PackageManager.NameNotFoundException) {
            false
        }
    }
}
