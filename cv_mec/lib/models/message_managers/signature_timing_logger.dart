import 'package:cv_mec/models/msg_types.dart';

enum SignatureTimingOperation {
  sign('SIGN'),
  verify('VERIFY');

  final String label;
  const SignatureTimingOperation(this.label);
}

class SignatureTimingLogger {
  static const String csvHeader =
      'operation,message_type,status,timestamp_ms,total_duration_ms,sdk_duration_ms,app_overhead_ms,payload_bytes\n';

  final bool enabled;

  const SignatureTimingLogger({this.enabled = false});

  static String fileNameForTime(DateTime logTime) =>
      'SIGNATURE_TIMING_LOG_${logTime.millisecondsSinceEpoch}.csv';

  static String _formatMs(int durationUs) => (durationUs / 1000.0).toStringAsFixed(3);

  String? formatRecord({
    required SignatureTimingOperation operation,
    required MsgType messageType,
    required String status,
    required DateTime timestamp,
    required int totalDurationUs,
    int? sdkDurationUs,
    required int payloadBytes,
  }) {
    if (!enabled) {
      return null;
    }
    final String totalDurationMs = _formatMs(totalDurationUs);
    final String sdkDurationMsStr = sdkDurationUs == null ? '' : _formatMs(sdkDurationUs);
    final int? appOverheadUs = sdkDurationUs == null
        ? null
        : (totalDurationUs >= sdkDurationUs ? totalDurationUs - sdkDurationUs : 0);
    final String appOverheadMsStr = appOverheadUs == null ? '' : _formatMs(appOverheadUs);
    return '${operation.label},${messageType.name},$status,${timestamp.millisecondsSinceEpoch},$totalDurationMs,$sdkDurationMsStr,$appOverheadMsStr,$payloadBytes\n';
  }
}
