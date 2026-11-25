import 'dart:io';

import 'package:flow/api/storage/gtc/background_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('iOS declares the GTC background task and background fetch mode', () {
    final infoPlist = File('ios/Runner/Info.plist').readAsStringSync();

    expect(
      infoPlist,
      contains('<key>BGTaskSchedulerPermittedIdentifiers</key>'),
    );
    expect(infoPlist, contains('<string>$gtcBackgroundUniqueName</string>'));
    expect(infoPlist, contains('<key>UIBackgroundModes</key>'));
    expect(infoPlist, contains('<string>fetch</string>'));
  });

  test('iOS registers plugins in the Workmanager background engine', () {
    final appDelegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();

    expect(appDelegate, contains('import workmanager_apple'));
    expect(
      appDelegate,
      contains('WorkmanagerPlugin.setPluginRegistrantCallback'),
    );
    expect(
      appDelegate,
      contains('GeneratedPluginRegistrant.register(with: registry)'),
    );
  });

  test('the iOS target enables the Background Modes capability', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();

    expect(project, contains('com.apple.BackgroundModes'));
    expect(project, contains('enabled = 1;'));
  });
}
