import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// The page the settings links open when there is no website to point at.
///
/// The links in the settings used to go to a hosted site that no longer exists
/// for this build, so rather than sending the user to a dead address they open
/// a page built from a file that ships inside the application. Nothing is
/// fetched, which also means the links work offline.
///
/// The file is written to the application's own directory each time rather than
/// once at startup, because the copy on disk can be removed while the
/// application is running and writing it keeps this working without an app
/// restart.
///
/// How the page is shown has to be decided per platform, because a file owned by
/// this application is not something every platform will hand to a browser:
///
/// * Windows, Linux and macOS open the file itself in the user's browser.
/// * Android shows it in the application's own web view, because the file lives
///   in the application's private storage and no other application may read it.
/// * iOS and the web are left out deliberately: neither can be given a file this
///   application wrote, and silently reporting success there would be worse than
///   doing nothing.
Future<void> openLocalHelloPage() async {
  final bytes = await rootBundle.load('assets/hello.html');
  final directory = await getApplicationDocumentsDirectory();
  final file = File('${directory.path}/hello.html');
  await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);

  if (kIsWeb || Platform.isIOS) {
    return;
  }

  final mode = Platform.isAndroid
      ? LaunchMode.inAppWebView
      : LaunchMode.externalApplication;

  await launchUrl(Uri.file(file.path), mode: mode);
}