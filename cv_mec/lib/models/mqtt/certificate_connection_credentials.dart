
import 'connection_credentials.dart';

class CertificateConnectionCredentials extends ConnectionCredentials {
  final String certificate;
  final String privateKey;
  final String? certificateAuthority;

  CertificateConnectionCredentials(this.certificate, this.privateKey, [this.certificateAuthority]) : super(null);
  CertificateConnectionCredentials.withDeviceId(String deviceId, this.certificate, this.privateKey, [this.certificateAuthority]) : super(deviceId);
}