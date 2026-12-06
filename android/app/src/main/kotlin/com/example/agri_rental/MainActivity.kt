package com.example.agri_rental

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.telephony.SmsManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val SMS_CHANNEL = "com.example.agri_rental/sms"
        private const val SMS_PERMISSION_REQUEST_CODE = 1001
    }

    private var pendingPhone: String? = null
    private var pendingMessage: String? = null
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SMS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasSmsPermission" -> {
                        val granted = Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                            checkSelfPermission(Manifest.permission.SEND_SMS) == PackageManager.PERMISSION_GRANTED
                        result.success(granted)
                    }
                    "sendDirectSms" -> {
                        val phone = call.argument<String>("phone")?.trim().orEmpty()
                        val message = call.argument<String>("message")?.trim().orEmpty()
                        if (phone.isEmpty() || message.isEmpty()) {
                            result.error("INVALID_ARGS", "Phone and message are required.", null)
                            return@setMethodCallHandler
                        }
                        sendSmsWithPermission(phone, message, result)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun sendSmsWithPermission(
        phone: String,
        message: String,
        result: MethodChannel.Result
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            checkSelfPermission(Manifest.permission.SEND_SMS) == PackageManager.PERMISSION_GRANTED
        ) {
            dispatchSms(phone, message, result)
        } else {
            pendingPhone = phone
            pendingMessage = message
            pendingResult = result
            requestPermissions(
                arrayOf(Manifest.permission.SEND_SMS),
                SMS_PERMISSION_REQUEST_CODE
            )
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == SMS_PERMISSION_REQUEST_CODE) {
            val res = pendingResult
            val phone = pendingPhone
            val msg = pendingMessage
            pendingResult = null
            pendingPhone = null
            pendingMessage = null

            if (res == null) return

            if (grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED &&
                !phone.isNullOrEmpty() &&
                !msg.isNullOrEmpty()
            ) {
                dispatchSms(phone, msg, res)
            } else {
                res.success(false)
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun dispatchSms(phone: String, message: String, result: MethodChannel.Result) {
        try {
            val smsManager: SmsManager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                applicationContext.getSystemService(SmsManager::class.java)
            } else {
                SmsManager.getDefault()
            }
            val parts = smsManager.divideMessage(message)
            smsManager.sendMultipartTextMessage(phone, null, parts, null, null)
            result.success(true)
        } catch (e: Exception) {
            result.error("SMS_FAILED", e.message ?: "Failed to send SMS", null)
        }
    }
}
