import 'dart:async';
import 'dart:io';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:cv_mec/services/location_service.dart';
import 'package:ntp/ntp.dart';
import 'package:flutter_kronos_plus/flutter_kronos_plus.dart';

class Timing extends GetxController {
  static const Duration defaultKronosRefreshInterval = Duration(seconds: 5);
  static const Duration defaultSystemUpdateInterval = Duration(seconds: 1);

  Rx<DateTime> geoTime = DateTime.now().toUtc().obs;
  Rx<DateTime> ntpTime = DateTime.now().toUtc().obs;
  Rx<DateTime> kronosTime = DateTime.now().toUtc().obs;
  Rx<DateTime> systemTime = DateTime.now().toUtc().obs;
  Rx<Duration> ntpOffset = Duration.zero.obs;
  Rx<Duration> geoOffset = Duration.zero.obs;

  Timer? _systemTimer;
  Timer? _ntpTimer;
  Timer? _kronosTimer;
  late final LocationService _locationService;
  StreamSubscription<Position>? _positionStream;

  final Future<int?> Function() _fetchKronosTimeMs;
  final void Function() _triggerKronosSync;
  final bool _isMobile;
  final Duration _kronosRefreshInterval;
  final Duration _systemUpdateInterval;

  final Stopwatch _monotonicClock = Stopwatch()..start();
  DateTime? _kronosAnchorTime;
  Duration? _kronosAnchorElapsed;
  bool _kronosSyncInFlight = false;

  Timing({
    LocationService? locationService,
    Future<int?> Function()? fetchKronosTimeMs,
    void Function()? triggerKronosSync,
    bool? isMobile,
    Duration kronosRefreshInterval = defaultKronosRefreshInterval,
    Duration systemUpdateInterval = defaultSystemUpdateInterval,
  })  : _fetchKronosTimeMs = fetchKronosTimeMs ?? (() => FlutterKronosPlus.getCurrentTimeMs),
        _triggerKronosSync = triggerKronosSync ?? FlutterKronosPlus.sync,
        _isMobile = isMobile ?? (Platform.isAndroid || Platform.isIOS),
        _kronosRefreshInterval = kronosRefreshInterval,
        _systemUpdateInterval = systemUpdateInterval {
    _locationService = locationService ?? Get.find<LocationService>();
  }

  void getPermission() async {
    await Geolocator.requestPermission();
  }

  bool systemTimeUpdatesActive() {
    return _systemTimer?.isActive ?? false;
  }

  bool ntpUpdatesActive() {
    return _ntpTimer?.isActive ?? false;
  }

  bool kronosUpdatesActive() {
    return _kronosTimer?.isActive ?? false;
  }

  void iterateAllTimestamps() {
    DateTime currTime = DateTime.now().toUtc();
    _updateSystemTime(currTime);
    _updateNtpTime(currTime);
    _updateGeoTime(currTime);
    kronosTime.value = getKronosTime();
  }

  void _setNtpTimeOffset(DateTime currNtpTime, {bool update = false}) {
    DateTime currTime = DateTime.now().toUtc();
    ntpOffset.value = currNtpTime.toUtc().difference(currTime);
    // if currNtpTime behind, ntpOffset is negative
    if (update) {
      _updateNtpTime(currNtpTime);
    }
  }

  void _setGeospatialTimeOffset(DateTime currGeoTime, {bool update = false}) {
    DateTime currTime = DateTime.now().toUtc();
    geoOffset.value = currGeoTime.toUtc().difference(currTime);
    if (update) {
      _updateGeoTime(currGeoTime);
    }
  }

  void _updateSystemTime(DateTime currSystemTime) {
    systemTime.value = currSystemTime.toUtc();
  }

  void _updateNtpTime(DateTime currNtpTime) {
    ntpTime.value = currNtpTime.toUtc().add(ntpOffset.value);
  }

  void _updateGeoTime(DateTime currGeoTime) {
    geoTime.value = currGeoTime.toUtc().add(geoOffset.value);
  }

  DateTime getGeoTime() {
    return DateTime.now().toUtc().add(geoOffset.value);
  }

