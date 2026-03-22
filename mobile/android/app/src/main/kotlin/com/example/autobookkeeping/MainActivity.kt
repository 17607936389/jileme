package com.example.autobookkeeping

import android.Manifest
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity() {
    private var pendingNotificationPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "autobookkeeping/native"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isNotificationAccessGranted" -> {
                    result.success(
                        PaymentNotificationListenerService.isNotificationAccessGranted(this)
                    )
                }

                "getPermissionSetupStatus" -> {
                    result.success(buildPermissionSetupStatus())
                }

                "getInstallationId" -> {
                    result.success(
                        PaymentNotificationListenerService.getOrCreateInstallationId(this)
                    )
                }

                "openNotificationAccessSettings" -> {
                    val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(intent)
                    result.success(null)
                }

                "requestNotificationListenerRebind" -> {
                    result.success(requestNotificationListenerRebind())
                }

                "requestPostNotificationsPermission" -> {
                    requestPostNotificationsPermission(result)
                }

                "openAppNotificationSettings" -> {
                    result.success(
                        launchSettingsIntents(
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            },
                            buildAppDetailsIntent()
                        )
                    )
                }

                "openBatteryOptimizationSettings" -> {
                    result.success(openBatteryOptimizationSettings())
                }

                "openAutoStartSettings" -> {
                    result.success(openAutoStartSettings())
                }

                "openAppDetailsSettings" -> {
                    result.success(launchSettingsIntents(buildAppDetailsIntent()))
                }

                "getPendingTransactions" -> {
                    result.success(
                        PaymentNotificationListenerService.loadPendingTransactions(this)
                    )
                }

                "removePendingTransactions" -> {
                    val ids = call.argument<List<String>>("ids").orEmpty()
                    PaymentNotificationListenerService.removeTransactions(this, ids)
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)

        if (requestCode == REQUEST_CODE_POST_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingNotificationPermissionResult?.success(granted)
            pendingNotificationPermissionResult = null
        }
    }

    override fun onDestroy() {
        pendingNotificationPermissionResult?.error(
            "activity_destroyed",
            "Permission request was interrupted because the activity was destroyed.",
            null
        )
        pendingNotificationPermissionResult = null
        super.onDestroy()
    }

    private fun buildPermissionSetupStatus(): HashMap<String, Any> {
        val status = hashMapOf<String, Any>(
            "notification_access_granted" to
                PaymentNotificationListenerService.isNotificationAccessGranted(this),
            "listener_connected" to PaymentNotificationListenerService.isListenerConnected(this),
            "app_notifications_enabled" to NotificationManagerCompat.from(this)
                .areNotificationsEnabled(),
            "post_notifications_granted" to isPostNotificationsGranted(),
            "notification_runtime_permission_required" to
                (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU),
            "battery_optimization_ignored" to isIgnoringBatteryOptimizations(),
            "manufacturer" to Build.MANUFACTURER.orEmpty(),
            "brand" to Build.BRAND.orEmpty(),
            "sdk_int" to Build.VERSION.SDK_INT
        )

        PaymentNotificationListenerService.lastListenerConnectedAt(this)?.let { timestamp ->
            status["listener_connected_at"] = timestamp
        }

        Log.d(
            TAG,
            "Permission status access=${status["notification_access_granted"]} " +
                "live=${status["listener_connected"]} " +
                "postGranted=${status["post_notifications_granted"]} " +
                "batteryIgnored=${status["battery_optimization_ignored"]}"
        )

        return status
    }

    private fun requestNotificationListenerRebind(): Boolean {
        if (!PaymentNotificationListenerService.isNotificationAccessGranted(this)) {
            return false
        }
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                NotificationListenerService.requestRebind(
                    ComponentName(
                        this,
                        PaymentNotificationListenerService::class.java
                    )
                )
                true
            } else {
                false
            }
        } catch (error: Throwable) {
            Log.w(TAG, "Failed to request listener rebind", error)
            false
        }
    }

    private fun requestPostNotificationsPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(true)
            return
        }

        if (isPostNotificationsGranted()) {
            result.success(true)
            return
        }

        if (pendingNotificationPermissionResult != null) {
            result.error(
                "permission_request_in_progress",
                "A notification permission request is already in progress.",
                null
            )
            return
        }

        pendingNotificationPermissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_CODE_POST_NOTIFICATIONS
        )
    }

    private fun isPostNotificationsGranted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            return true
        }
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.POST_NOTIFICATIONS
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            return true
        }
        val powerManager = getSystemService(PowerManager::class.java)
        return powerManager?.isIgnoringBatteryOptimizations(packageName) ?: false
    }

    private fun openBatteryOptimizationSettings(): Boolean {
        val intents = mutableListOf<Intent>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            if (!isIgnoringBatteryOptimizations()) {
                intents.add(
                    Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                        data = Uri.parse("package:$packageName")
                    }
                )
            }
            intents.add(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        }
        intents.add(buildAppDetailsIntent())
        return launchSettingsIntents(*intents.toTypedArray())
    }

    private fun openAutoStartSettings(): Boolean {
        val normalizedManufacturer =
            "${Build.MANUFACTURER.orEmpty()} ${Build.BRAND.orEmpty()}".lowercase(Locale.US)
        val intents = mutableListOf<Intent>()

        when {
            normalizedManufacturer.contains("oppo") ||
                normalizedManufacturer.contains("oneplus") ||
                normalizedManufacturer.contains("realme") -> {
                    intents.add(
                        Intent().apply {
                            component = ComponentName(
                                "com.oplus.safecenter",
                                "com.oplus.safecenter.startupapp.view.StartupAppListActivity"
                            )
                        }
                    )
                    intents.add(
                        Intent().apply {
                            component = ComponentName(
                                "com.oplus.safecenter",
                                "com.oplus.safecenter.startupapp.StartupAppListActivity"
                            )
                        }
                    )
                    intents.add(
                        Intent().apply {
                            component = ComponentName(
                                "com.coloros.safecenter",
                                "com.coloros.safecenter.startupapp.StartupAppListActivity"
                            )
                        }
                    )
                    intents.add(
                        Intent().apply {
                            component = ComponentName(
                                "com.coloros.safecenter",
                                "com.coloros.safecenter.permission.startup.StartupAppListActivity"
                            )
                        }
                    )
                }

            normalizedManufacturer.contains("xiaomi") ||
                normalizedManufacturer.contains("redmi") ||
                normalizedManufacturer.contains("poco") -> {
                    intents.add(
                        Intent().apply {
                            component = ComponentName(
                                "com.miui.securitycenter",
                                "com.miui.permcenter.autostart.AutoStartManagementActivity"
                            )
                        }
                    )
                }

            normalizedManufacturer.contains("vivo") ||
                normalizedManufacturer.contains("iqoo") -> {
                    intents.add(
                        Intent().apply {
                            component = ComponentName(
                                "com.iqoo.secure",
                                "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"
                            )
                        }
                    )
                    intents.add(
                        Intent().apply {
                            component = ComponentName(
                                "com.vivo.permissionmanager",
                                "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"
                            )
                        }
                    )
                }

            normalizedManufacturer.contains("huawei") ||
                normalizedManufacturer.contains("honor") -> {
                    intents.add(
                        Intent().apply {
                            component = ComponentName(
                                "com.huawei.systemmanager",
                                "com.huawei.systemmanager.optimize.process.ProtectActivity"
                            )
                        }
                    )
                }
        }

        intents.add(buildAppDetailsIntent())
        return launchSettingsIntents(*intents.toTypedArray())
    }

    private fun buildAppDetailsIntent(): Intent {
        return Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.parse("package:$packageName")
        }
    }

    private fun launchSettingsIntents(vararg intents: Intent): Boolean {
        intents.forEach { intent ->
            try {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                if (intent.resolveActivity(packageManager) != null) {
                    startActivity(intent)
                    return true
                }
            } catch (error: Throwable) {
                Log.w(TAG, "Failed to launch intent ${intent.component ?: intent.action}", error)
            }
        }
        return false
    }

    private companion object {
        private const val TAG = "AutoBookkeepingNative"
        private const val REQUEST_CODE_POST_NOTIFICATIONS = 2013
    }
}
