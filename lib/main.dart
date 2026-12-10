import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:workmanager/workmanager.dart';
import 'app.dart';
import 'firebase_options.dart';
import 'services/notification_service.dart';
import 'services/fcm_service.dart';
import 'config/constants.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    return Future.value(true);
  });
}

Future<void> _initBackgroundServices() async {
  try {
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);
  } catch (_) {}
  try {
    await NotificationService().init();
  } catch (_) {}
  try {
    await FcmService().init();
  } catch (_) {}
  try {
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerPeriodicTask(
      "1",
      "checkSchedule",
      frequency: const Duration(minutes: 15),
    );
  } catch (_) {}
}

Future<void> _initDeferredServices() async {
  // Hive is not read to construct the first route, so do not hold up the
  // initial Flutter frame while its local store opens.
  try {
    await Hive.initFlutter();
    await Hive.openBox(AppConstants.settingsBox);
  } catch (_) {}

  await _initBackgroundServices();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase is required by the auth router, so it remains on the critical
  // startup path. Everything else is deferred until Flutter has painted.
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  runApp(
    const ProviderScope(
      child: RiseTomorrowApp(),
    ),
  );

  // Avoid competing with first layout, image decoding, and route construction.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_initDeferredServices());
  });
}
