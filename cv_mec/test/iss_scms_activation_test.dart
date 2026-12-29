import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:iss_scms/iss_scms.dart';
import 'package:iss_scms/iss_scms_platform_interface.dart';
import 'package:iss_scms/models/expiration_information.dart';
import 'package:iss_scms/models/signing_api_state.dart';
import 'package:iss_scms/models/token_type.dart';
import 'package:iss_scms/models/validate_status.dart';

class _FakeIssScmsPlatform extends IssScmsPlatform {
  SigningApiState state;
  ExpirationInformation? expirationInfo;
  bool resetSupported;
  Exception? getDeviceCertsError;
  Exception? topOffCertsError;

  final List<String> calls = [];
  Future<void> Function()? onInit;
  Future<void> Function(String token, TokenType type, String deviceId)? onGetDeviceCerts;
  Future<void> Function(String token, TokenType type, String deviceId)? onTopOffCerts;

  _FakeIssScmsPlatform({
    this.state = SigningApiState.NEED_INIT,
    this.expirationInfo,
    this.resetSupported = true,
  });

  @override
  Future<void> init() async {
    calls.add('init');
    if (onInit != null) {
      await onInit!();
    } else if (state == SigningApiState.NEED_INIT) {
      state = SigningApiState.NEED_CERTS;
    }
  }

  @override
  Future<SigningApiState> getState() async {
    calls.add('getState');
    return state;
  }

  @override
  Future<void> getDeviceCerts(String token, TokenType type, String deviceId) async {
    calls.add('getDeviceCerts');
    if (getDeviceCertsError != null) {
      throw getDeviceCertsError!;
    }
    if (onGetDeviceCerts != null) {
      await onGetDeviceCerts!(token, type, deviceId);
    } else {
      state = SigningApiState.READY;
    }
  }

  @override
  Future<void> topOffCerts(String token, TokenType tokenType, String deviceId) async {
    calls.add('topOffCerts');
    if (topOffCertsError != null) {
      throw topOffCertsError!;
    }
    if (onTopOffCerts != null) {
      await onTopOffCerts!(token, tokenType, deviceId);
    }
  }

  @override
  Future<ExpirationInformation?> getExpirationInfo() async {
    calls.add('getExpirationInfo');
    return expirationInfo;
  }

  @override
  Future<bool> resetLocalState() async {
    calls.add('resetLocalState');
    if (!resetSupported) {
      return false;
    }
    state = SigningApiState.NEED_INIT;
    expirationInfo = null;
    return true;
  }

  @override
  Future<List<int>?> sign(int psid, List<int> bytes, int? jIndex, bool? digestSigner) async => null;

  @override
  Future<ValidateStatus> validate(List<int> bytes, bool shouldValidate) async => ValidateStatus.VALID;
}

