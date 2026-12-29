import 'dart:async';

import 'package:cv_mec/models/augmented_position.dart';
import 'package:cv_mec/services/location_service.dart';
import 'package:cv_mec/services/timing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _FakeLocationService extends GetxService implements LocationService {
  final StreamController<AugmentedPosition> _controller = StreamController<AugmentedPosition>.broadcast();

  @override
  Stream<AugmentedPosition> get locationStream => _controller.stream;

  void dispose() {
    _controller.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeLocationService fakeLocationService;

  setUp(() {
    fakeLocationService = _FakeLocationService();
  });

  tearDown(() {
    fakeLocationService.dispose();
  });

  group('Timing service Kronos anchoring', () {
    test('getTime() computes Kronos time synchronously without invoking platform channel', () async {
      int fetchCount = 0;
      final DateTime anchoredKronos = DateTime.utc(2026, 12, 29, 18, 0, 0);

      final timing = Timing(
        locationService: fakeLocationService,
        isMobile: true,
        triggerKronosSync: () {},
        fetchKronosTimeMs: () async {
          fetchCount++;
          return anchoredKronos.millisecondsSinceEpoch;
        },
      );

      await timing.syncKronosAnchor();
      expect(fetchCount, equals(1));

      // Calling getTime() repeatedly must not trigger any additional platform channel calls.
      final DateTime t1 = timing.getTime();
      await Future<void>.delayed(const Duration(milliseconds: 25));
      final DateTime t2 = timing.getTime();

      expect(fetchCount, equals(1));
      expect(t1.isUtc, isTrue);
      expect(t2.isAfter(t1), isTrue);
      expect(t1.difference(anchoredKronos).inMilliseconds.abs(), lessThan(50));
      expect(t2.difference(t1).inMilliseconds, greaterThanOrEqualTo(15));

      timing.stopAllUpdates();
    });

    test('startKronosTimeUpdates triggers sync once and refreshes periodically, not on iterateAllTimestamps', () async {
      int syncCount = 0;
      int fetchCount = 0;
      int kronosMs = DateTime.utc(2026, 12, 29, 18, 0, 0).millisecondsSinceEpoch;

      final timing = Timing(
        locationService: fakeLocationService,
        isMobile: true,
        kronosRefreshInterval: const Duration(milliseconds: 60),
        systemUpdateInterval: const Duration(milliseconds: 20),
        triggerKronosSync: () => syncCount++,
        fetchKronosTimeMs: () async {
          fetchCount++;
          return kronosMs;
        },
      );

      timing.startAllUpdates();
      expect(syncCount, equals(1));
      expect(timing.kronosUpdatesActive(), isTrue);
      expect(timing.systemTimeUpdatesActive(), isTrue);

      // Even if iterateAllTimestamps is called many times, it must NOT call Kronos channel.
      for (int i = 0; i < 50; i++) {
        timing.iterateAllTimestamps();
      }
      expect(fetchCount, equals(1));

      // Wait for at least one periodic refresh.
      kronosMs += 5000;
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(fetchCount, greaterThanOrEqualTo(2));

      timing.stopAllUpdates();
      expect(timing.kronosUpdatesActive(), isFalse);
      expect(timing.systemTimeUpdatesActive(), isFalse);

      final int countAfterStop = fetchCount;
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(fetchCount, equals(countAfterStop));
    });

    test('prevents overlapping Kronos channel calls when a sync is in flight', () async {
      int fetchCount = 0;
      final completer = Completer<int?>();

      final timing = Timing(
        locationService: fakeLocationService,
        isMobile: true,
        triggerKronosSync: () {},
        fetchKronosTimeMs: () {
          fetchCount++;
          return completer.future;
        },
      );

      final first = timing.syncKronosAnchor();
      final second = timing.syncKronosAnchor();
      expect(fetchCount, equals(1));

      completer.complete(DateTime.utc(2026, 12, 29, 18, 0, 0).millisecondsSinceEpoch);
      await Future.wait([first, second]);
      expect(fetchCount, equals(1));
    });

    test('handles null or throwing Kronos fetch gracefully', () async {
      final timing = Timing(
        locationService: fakeLocationService,
        isMobile: true,
        triggerKronosSync: () {},
        fetchKronosTimeMs: () async => null,
      );

      await timing.syncKronosAnchor();
      final DateTime fallback = timing.getTime();
      expect(fallback.difference(DateTime.now().toUtc()).inSeconds.abs(), lessThan(2));
    });
  });
}
