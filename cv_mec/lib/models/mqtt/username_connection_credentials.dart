
import 'connection_credentials.dart';
class UsernameConnectionCredentials extends ConnectionCredentials {
  final String username;
  final String password;

  UsernameConnectionCredentials(this.username, this.password) : super(null);
  UsernameConnectionCredentials.withDeviceId(String deviceId, this.username, this.password) : super(deviceId);
}