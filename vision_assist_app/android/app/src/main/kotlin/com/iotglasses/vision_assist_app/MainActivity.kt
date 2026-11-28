package com.iotglasses.vision_assist_app

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.telecom.TelecomManager
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.iotglasses.vision_assist_app/call"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "placeDirectCall") {
                    val number = call.argument<String>("number")?.trim().orEmpty()
                    if (number.isEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    result.success(placeDirectCall(number))
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun placeDirectCall(number: String): Boolean {
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.CALL_PHONE
        ) == PackageManager.PERMISSION_GRANTED
        if (!granted) return false

        val telUri = Uri.fromParts("tel", number, null)
        val telecom = getSystemService(Context.TELECOM_SERVICE) as? TelecomManager

        if (telecom != null) {
            try {
                val account = telecom.userSelectedOutgoingPhoneAccount
                    ?: telecom.callCapablePhoneAccounts.firstOrNull()
                val extras = Bundle()
                if (account != null) {
                    extras.putParcelable(TelecomManager.EXTRA_PHONE_ACCOUNT_HANDLE, account)
                }
                telecom.placeCall(telUri, extras)
                return true
            } catch (_: SecurityException) {
                // Fall through to ACTION_CALL intent
            } catch (_: Exception) {
                // Fall through to ACTION_CALL intent
            }
        }

        return try {
            val intent = Intent(Intent.ACTION_CALL, Uri.parse("tel:$number")).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                val dialer = telecom?.defaultDialerPackage
                if (!dialer.isNullOrEmpty()) {
                    setPackage(dialer)
                }
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }
}
