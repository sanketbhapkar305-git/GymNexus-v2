// App lock: PIN (sha256 hash in prefs) + optional biometrics via local_auth.
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:local_auth/local_auth.dart';

String hashPin(String pin) => sha256.convert(utf8.encode('gymnexus:$pin')).toString();

class AppLockService {
  static final _auth = LocalAuthentication();

  static Future<bool> biometricsAvailable() async {
    try {
      return await _auth.isDeviceSupported() && await _auth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(localizedReason: 'Unlock GymNexus', persistAcrossBackgrounding: true);
    } catch (_) {
      return false;
    }
  }
}