void main() {
  final DateTime now = DateTime.utc(2026, 12, 29, 12, 0, 0);
  late IssScmsPlatform originalPlatform;

  setUp(() {
    originalPlatform = IssScmsPlatform.instance;
  });

  tearDown(() {
    IssScmsPlatform.instance = originalPlatform;
  });

  ExpirationInformation expInfo(DateTime expiresAt) =>
      ExpirationInformation(100, expiresAt, 100, 10, 20);

  group('IssScms.activateScms', () {
    test('initializes and downloads certs from NEED_INIT', () async {
      final fake = _FakeIssScmsPlatform(state: SigningApiState.NEED_INIT);
      fake.onGetDeviceCerts = (_, __, ___) async {
        fake.state = SigningApiState.READY;
        fake.expirationInfo = expInfo(now.add(const Duration(days: 7)));
      };
      IssScmsPlatform.instance = fake;

      final scms = IssScms(isMobile: true, autoInit: false);
      final ok = await scms.activateScms('valid-token', 'obu', clock: () => now);

      expect(ok, isTrue);
      expect(fake.calls, containsAllInOrder(['getState', 'init', 'getState', 'getDeviceCerts']));
      expect(fake.calls, isNot(contains('topOffCerts')));
      expect(fake.calls, isNot(contains('resetLocalState')));
    });

    test('fails fast when token is empty and certs are needed', () async {
      final fake = _FakeIssScmsPlatform(state: SigningApiState.NEED_CERTS);
      IssScmsPlatform.instance = fake;

      final scms = IssScms(isMobile: true, autoInit: false);
      final ok = await scms.activateScms('', 'obu', clock: () => now);

      expect(ok, isFalse);
      expect(fake.calls, isNot(contains('getDeviceCerts')));
    });

    test('fails fast when getDeviceCerts throws', () async {
      final fake = _FakeIssScmsPlatform(state: SigningApiState.NEED_CERTS)
        ..getDeviceCertsError = Exception('401 Unauthorized');
      IssScmsPlatform.instance = fake;

      final scms = IssScms(isMobile: true, autoInit: false);
      final ok = await scms.activateScms('bad-token', 'obu', clock: () => now);

      expect(ok, isFalse);
      expect(fake.calls, equals(['getState', 'getDeviceCerts']));
    });

    test('returns true immediately when READY with fresh certs', () async {
      final fake = _FakeIssScmsPlatform(
        state: SigningApiState.READY,
        expirationInfo: expInfo(now.add(const Duration(days: 5))),
      );
      IssScmsPlatform.instance = fake;

      final scms = IssScms(isMobile: true, autoInit: false);
      final ok = await scms.activateScms('valid-token', 'obu', clock: () => now);

      expect(ok, isTrue);
      expect(fake.calls, equals(['getState', 'getExpirationInfo']));
    });

    test('proactively tops off certs expiring within buffer and still succeeds if top-off fails', () async {
      final fake = _FakeIssScmsPlatform(
        state: SigningApiState.READY,
        expirationInfo: expInfo(now.add(const Duration(hours: 6))),
      )..topOffCertsError = Exception('network offline');
      IssScmsPlatform.instance = fake;

      final scms = IssScms(isMobile: true, autoInit: false);
      final ok = await scms.activateScms('valid-token', 'obu', clock: () => now);

      expect(ok, isTrue);
      expect(fake.calls, equals(['getState', 'getExpirationInfo', 'topOffCerts']));
    });

    test('tops off expired certs and succeeds without resetting when top-off refreshes expiration', () async {
      final fake = _FakeIssScmsPlatform(
        state: SigningApiState.READY,
        expirationInfo: expInfo(now.subtract(const Duration(hours: 2))),
      );
      fake.onTopOffCerts = (_, __, ___) async {
        fake.expirationInfo = expInfo(now.add(const Duration(days: 7)));
      };
      IssScmsPlatform.instance = fake;

      final scms = IssScms(isMobile: true, autoInit: false);
      final ok = await scms.activateScms('valid-token', 'obu', clock: () => now);

      expect(ok, isTrue);
      expect(fake.calls, contains('topOffCerts'));
      expect(fake.calls, isNot(contains('resetLocalState')));
      expect(fake.calls, isNot(contains('getDeviceCerts')));
    });

    test('resets local state and re-provisions when expired certs cannot be topped off (e.g. past iRange)', () async {
      final fake = _FakeIssScmsPlatform(
        state: SigningApiState.READY,
        expirationInfo: expInfo(now.subtract(const Duration(days: 30))),
      );
      // Simulate topOffCerts returning without updating expiration (out of iRange)
      fake.onTopOffCerts = (_, __, ___) async {};
      fake.onGetDeviceCerts = (_, __, ___) async {
        fake.state = SigningApiState.READY;
        fake.expirationInfo = expInfo(now.add(const Duration(days: 7)));
      };
      IssScmsPlatform.instance = fake;

      final scms = IssScms(isMobile: true, autoInit: false);
      final ok = await scms.activateScms('valid-token', 'obu', clock: () => now);

      expect(ok, isTrue);
      expect(
        fake.calls,
        containsAllInOrder(['getState', 'getExpirationInfo', 'topOffCerts', 'getExpirationInfo', 'resetLocalState', 'init', 'getDeviceCerts']),
      );
    });

    test('resets local state and re-provisions when topOffCerts throws on expired certs', () async {
      final fake = _FakeIssScmsPlatform(
        state: SigningApiState.READY,
        expirationInfo: expInfo(now.subtract(const Duration(days: 30))),
      )..topOffCertsError = Exception('enrollment expired');
      fake.onGetDeviceCerts = (_, __, ___) async {
        fake.state = SigningApiState.READY;
        fake.expirationInfo = expInfo(now.add(const Duration(days: 7)));
      };
      IssScmsPlatform.instance = fake;

      final scms = IssScms(isMobile: true, autoInit: false);
      final ok = await scms.activateScms('valid-token', 'obu', clock: () => now);

      expect(ok, isTrue);
      expect(fake.calls, containsAllInOrder(['topOffCerts', 'resetLocalState', 'init', 'getDeviceCerts']));
    });

    test('returns false when expired certs cannot be topped off and reset is unsupported', () async {
      final fake = _FakeIssScmsPlatform(
        state: SigningApiState.READY,
        expirationInfo: expInfo(now.subtract(const Duration(days: 30))),
        resetSupported: false,
      );
      IssScmsPlatform.instance = fake;

      final scms = IssScms(isMobile: true, autoInit: false);
      final ok = await scms.activateScms('valid-token', 'obu', clock: () => now);

      expect(ok, isFalse);
      expect(fake.calls, containsAllInOrder(['topOffCerts', 'resetLocalState']));
      expect(fake.calls, isNot(contains('getDeviceCerts')));
    });

    test('falls back to best-effort top-off when getExpirationInfo is unavailable', () async {
      final fake = _FakeIssScmsPlatform(
        state: SigningApiState.READY,
        expirationInfo: null,
      );
      IssScmsPlatform.instance = fake;

      final scms = IssScms(isMobile: true, autoInit: false);
      final ok = await scms.activateScms('valid-token', 'obu', clock: () => now);

      expect(ok, isTrue);
      expect(fake.calls, equals(['getState', 'getExpirationInfo', 'topOffCerts']));
    });

    test('awaits constructor autoInit before checking state', () async {
      final initCompleter = Completer<void>();
      final fake = _FakeIssScmsPlatform(state: SigningApiState.NEED_INIT);
      fake.onInit = () async {
        await initCompleter.future;
        fake.state = SigningApiState.READY;
        fake.expirationInfo = expInfo(now.add(const Duration(days: 7)));
      };
      IssScmsPlatform.instance = fake;

      final scms = IssScms(isMobile: true, autoInit: true);
      final activateFuture = scms.activateScms('valid-token', 'obu', clock: () => now);

      // getState should not have been called while constructor init is still running
      await Future<void>.delayed(Duration.zero);
      expect(fake.calls, equals(['init']));

      initCompleter.complete();
      final ok = await activateFuture;
      expect(ok, isTrue);
      expect(fake.calls, equals(['init', 'getState', 'getExpirationInfo']));
    });
  });
}
