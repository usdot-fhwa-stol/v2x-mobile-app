import 'package:iss_scms/models/validate_status.dart';

class SignResult {
  final List<int>? signedBytes;
  final int? sdkDurationUs;

  const SignResult({this.signedBytes, this.sdkDurationUs});
}

class ValidateResult {
  final ValidateStatus status;
  final int? sdkDurationUs;

  const ValidateResult({required this.status, this.sdkDurationUs});
}
