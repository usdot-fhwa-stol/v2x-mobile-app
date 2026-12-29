library iss_scms;

import 'dart:async';
import 'dart:io';

import 'package:get/get.dart';
import 'package:iss_scms/iss_signing_api_service.dart';
import 'package:iss_scms/models/expiration_information.dart';
import 'package:iss_scms/models/scms_timing_result.dart';
import 'package:iss_scms/models/signing_api_state.dart';
import 'package:iss_scms/models/token_type.dart';
import 'package:iss_scms/models/validate_status.dart';
import 'package:logger/logger.dart';

import 'iss_scms_platform_interface.dart';

export 'package:iss_scms/models/scms_timing_result.dart';

class IssScms {
  static const Duration defaultTopOffBuffer = Duration(hours: 24);

  final Logger _logger = Logger();
  late IssSigningApiService apiService;
  final bool isMobile;
  Future<void>? _initFuture;

  IssScms({bool? isMobile, bool autoInit = true})
      : isMobile = isMobile ?? (Platform.isAndroid || Platform.isIOS) {
    if (autoInit) {
      _initFuture = init().catchError((Object e) {
        _logger.e('Initial SCMS init failed: $e');
      });
    }
  }

  // Helper method to perform all necessary checks to prepare SCMS for signing,
  // including topping off or re-provisioning certificates when expired.
  Future<bool> activateScms(
    String token,
    String deviceId, {
    DateTime Function()? clock,
    Duration topOffBuffer = defaultTopOffBuffer,
  }) async {
    final DateTime Function() nowProvider = clock ?? () => DateTime.now().toUtc();

    if (_initFuture != null) {
      try {
        await _initFuture;
      } catch (e) {
        _logger.e('Initial SCMS init failed: $e');
      }
    }

    SigningApiState state = await getState();

    if (state == SigningApiState.NEED_INIT) {
      try {
        await init();
      } catch (e) {
        _logger.e('Failed to initialize SCMS: $e');
        return false;
      }
      state = await getState();
    }

    if (state == SigningApiState.NEED_CERTS) {
      if (token.isEmpty) {
        _logger.e('Cannot download SCMS device certs: SCMS token is empty.');
        return false;
      }
      try {
        await getDeviceCerts(token, deviceId);
      } catch (e) {
        _logger.e('Failed to download SCMS device certs: $e');
        return false;
      }
      await waitUntilCertsDownloaded();
      state = await getState();
    }

    if (state == SigningApiState.READY) {
      return await _ensureValidCertificates(
        token,
        deviceId,
        nowProvider: nowProvider,
        topOffBuffer: topOffBuffer,
      );
    }

    return false;
  }

  Future<bool> _ensureValidCertificates(
    String token,
    String deviceId, {
    required DateTime Function() nowProvider,
    required Duration topOffBuffer,
  }) async {
    ExpirationInformation? info;
    try {
      info = await getExpirationInfo();
    } catch (e) {
      _logger.w('Unable to query SCMS expiration info: $e');
    }

    // Platform does not expose expiration info (e.g. iOS / Linux): best-effort top-off.
    if (info == null) {
      if (token.isNotEmpty) {
        try {
          await topOffCerts(token, deviceId);
        } catch (e) {
          _logger.w('Best-effort SCMS top-off failed: $e');
        }
      }
      return true;
    }

    final DateTime? expirationDate = info.latestCertOnDeviceExpirationDate?.toUtc();
    final DateTime now = nowProvider().toUtc();

    if (expirationDate != null && expirationDate.isAfter(now.add(topOffBuffer))) {
      return true;
    }

    // Certs are still valid right now, but expiring soon: top off on a best-effort basis.
    if (expirationDate != null && expirationDate.isAfter(now)) {
      if (token.isNotEmpty) {
        try {
          await topOffCerts(token, deviceId);
        } catch (e) {
          _logger.w('Proactive SCMS cert top-off failed (existing certs still valid until $expirationDate): $e');
        }
      }
      return true;
    }

    // Stored certificates are expired: attempt top-off first, then reset & re-provision if still expired.
    _logger.w('Stored SCMS certificates expired (latest expiration: $expirationDate, now: $now). Refreshing certificates.');
    if (token.isEmpty) {
      _logger.e('Cannot refresh expired SCMS certificates: SCMS token is empty.');
      return false;
    }

    try {
      await topOffCerts(token, deviceId);
    } catch (e) {
      _logger.w('SCMS top-off failed for expired certificates: $e');
    }

    ExpirationInformation? refreshedInfo;
    try {
      refreshedInfo = await getExpirationInfo();
    } catch (e) {
      _logger.w('Unable to query SCMS expiration info after top-off: $e');
    }
    final DateTime? refreshedExpiration = refreshedInfo?.latestCertOnDeviceExpirationDate?.toUtc();
    if (refreshedExpiration != null && refreshedExpiration.isAfter(nowProvider().toUtc())) {
      _logger.i('SCMS certificates topped off successfully (valid until $refreshedExpiration).');
      return true;
    }

    // Top-off did not yield valid certificates (e.g., past iRange). Reset local state and re-provision.
    _logger.w('SCMS certificates still expired after top-off. Resetting local SCMS state and re-provisioning.');
    final bool resetOk;
    try {
      resetOk = await resetLocalState();
    } catch (e) {
      _logger.e('Failed to reset local SCMS state: $e');
      return false;
    }
    if (!resetOk) {
      _logger.e('Local SCMS state reset is not supported on this platform.');
      return false;
    }

    try {
      await init();
      await getDeviceCerts(token, deviceId);
    } catch (e) {
      _logger.e('Failed to re-provision SCMS certificates after reset: $e');
      return false;
    }

    await waitUntilCertsDownloaded();
    if (await getState() != SigningApiState.READY) {
      return false;
    }

    try {
      final ExpirationInformation? newInfo = await getExpirationInfo();
      final DateTime? newExpiration = newInfo?.latestCertOnDeviceExpirationDate?.toUtc();
      if (newExpiration != null && !newExpiration.isAfter(nowProvider().toUtc())) {
        _logger.e('Re-provisioned SCMS certificates are not valid for current clock (expires: $newExpiration).');
        return false;
      }
    } catch (e) {
      _logger.w('Unable to verify re-provisioned SCMS expiration info: $e');
    }

    return true;
  }