  /// Refreshes the Kronos time anchor over the platform channel without
  /// overlapping concurrent calls.
  Future<void> syncKronosAnchor() async {
    if (!_isMobile || _kronosSyncInFlight) {
      return;
    }
    _kronosSyncInFlight = true;
    try {
      final Duration elapsedBefore = _monotonicClock.elapsed;
      final int? currentTimeMs = await _fetchKronosTimeMs();
      final Duration elapsedAfter = _monotonicClock.elapsed;
      if (currentTimeMs != null) {
        final Duration midpoint = elapsedBefore + ((elapsedAfter - elapsedBefore) ~/ 2);
        _kronosAnchorTime = DateTime.fromMillisecondsSinceEpoch(currentTimeMs, isUtc: true);
        _kronosAnchorElapsed = midpoint;
        kronosTime.value = _kronosAnchorTime!;
      }
    } catch (_) {
      // Keep the existing anchor or fall back to UTC system clock until the next sync.
    } finally {
      _kronosSyncInFlight = false;
    }
  }

  /// Computes the current Kronos UTC time synchronously using the most recent
  /// Kronos anchor plus elapsed monotonic time, avoiding per-call platform
  /// channel traffic.
  DateTime getKronosTime() {
    final DateTime? anchorTime = _kronosAnchorTime;
    final Duration? anchorElapsed = _kronosAnchorElapsed;
    if (_isMobile && anchorTime != null && anchorElapsed != null) {
      return anchorTime.add(_monotonicClock.elapsed - anchorElapsed);
    }
    return DateTime.now().toUtc();
  }

  DateTime getNtpTime() {
    return DateTime.now().toUtc().add(ntpOffset.value);
  }

  DateTime getTime() {
    if (_isMobile) {
      return getKronosTime();
    } else {
      return DateTime.now().toUtc();
    }
  }

  void startLocationUpdates() {
    _positionStream?.cancel();
    _positionStream = _locationService.locationStream.listen((Position position) {
      _setGeospatialTimeOffset(position.timestamp, update: true);
    });
  }

  void stopLocationUpdates() {
    _positionStream?.cancel();
    _positionStream = null;
  }

  Future<void> handleNtpUpdate(Timer _) async {
    _setNtpTimeOffset(await NTP.now(lookUpAddress: "time.aws.com", port: 123, timeout: const Duration(seconds: 5)));
  }

  void startNtpTimeUpdates() {
    // cancel timer if it is already running. This prevents multiple timers from running at the same time.
    if (ntpUpdatesActive()) {
      _ntpTimer?.cancel();
    }
    _ntpTimer = Timer.periodic(const Duration(milliseconds: 5000), handleNtpUpdate);
  }

  void stopNtpTimeUpdates() {
    _ntpTimer?.cancel();
    _ntpTimer = null;
  }

  void handleSystemTimeUpdate(Timer _) {
    iterateAllTimestamps();
  }

  void startSystemTimeUpdates() {
    // cancel timer if it is already running. This prevents multiple timers from running at the same time.
    if (systemTimeUpdatesActive()) {
      _systemTimer?.cancel();
    }
    _systemTimer = Timer.periodic(_systemUpdateInterval, handleSystemTimeUpdate);
  }

  void stopSystemTimeUpdates() {
    _systemTimer?.cancel();
    _systemTimer = null;
  }

  void startKronosTimeUpdates() {
    if (!_isMobile) {
      return;
    }
    _kronosTimer?.cancel();
    _triggerKronosSync();
    syncKronosAnchor();
    _kronosTimer = Timer.periodic(_kronosRefreshInterval, (_) {
      syncKronosAnchor();
    });
  }

  void stopKronosTimeUpdates() {
    _kronosTimer?.cancel();
    _kronosTimer = null;
  }

  void startAllUpdates() {
    startLocationUpdates();
    // startNtpTimeUpdates(); // ntpTimeUpdates are disabled because NTP package crashes the entire application if it cannot find the source server.
    startSystemTimeUpdates();
    startKronosTimeUpdates();
  }

  void stopAllUpdates() {
    stopLocationUpdates();
    // stopNtpTimeUpdates();
    stopSystemTimeUpdates();
    stopKronosTimeUpdates();
  }

  @override
  void onClose() {
    stopAllUpdates();
    super.onClose();
  }
}
