import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:iss_scms/models/expiration_information.dart';
import 'package:iss_scms/models/scms_timing_result.dart';
import 'package:iss_scms/models/signing_api_state.dart';
import 'package:iss_scms/models/token_type.dart';
import 'package:iss_scms/models/validate_status.dart';

import 'iss_scms_platform_interface.dart';

/// An implementation of [IssScmsPlatform] that uses method channels.
class MethodChannelIssScms extends IssScmsPlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel('iss_scms');

  @override
  Future<String?> getPlatformVersion() async {
    final version = await methodChannel.invokeMethod<String>('getPlatformVersion');
    return version;
  }

  @override
  Future<void> init() async {
    await methodChannel.invokeMethod<void>('init');
  }

  @override
  Future<List<int>?> sign(int psid, List<int> tbsOer, int? jIndex, bool? digestSigner) async {
    try {
      final Uint8List byteList = tbsOer is Uint8List ? tbsOer : Uint8List.fromList(tbsOer);
      final signed = await methodChannel.invokeMethod<List<int>?>(
        'sign',
        {
          'psid': psid,
          'tbsOer': byteList,
          'jIndex': jIndex,
          'digestSigner': digestSigner,
        },
      );
      return signed;
    } on Exception catch (e) {
      print(e);
      return null;
    }
  }

  @override
  Future<SignResult> signWithTiming(int psid, List<int> bytes, int? jIndex, bool? digestSigner) async {
    try {
      final Uint8List byteList = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
      final dynamic raw = await methodChannel.invokeMethod<dynamic>(
        'sign',
        {
          'psid': psid,
          'tbsOer': byteList,
          'jIndex': jIndex,
          'digestSigner': digestSigner,
          'includeTiming': true,
        },
      );
      if (raw is Map) {
        final dynamic rawBytes = raw['signedBytes'];
        final List<int>? signedBytes = rawBytes is Uint8List
            ? rawBytes
            : (rawBytes is List ? rawBytes.cast<int>() : null);
        final int? sdkDurationUs = (raw['sdkDurationUs'] as num?)?.toInt();
        return SignResult(signedBytes: signedBytes, sdkDurationUs: sdkDurationUs);
      }
      if (raw is Uint8List) {
        return SignResult(signedBytes: raw);
      }
      if (raw is List) {
        return SignResult(signedBytes: raw.cast<int>());
      }
      return const SignResult();
    } on Exception catch (e) {
      print(e);
      return const SignResult();
    }
  }

  @override
  Future<void> getDeviceCerts(String token, TokenType tokenType, String deviceId) async {
    await methodChannel.invokeMethod<void>(
      'getDeviceCerts',
      {'token': token, 'tokenType': tokenType.index, 'deviceId': deviceId},
    );
  }

  @override
  Future<SigningApiState> getState() async {
    try {
      String? signingApiState = await methodChannel.invokeMethod<String?>('getState');
      return enumFromString(signingApiState, SigningApiState.values, SigningApiState.NEED_CERTS);
    } catch (e) {
      print(e);
      return SigningApiState.NEED_INIT;
    }
  }

  @override
  Future<ValidateStatus> validate(List<int> bytes, bool shouldValidate) async {
    try {
      final Uint8List byteList = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
      String? valid = await methodChannel.invokeMethod<String?>(
        'validate',
        {'message': byteList, 'shouldValidate': shouldValidate},
      );
      return enumFromString(valid, ValidateStatus.values, ValidateStatus.FAILURE);
    } catch (e) {
      print(e);
      return ValidateStatus.FAILURE;
    }
  }

  @override
  Future<ValidateResult> validateWithTiming(List<int> bytes, bool shouldValidate) async {
    try {
      final Uint8List byteList = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
      final dynamic raw = await methodChannel.invokeMethod<dynamic>(
        'validate',
        {'message': byteList, 'shouldValidate': shouldValidate, 'includeTiming': true},
      );
      if (raw is Map) {
        final String? statusName = raw['status'] as String?;
        final int? sdkDurationUs = (raw['sdkDurationUs'] as num?)?.toInt();
        return ValidateResult(
          status: enumFromString(statusName, ValidateStatus.values, ValidateStatus.FAILURE),
          sdkDurationUs: sdkDurationUs,
        );
      }
      if (raw is String) {
        return ValidateResult(
          status: enumFromString(raw, ValidateStatus.values, ValidateStatus.FAILURE),
        );
      }
      return const ValidateResult(status: ValidateStatus.FAILURE);
    } catch (e) {
      print(e);
      return const ValidateResult(status: ValidateStatus.FAILURE);
    }
  }

  @override
  Future<ExpirationInformation?> getExpirationInfo() async {
    try {
      final Map<String, dynamic>? result =
          await methodChannel.invokeMapMethod<String, dynamic>('getExpirationInfo');
      if (result == null) {
        return null;
      }
      final int? expirationEpochMs = result['latestCertOnDeviceExpirationEpochMs'] as int?;
      return ExpirationInformation(
        result['latestIValueAvailable'] as int?,
        expirationEpochMs == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(expirationEpochMs, isUtc: true),
        result['latestCertOnDeviceIValue'] as int?,
        result['iRange'] as int?,
        result['jMax'] as int?,
      );
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<bool> resetLocalState() async {
    try {
      await methodChannel.invokeMethod<void>('resetLocalState');
      return true;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> topOffCerts(String token, TokenType tokenType, String deviceId) async {
    await methodChannel.invokeMethod<void>(
      'topOffCerts',
      {'token': token, 'tokenType': tokenType.index, 'deviceId': deviceId},
    );
  }

  T enumFromString<T extends Enum>(String? value, List<T> values, T def) {
    try {
      return values.firstWhere((e) => e.name == value);
    } catch (_) {
      return def; // return null if no match
    }
  }
}
