import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

const List<int> _pngSignature = <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
];

({int width, int height}) _readPngDimensions(File file) {
  final bytes = file.readAsBytesSync();
  expect(bytes.length, greaterThanOrEqualTo(24),
      reason: '${file.path} too small');
  expect(
    bytes.sublist(0, 8),
    equals(_pngSignature),
    reason: '${file.path} missing PNG signature',
  );
  final data = ByteData.sublistView(bytes);
  return (
    width: data.getUint32(16, Endian.big),
    height: data.getUint32(20, Endian.big),
  );
}

void main() {
  group('v2.3 Android Manifest Privacy & Native Channel Contracts', () {
    test(
        'AndroidManifest declares RECORD_AUDIO, MODIFY_AUDIO_SETTINGS, VIBRATE, allowBackup=false, and never declares INTERNET',
        () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('android.permission.RECORD_AUDIO'));
      expect(manifest, contains('android.permission.MODIFY_AUDIO_SETTINGS'));
      expect(manifest, contains('android.permission.VIBRATE'));
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, isNot(contains('android.permission.INTERNET')));
      expect(
        manifest,
        isNot(contains('android.permission.ACCESS_NETWORK_STATE')),
      );

      // Debug & profile manifests carry dev-only INTERNET for Dart VM Service /
      // hot reload over localhost without leaking INTERNET into release builds.
      for (final variant in ['debug', 'profile']) {
        final variantManifest =
            File('android/app/src/$variant/AndroidManifest.xml');
        expect(variantManifest.existsSync(), isTrue,
            reason: '$variant manifest needed for Flutter VM service');
        expect(
          variantManifest.readAsStringSync(),
          contains('android.permission.INTERNET'),
        );
      }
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
      expect(kt, contains('override fun onResume()'));
      expect(kt, contains('override fun onPause()'));
      expect(kt, contains('override fun onDestroy()'));
    });

    test(
        'MainActivity registers ghostbuster/audio for call routing and ring vibration',
        () {
      final kt = File(
        'android/app/src/main/kotlin/com/ghostbuster/app/MainActivity.kt',
      ).readAsStringSync();
      expect(kt, contains('ghostbuster/audio'));
      expect(kt, contains('setCallAudioRoute'));
      expect(kt, contains('startRingVibration'));
      expect(kt, contains('stopRingVibration'));
      expect(kt, contains('MODE_IN_COMMUNICATION'));
      expect(kt, contains('MODE_NORMAL'));
      expect(kt, contains('setCommunicationDevice'));
      expect(kt, contains('VibrationEffect.createWaveform'));
      final onPauseSection = kt
          .split('override fun onPause()')
          .last
          .split('override fun onStop()')
          .first;
      expect(onPauseSection, contains('stopRingVibration()'));
      final onStopSection = kt
          .split('override fun onStop()')
          .last
          .split('override fun onDestroy()')
          .first;
      expect(onStopSection, contains('stopRingVibration()'));
      final onDestroySection = kt.split('override fun onDestroy()').last;
      expect(onDestroySection, contains('stopRingVibration()'));
      expect(onDestroySection, contains('applyCallAudioRoute("normal")'));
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
      expect(swift, contains('applicationDidBecomeActive'));
    });
  });

  group('v2.3 Branding, Adaptive Icon, Dark Splash & Version', () {
    test('legacy mipmap ic_launcher PNGs exist with exact dimensions', () {
      const expectedSizes = <String, int>{
        'mdpi': 48,
        'hdpi': 72,
        'xhdpi': 96,
        'xxhdpi': 144,
        'xxxhdpi': 192,
      };
      for (final entry in expectedSizes.entries) {
        final file = File(
          'android/app/src/main/res/mipmap-${entry.key}/ic_launcher.png',
        );
        expect(file.existsSync(), isTrue, reason: '${file.path} missing');
        final dims = _readPngDimensions(file);
        expect(dims.width, entry.value, reason: '${file.path} width');
        expect(dims.height, entry.value, reason: '${file.path} height');
      }
    });

    test(
        'adaptive foreground ic_launcher_foreground PNGs exist with exact dimensions',
        () {
      const expectedSizes = <String, int>{
        'mdpi': 108,
        'hdpi': 162,
        'xhdpi': 216,
        'xxhdpi': 324,
        'xxxhdpi': 432,
      };
      for (final entry in expectedSizes.entries) {
        final file = File(
          'android/app/src/main/res/mipmap-${entry.key}/ic_launcher_foreground.png',
        );
        expect(file.existsSync(), isTrue, reason: '${file.path} missing');
        final dims = _readPngDimensions(file);
        expect(dims.width, entry.value, reason: '${file.path} width');
        expect(dims.height, entry.value, reason: '${file.path} height');
      }
    });

    test('adaptive icon XML and #0B0D12 background color are configured', () {
      final adaptiveXml = File(
        'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml',
      );
      expect(adaptiveXml.existsSync(), isTrue);
      final adaptiveContent = adaptiveXml.readAsStringSync();
      expect(adaptiveContent, contains('@color/ic_launcher_background'));
      expect(adaptiveContent, contains('@mipmap/ic_launcher_foreground'));

      final bgColorXml = File(
        'android/app/src/main/res/values/ic_launcher_background.xml',
      );
      expect(bgColorXml.existsSync(), isTrue);
      final bgColorContent = bgColorXml.readAsStringSync();
      expect(bgColorContent, contains('ic_launcher_background'));
      expect(bgColorContent, contains('#0B0D12'));
    });

    test('dark launch splash and styles are configured without white flash',
        () {
      for (final path in <String>[
        'android/app/src/main/res/drawable/launch_background.xml',
        'android/app/src/main/res/drawable-v21/launch_background.xml',
      ]) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: '$path missing');
        final xml = file.readAsStringSync();
        expect(xml, contains('@color/ic_launcher_background'));
        expect(xml, contains('@drawable/launch_mascot'));
        expect(xml, isNot(contains('@android:color/white')));
      }

      final launchMascot = File(
        'android/app/src/main/res/drawable-nodpi/launch_mascot.png',
      );
      expect(launchMascot.existsSync(), isTrue);
      final dims = _readPngDimensions(launchMascot);
      expect(dims.width, 288);
      expect(dims.height, 288);

      for (final stylePath in <String>[
        'android/app/src/main/res/values/styles.xml',
        'android/app/src/main/res/values-night/styles.xml',
      ]) {
        final styleXml = File(stylePath).readAsStringSync();
        expect(styleXml, contains('Theme.Black.NoTitleBar'));
        expect(styleXml, contains('@drawable/launch_background'));
      }
    });

    test('pubspec.yaml declares version 2.3.0+1', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('version: 2.3.0+1'));
    });
  });

  group('v2.3 Signed Android Release, R8, Hygiene & Workflow', () {
    test(
        'android/app/build.gradle configures release signing, strict mode, R8, and AGP 9 Kotlin',
        () {
      final buildGradle = File('android/app/build.gradle').readAsStringSync();
      expect(buildGradle, contains('key.properties'));
      expect(buildGradle, contains('GHOSTBUSTER_KEYSTORE_PATH'));
      expect(buildGradle, contains('GHOSTBUSTER_KEYSTORE_PASSWORD'));
      expect(buildGradle, contains('GHOSTBUSTER_KEY_ALIAS'));
      expect(buildGradle, contains('GHOSTBUSTER_KEY_PASSWORD'));
      expect(buildGradle, contains('GHOSTBUSTER_REQUIRE_RELEASE_SIGNING'));
      expect(buildGradle, contains('signingConfigs'));
      expect(buildGradle, contains('release {'));
      expect(buildGradle, contains('minifyEnabled true'));
      expect(buildGradle, contains('shrinkResources true'));
      expect(buildGradle, contains('proguard-rules.pro'));
      expect(buildGradle, contains('kotlin {'));
      expect(buildGradle, contains('compilerOptions'));
      expect(buildGradle, isNot(contains('kotlin-android')));
    });

    test('android/app/proguard-rules.pro exists and keeps GhostBuster classes',
        () {
      final proguard = File('android/app/proguard-rules.pro');
      expect(proguard.existsSync(), isTrue);
      final content = proguard.readAsStringSync();
      expect(content, contains('com.ghostbuster.app.**'));
      expect(content, contains('io.flutter.embedding.**'));
      expect(content, contains('io.flutter.plugin.**'));
      expect(content, contains('xyz.luan.audioplayers.**'));
      expect(content, contains('com.llfbandit.record.**'));
    });

    test('.gitignore and check_repo_hygiene.py forbid key.properties', () {
      final gitignore = File('../.gitignore').readAsStringSync();
      expect(gitignore, contains('**/android/key.properties'));

      final hygiene =
          File('../.github/scripts/check_repo_hygiene.py').readAsStringSync();
      expect(hygiene, contains(r'key\.properties'));
    });

    test(
        'android-release workflow pins toolchain, least privilege, and cleanup',
        () {
      final workflow = File('../.github/workflows/android-release.yml');
      expect(workflow.existsSync(), isTrue);
      final content = workflow.readAsStringSync();
      expect(content, contains('FLUTTER_VERSION: 3.47.7'));
      expect(content, contains('contents: read'));
      expect(content, contains('contents: write'));
      expect(content, contains('needs: verify'));
      expect(content, contains('GHOSTBUSTER_REQUIRE_RELEASE_SIGNING'));
      expect(content, contains('if: always()'));
      expect(content, contains('ghostbuster-release.jks'));
      expect(content, contains('SHA256SUMS.txt'));

      final releaseJob = content.split('release-android:').last;
      expect(releaseJob, matches(RegExp(r'uses:\s*actions/checkout@v\d+')));
      expect(releaseJob, contains('GH_REPO:'));
      expect(releaseJob, contains('--repo'));
    });

    test(
        'CI workflow keeps required ruleset job names, parallel android-build, Gradle cache, and fast_test runner',
        () {
      expect(File('tool/fast_test.dart').existsSync(), isTrue);

      final gradleProps = File('android/gradle.properties').readAsStringSync();
      expect(gradleProps, contains('org.gradle.caching=true'));
      expect(gradleProps, contains('org.gradle.parallel=true'));

      final ci = File('../.github/workflows/flutter-ci.yml').readAsStringSync();
      expect(ci, contains('name: Flutter format, analyze, test'));
      expect(ci, contains('name: Android debug build'));
      expect(ci, contains('name: Python backend-tools check'));
      expect(ci, contains('name: Repo hygiene & docs check'));
      expect(ci, contains('dart tool/fast_test.dart'));
      expect(ci, contains('flutter analyze --no-pub'));
      expect(ci, contains('flutter build apk --debug --no-pub'));
      expect(ci, isNot(contains('needs: flutter-verify')));
    });
  });
}
