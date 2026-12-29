import Flutter
import UIKit
import TrafficAuthSDK
// import Algorithms
// import TrafficAuthV2XClient

public class IssScmsPlugin: NSObject, FlutterPlugin {

  var localSigning: LocalSigning?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "iss_scms", binaryMessenger: registrar.messenger())
    let instance = IssScmsPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func getNameForValidateStatus(status: ValidateStatus) -> String {
    switch status {
      case .FAILURE:
        return "FAILURE"
      case .NOT_SIGNED:
        return "NOT_SIGNED"
      case .UNKNOWN_CERT:
        return "UNKNOWN_CERT"
      case .UNRECOGNIZED_ISSUER:
        return "UNRECOGNIZED_ISSUER"
      case .VALID:
        return "VALID"
    }
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
      case "getPlatformVersion":
        result("iOS " + UIDevice.current.systemVersion)
      case "init":
        localSigning = LocalSigning.init(scmsEnv: ScmsEnvironment.PREPRODUCTION)
        result(nil)
      case "validate":
        let args = call.arguments as? Dictionary<String, Any>
        let includeTiming = args?["includeTiming"] as? Bool ?? false
        if let signer = localSigning, let args = args {
          let message = args["message"] as! FlutterStandardTypedData
          let shouldValidate = args["shouldValidate"] as? Bool ?? true
          let startTime = includeTiming ? DispatchTime.now().uptimeNanoseconds : 0
          var status = ValidateStatus.FAILURE
          do {
            let (valid, _) = try signer.validate(message: message.data, shouldValidate: shouldValidate)
            status = valid
          } catch {
            status = ValidateStatus.FAILURE
          }
          if includeTiming {
            let sdkDurationUs = Int64((DispatchTime.now().uptimeNanoseconds - startTime) / 1_000)
            result([
              "status": getNameForValidateStatus(status: status),
              "sdkDurationUs": sdkDurationUs
            ])
          } else {
            result(getNameForValidateStatus(status: status))
          }
        } else {
          if includeTiming {
            result([
              "status": getNameForValidateStatus(status: ValidateStatus.FAILURE),
              "sdkDurationUs": NSNull()
            ])
          } else {
            result(getNameForValidateStatus(status: ValidateStatus.FAILURE))
          }
        }
      case "sign":
        let args = call.arguments as? Dictionary<String, Any>
        let includeTiming = args?["includeTiming"] as? Bool ?? false
        if let args = args, let signer = localSigning, signer.getState() == SigningAPIState.READY {
          let psid = args["psid"] as! Int
          let tbsOer = args["tbsOer"] as! FlutterStandardTypedData
          let jIndex = args["jIndex"] as? Int ?? 0
          let digestSigner = args["digestSigner"] as? Bool ?? false
          let startTime = includeTiming ? DispatchTime.now().uptimeNanoseconds : 0
          var outputArray: Any? = nil
          do {
            outputArray = try signer.sign(psid: psid, tbsOer: tbsOer.data, jIndex: jIndex, digestSigner: digestSigner)
          } catch {
            print("❌ Error signing message: \(error)")
            outputArray = nil
          }
          if includeTiming {
            let sdkDurationUs = Int64((DispatchTime.now().uptimeNanoseconds - startTime) / 1_000)
            result([
              "signedBytes": outputArray ?? NSNull(),
              "sdkDurationUs": sdkDurationUs
            ])
          } else {
            result(outputArray)
          }
        } else {
          if includeTiming {
            result([
              "signedBytes": NSNull(),
              "sdkDurationUs": NSNull()
            ])
          } else {
            result(nil)
          }
        }
      case "getDeviceCerts":
        if let args = call.arguments as? Dictionary<String, Any>{
          let token = args["token"] as? String ?? ""
          let deviceId = args["deviceId"] as? String ?? ""
          var tokenType = TokenType.APP

          if let signer = localSigning {
            if((args["tokenType"] as? Int ?? 0) != 0){
              tokenType = TokenType.DM_DASHBOARD
            }
            Task {
              do {
                  if(signer.getState() == SigningAPIState.READY){
                    DispatchQueue.main.async { result(nil) }
                  }else{
                    try await signer.getDeviceCerts(token: token, type: tokenType, deviceId: deviceId)
                    DispatchQueue.main.async { result(nil) }
                  }
              } catch {
                  print("❌ Error getting device certs: \(error)")
                  DispatchQueue.main.async {
                    result(FlutterError(code: "GET_DEVICE_CERTS_FAILED", message: "\(error)", details: nil))
                  }
              }
            }
          } else {
            result(FlutterError(code: "NOT_INITIALIZED", message: "SCMS LocalSigning is not initialized", details: nil))
          }
        }else{
          result(FlutterError(code: "INVALID_ARGS", message: "Missing arguments for getDeviceCerts", details: nil))
        }
        
      case "getState":
      if let signer = localSigning {
        result(signer.getState().rawValue)
      }else{
        result(SigningAPIState.NEED_INIT.rawValue)
      }
      case "topOffCerts":
        if let args = call.arguments as? Dictionary<String, Any>, let signer = localSigning {
          let token = args["token"] as? String ?? ""
          let deviceId = args["deviceId"] as? String ?? ""
          let tokenType: TokenType = (args["tokenType"] as? Int ?? 0) != 0 ? .DM_DASHBOARD : .APP
          Task {
            do {
              try await signer.topOffCerts(token: token, type: tokenType, deviceId: deviceId)
              DispatchQueue.main.async { result(nil) }
            } catch {
              print("❌ Error topping off certs: \(error)")
              DispatchQueue.main.async {
                result(FlutterError(code: "TOP_OFF_CERTS_FAILED", message: "\(error)", details: nil))
              }
            }
          }
        } else {
          result(FlutterError(code: "NOT_INITIALIZED", message: "SCMS LocalSigning is not initialized", details: nil))
        }
      default:
        result(FlutterMethodNotImplemented)
    }
  }
}
