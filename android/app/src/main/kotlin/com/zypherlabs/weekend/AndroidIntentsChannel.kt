package com.zypherlabs.weekend

import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationManagerCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Opens the real Android settings screens for Weekend and reports what the OS
 * actually allows.
 *
 * Why a platform channel
 * ----------------------
 * Every target here is an `Intent` action owned by the OS, most of them added
 * after the minimum API Weekend supports.  `permission_handler` covers app
 * details and system settings, but not per-channel notification settings,
 * channel importance, or the Android 13+ per-app language screen, and it has
 * no way to report the lock-screen visibility the user chose.
 *
 * What this deliberately does NOT do
 * ---------------------------------
 * Nothing here mutes, un-mutes, re-prioritises or re-creates a channel.  Once a
 * channel exists Android owns its sound, vibration, importance and lock-screen
 * visibility, and an app that silently rewrote them would be lying about what
 * the user asked for.  Channel creation happens in the Dart layer, which is the
 * only write path there is.
 *
 * Failures are reported as a launch failure rather than swallowed: an empty
 * `resolveActivity` on an OEM build must not look like "settings opened".
 */
class AndroidIntentsChannel(
    private val context: Context,
    private val messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    fun attach() {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    fun dispose() {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "openAppNotificationSettings" -> result.success(
                launch(
                    appNotificationSettingsIntent(),
                    "no app notification settings screen",
                ),
            )

            "openChannelSettings" -> {
                val channelId = call.argument<String>("channelId")
                if (channelId.isNullOrBlank()) {
                    result.error("bad_args", "channelId is required", null)
                    return
                }
                result.success(
                    launch(
                        channelSettingsIntent(channelId),
                        "cannot open a single notification channel",
                    ),
                )
            }

            "openAppDetailsSettings" -> result.success(
                launch(appDetailsIntent(), "no application settings screen"),
            )

            "openAppLocaleSettings" -> result.success(
                launch(
                    appLocaleIntent(),
                    "cannot set the app language on this Android version",
                ),
            )

            "openLocationSettings" -> result.success(
                launch(
                    Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS),
                    "no location settings screen",
                ),
            )

            "openBatterySettings" -> result.success(
                launch(batterySettingsIntent(), "no battery settings screen"),
            )

            "openStorageSettings" -> result.success(
                launch(appStorageIntent(), "no storage settings screen"),
            )

            "areNotificationsEnabled" -> result.success(areNotificationsEnabled())

            "getChannelStates" -> result.success(channelStates())

            else -> result.notImplemented()
        }
    }

    private fun launch(intent: Intent, failureMessage: String): Boolean {
        if (intent.resolveActivity(context.packageManager) == null) {
            Log.w(TAG, "launch refused: $failureMessage")
            return false
        }
        return try {
            context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            true
        } catch (e: Exception) {
            // An OEM can still refuse an activity it advertised, so a refused
            // launch is reported as a failure instead of a silent success.
            Log.w(TAG, "launch failed: $failureMessage (${e.javaClass.simpleName})")
            false
        }
    }

    private fun appNotificationSettingsIntent(): Intent =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        } else {
            // No app notification screen before Oreo; the app page is the only
            // supported equivalent.
            appDetailsIntent()
        }

    private fun channelSettingsIntent(channelId: String): Intent =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                .putExtra(Settings.EXTRA_CHANNEL_ID, channelId)
        } else {
            appNotificationSettingsIntent()
        }

    private fun appDetailsIntent(): Intent =
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
            .setData(Uri.fromParts("package", context.packageName, null))

    private fun appStorageIntent(): Intent =
        // There is no public "this app's storage" intent. The App Info page
        // carries the storage entry, so that is the closest supported target.
        appDetailsIntent()

    private fun appLocaleIntent(): Intent =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Intent(Settings.ACTION_APP_LOCALE_SETTINGS)
                .setData(Uri.fromParts("package", context.packageName, null))
        } else {
            appDetailsIntent()
        }

    private fun batterySettingsIntent(): Intent {
        // The ignore-optimisation dialog is the useful screen: it is where the
        // user actually decides whether Weekend may run in the background.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val request = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                .setData(Uri.parse("package:${context.packageName}"))
            if (request.resolveActivity(context.packageManager) != null) return request

            val list = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            if (list.resolveActivity(context.packageManager) != null) return list
        }
        return appDetailsIntent()
    }

    private fun areNotificationsEnabled(): Boolean =
        NotificationManagerCompat.from(context).areNotificationsEnabled()

    /**
     * Reports every notification channel the app has created, plus the master
     * permission state, exactly as Android currently holds it.
     *
     * The UI reads this instead of assuming its own request succeeded: a channel
     * the user later muted in system settings must show as muted here, or the
     * settings screen would claim something the OS no longer agrees with.
     */
    private fun channelStates(): Map<String, Any?> {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
                as? NotificationManager
            ?: return mapOf(
                "notificationsEnabled" to areNotificationsEnabled(),
                "channels" to emptyList<Map<String, Any?>>(),
            )

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            // Pre-Oreo has no channels at all: sound and vibration follow the
            // single app-level notification permission only.
            return mapOf(
                "notificationsEnabled" to areNotificationsEnabled(),
                "channels" to emptyList<Map<String, Any?>>(),
            )
        }

        val channels = manager.notificationChannels?.map { channel ->
            mapOf(
                "id" to channel.id,
                "name" to channel.name?.toString(),
                "description" to channel.description?.toString(),
                // NotificationManager.IMPORTANCE_* == NotificationManagerCompat
                // importance constants, so the raw Int is stable across both.
                "importance" to channel.importance,
                "sound" to (channel.sound != null),
                "vibration" to channel.shouldVibrate(),
                "showBadge" to channel.canShowBadge(),
                "lockScreenVisibility" to channel.lockscreenVisibility,
                "group" to channel.group,
                "canBypassDnd" to (
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
                        channel.canBypassDnd()
                    ),
            )
        } ?: emptyList()

        return mapOf(
            "notificationsEnabled" to areNotificationsEnabled(),
            "channels" to channels,
        )
    }

    private companion object {
        const val TAG = "WeekendIntents"
        const val CHANNEL = "com.zypherlabs.weekend/android_settings"
    }
}