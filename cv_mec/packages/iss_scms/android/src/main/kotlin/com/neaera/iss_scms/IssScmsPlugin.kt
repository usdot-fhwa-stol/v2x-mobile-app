package com.neaera.iss_scms

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import com.trafficauth.sdk.LocalSigning
import com.trafficauth.sdk.TokenType
import com.trafficauth.sdk.ScmsEnvironment
import com.trafficauth.sdk.ValidateStatus
import com.trafficauth.sdk.SigningAPIState
import android.content.Context
import kotlinx.coroutines.*
import android.util.Log
import java.time.ZoneOffset

/** IssScmsPlugin */
class IssScmsPlugin: FlutterPlugin, MethodCallHandler {
  /// The MethodChannel that will the communication between Flutter and native Android
  ///
  /// This local reference serves to register the plugin with the Flutter Engine and unregister it
  /// when the Flutter Engine is detached from the Activity
  private lateinit var channel : MethodChannel
  private lateinit var context : Context
  private lateinit var scope : CoroutineScope

  override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
    channel = MethodChannel(flutterPluginBinding.binaryMessenger, "iss_scms")
    channel.setMethodCallHandler(this)
    context = flutterPluginBinding.applicationContext
    scope = CoroutineScope(Dispatchers.IO)
  }

  override fun onMethodCall(call: MethodCall, result: Result) {
    val args = call.arguments<Map<String, Any>>()
    if (call.method == "getPlatformVersion") {
      result.success("Android ${android.os.Build.VERSION.RELEASE}")
    }else if(call.method == "init"){
      LocalSigning.init(context, ScmsEnvironment.PREPRODUCTION)
      result.success(null)
    }
    else if(call.method == "validate"){
      val message = args?.get("message") as ByteArray
      val shouldValidate = args["shouldValidate"] as? Boolean ?: true
      val includeTiming = args["includeTiming"] as? Boolean ?: false
      val startTime = if (includeTiming) System.nanoTime() else 0L
      var endTime = 0L
      var status = ValidateStatus.FAILURE
      try{
        val (valid, _) = LocalSigning.validate(message, shouldValidate)
        if (includeTiming) endTime = System.nanoTime()
        status = valid
      } catch (e: Exception) {
        if (includeTiming) endTime = System.nanoTime()
        Log.e("IssScmsPlugin", "Failure validating message: ${e.message}")
      }
      if (includeTiming) {
        val sdkDurationUs = (endTime - startTime) / 1_000L
        result.success(
          mapOf(
            "status" to status.name,
            "sdkDurationUs" to sdkDurationUs
          )
        )
      } else {
        result.success(status.name)
      }
    }else if(call.method == "sign"){
      val includeTiming = args?.get("includeTiming") as? Boolean ?: false
      val state = LocalSigning.getState()
      if( state== SigningAPIState.READY){
        val psid = args?.get("psid") as Int
        val tbsOer = args?.get("tbsOer") as ByteArray
        val jIndex = args?.get("jIndex") as? Int ?: 0
        val digestSigner = args?.get("digestSigner") as? Boolean ?: false

        val startTime = if (includeTiming) System.nanoTime() else 0L
        var endTime = 0L
        var outputArray: ByteArray? = null
        try {
          outputArray = LocalSigning.sign(psid, tbsOer, jIndex, digestSigner)
          if (includeTiming) endTime = System.nanoTime()
        } catch (e: Exception) {
          if (includeTiming) endTime = System.nanoTime()
          Log.e("IssScmsPlugin", "Failure signing message: ${e.message}")
        }
        if (includeTiming) {
          val sdkDurationUs = (endTime - startTime) / 1_000L
          result.success(
            mapOf(
              "signedBytes" to outputArray,
              "sdkDurationUs" to sdkDurationUs
            )
          )
        } else {
          result.success(outputArray)
        }
      }else{
        if (includeTiming) {
          result.success(
            mapOf(
              "signedBytes" to null,
              "sdkDurationUs" to null
            )
          )
        } else {
          result.success(null)
        }
      }
      
    }else if(call.method == "getDeviceCerts"){
      val token = args?.get("token") as String
      val tokenType = if ((args?.get("tokenType") as? Int ?: 0) != 0) TokenType.DM_DASHBOARD else TokenType.APP
      val deviceId = args?.get("deviceId") as String
      scope.launch {
        try {
            LocalSigning.getDeviceCerts(token, tokenType, deviceId)
            Log.d("IssScmsPlugin", "Success in Downloading Certificates")
            withContext(Dispatchers.Main) {
                result.success(null)
            }
        } catch (e: Exception) {
            Log.e("IssScmsPlugin", "Failure in Downloading Certificates: ${e.message}", e)
            withContext(Dispatchers.Main) {
                result.error("GET_DEVICE_CERTS_FAILED", e.message, null)
            }
        }
      }
    }else if(call.method == "getState"){
      val state = LocalSigning.getState()
      result.success(state.name) // Returning names for Enums because order is not guaranteed.
    }else if(call.method == "getExpirationInfo"){
      try {
        if (LocalSigning.getState() != SigningAPIState.READY) {
          result.success(null)
        } else {
          val info = LocalSigning.getExpirationInfo()
          val expirationEpochMs = info.latestCertOnDeviceExpirationDate
            .toInstant(ZoneOffset.UTC)
            .toEpochMilli()
          result.success(
            mapOf(
              "latestIValueAvailable" to info.latestIValueAvailable,
              "latestCertOnDeviceExpirationEpochMs" to expirationEpochMs,
              "latestCertOnDeviceIValue" to info.latestCertOnDeviceIValue,
              "iRange" to info.iRange,
              "jMax" to info.jMax
            )
          )
        }
      } catch (e: Exception) {
        Log.e("IssScmsPlugin", "Failure getting expiration info: ${e.message}", e)
        result.error("GET_EXPIRATION_INFO_FAILED", e.message, null)
      }
    }else if(call.method == "resetLocalState"){
      try {
        if (LocalSigning.getState() != SigningAPIState.NEED_INIT) {
          LocalSigning.resetLocalStateForLogout()
        }
        result.success(null)
      } catch (e: Exception) {
        Log.e("IssScmsPlugin", "Failure resetting local SCMS state: ${e.message}", e)
        result.error("RESET_LOCAL_STATE_FAILED", e.message, null)
      }
    }else if(call.method == "topOffCerts"){
      val token = args?.get("token") as String
      val deviceId = args?.get("deviceId") as String
      val tokenType = if ((args?.get("tokenType") as? Int ?: 0) != 0) TokenType.DM_DASHBOARD else TokenType.APP
      scope.launch {
        try {
            LocalSigning.topOffCerts(token, tokenType, deviceId)
            Log.d("IssScmsPlugin", "Success in Topping Off Certificates")
            withContext(Dispatchers.Main) {
                result.success(null)
            }
        } catch (e: Exception) {
            Log.e("IssScmsPlugin", "Failure in Topping Off Certificates: ${e.message}", e)
            withContext(Dispatchers.Main) {
                result.error("TOP_OFF_CERTS_FAILED", e.message, null)
            }
        }
      }
    }
    else {
      result.notImplemented()
    }
  }

  override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    channel.setMethodCallHandler(null)
    scope.cancel()
  }
}
