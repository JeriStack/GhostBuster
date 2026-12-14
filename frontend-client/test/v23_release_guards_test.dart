import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('v2.3 Android Manifest Privacy & Native Channel Contracts', () {
    test('AndroidManifest declares RECORD_AUDIO and never declares INTERNET',
        () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('android.permission.RECORD_AUDIO'));
      expect(manifest, isNot(contains('android.permission.INTERNET')));
      expect(
        manifest,
        isNot(contains('android.permission.ACCESS_NETWORK_STATE')),
      );
    });

    test(
        'MainActivity registers ghostbuster/screen proximity control and EventChannel',
        () {
      final kt = File(
        'android/app/src/main/kotlin/com/ghostbuster/app/MainActivity.kt',
      ).readAsStringSync();
      expect(kt, contains('ghostbuster/screen'));
      expect(kt, contains('ghostbuster/proximity'));
      expect(kt, contains('setProximityMonitoringEnabled'));
      expect(kt, contains('Sensor.TYPE_PROXIMITY'));
      expect(kt, contains('BRIGHTNESS_OVERRIDE_NONE'));
      expect(kt, contains('override fun onPause()'));
      expect(kt, contains('override fun onDestroy()'));
    });

    test(
        'iOS AppDelegate registers ghostbuster/screen and ghostbuster/proximity',
        () {
      final swift = File('ios/Runner/AppDelegate.swift').readAsStringSync();
      expect(swift, contains('ghostbuster/screen'));
      expect(swift, contains('ghostbuster/proximity'));
      expect(swift, contains('setKeepScreenOn'));
      expect(swift, contains('setProximityMonitoringEnabled'));
      expect(swift, contains('isProximityMonitoringEnabled'));
      expect(swift, contains('isIdleTimerDisabled'));
    });
  });
}