  Future<void> waitUntilCertsDownloaded({
    Duration checkInterval = const Duration(milliseconds: 100),
    Duration timeout = const Duration(seconds: 50),
  }) async {
    final start = DateTime.now();
    while (DateTime.now().difference(start) < timeout) {
      SigningApiState state = await getState();
      if (state == SigningApiState.READY) {
        return; // Condition met, exit the function
      }
      await Future.delayed(checkInterval);
    }
  }

  // Message Definition Matches ISS Library
  Future<void> init() async {
    if (isMobile) {
      await IssScmsPlatform.instance.init();
    } else {
      apiService = Get.put(IssSigningApiService());
    }
  }

  void clearCache(int clearBeforeUnixTimeSeconds) {
    if (isMobile) {
      IssScmsPlatform.instance.clearCache(clearBeforeUnixTimeSeconds);
    } else {
      apiService.clearCache(clearBeforeUnixTimeSeconds); // For Linux users
    }
  }

  Future<ValidateStatus> validate(List<int> bytes) {
    if (isMobile) {
      return IssScmsPlatform.instance.validate(bytes, true);
    } else {
      return apiService.validate(bytes); // For Linux users
    }
  }

  Future<ValidateResult> validateWithTiming(List<int> bytes) async {
    if (isMobile) {
      return await IssScmsPlatform.instance.validateWithTiming(bytes, true);
    } else {
      final status = await apiService.validate(bytes); // For Linux users
      return ValidateResult(status: status);
    }
  }

  Future<void> getDeviceCerts(String token, String deviceId) async {
    if (isMobile) {
      await IssScmsPlatform.instance.getDeviceCerts(token, TokenType.DM_DASHBOARD, deviceId);
    } else {
      await apiService.getDeviceCerts(token, TokenType.DM_DASHBOARD, deviceId); // For Linux users
    }
  }

  Future<SigningApiState> getState() {
    if (isMobile) {
      return IssScmsPlatform.instance.getState();
    } else {
      return apiService.getState(); // For Linux users
    }
  }

  Future<List<int>?> sign(int psid, List<int> bytes) {
    if (isMobile) {
      return IssScmsPlatform.instance.sign(psid, bytes, null, null);
    } else {
      return apiService.sign(psid, bytes, null, null); // For Linux users
    }
  }

  Future<SignResult> signWithTiming(int psid, List<int> bytes) async {
    if (isMobile) {
      return await IssScmsPlatform.instance.signWithTiming(psid, bytes, null, null);
    } else {
      final signed = await apiService.sign(psid, bytes, null, null); // For Linux users
      return SignResult(signedBytes: signed);
    }
  }

  Future<ExpirationInformation?> getExpirationInfo() async {
    if (isMobile) {
      return await IssScmsPlatform.instance.getExpirationInfo();
    }
    return null;
  }

  Future<bool> resetLocalState() async {
    if (isMobile) {
      return await IssScmsPlatform.instance.resetLocalState();
    }
    return false;
  }

  Future<void> topOffCerts(String token, String deviceId) async {
    if (isMobile) {
      await IssScmsPlatform.instance.topOffCerts(token, TokenType.DM_DASHBOARD, deviceId);
    } else {
      await apiService.topOffCerts(token, TokenType.DM_DASHBOARD); // For Linux users
    }
  }
}
