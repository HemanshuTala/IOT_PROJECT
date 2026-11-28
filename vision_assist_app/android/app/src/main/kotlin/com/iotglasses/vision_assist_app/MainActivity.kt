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
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val callChannelName = "com.iotglasses.vision_assist_app/call"
    private val vlmChannelName = "com.iotglasses.vision_assist_app/local_vlm"
    private val vlmProgressChannelName = "com.iotglasses.vision_assist_app/local_vlm_progress"

    private var localVlm: LocalLfmRunner? = null
    private var progressSink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val runner = LocalLfmRunner(applicationContext)
        localVlm = runner

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, vlmProgressChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    progressSink = events
                }

                override fun onCancel(arguments: Any?) {
                    progressSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, callChannelName)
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

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, vlmChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isModelReady" -> {
                        result.success(runner.isModelReady())
                    }
                    "getModelSizeMb" -> {
                        result.success(runner.getModelSizeMb())
                    }
                    "downloadModel" -> {
                        runner.downloadModel(
                            onProgress = { pct -> progressSink?.success(pct) },
                            onComplete = { ok, msg ->
                                result.success(mapOf("ok" to ok, "message" to msg))
                            }
                        )
                    }
                    "describeImage" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val prompt = call.argument<String>("prompt")
                            ?: "Describe what is directly ahead in one short sentence."
                        if (bytes == null || bytes.isEmpty()) {
                            result.success(mapOf("ok" to false, "text" to "Empty image", "ms" to 0L))
                            return@setMethodCallHandler
                        }
                        runner.describeImage(bytes, prompt) { ok, text, ms ->
                            result.success(mapOf("ok" to ok, "text" to text, "ms" to ms))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        localVlm?.close()
        super.onDestroy()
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
