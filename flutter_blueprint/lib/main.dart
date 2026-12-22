import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'features/providers/app_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final container = ProviderContainer();

  // Initialize 100% offline local defaults & sync with Android background worker.
  // Wrapped so a first-launch platform channel or storage delay never crashes startup.
  try {
    await container.read(dispatchRepositoryProvider).ensureDefaultSettings();
  } catch (err, stack) {
    debugPrint('AfterCall startup settings init error: $err\n$stack');
  }

  try {
    await container.read(offlineSyncServiceProvider).pullPendingEventsFromNative();
    await container.read(offlineSyncServiceProvider).pushConfigToNative();
  } catch (err, stack) {
    debugPrint('AfterCall startup native sync error: $err\n$stack');
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const AfterCallApp(),
    ),
  );
}
