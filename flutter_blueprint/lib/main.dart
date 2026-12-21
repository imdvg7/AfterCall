import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'features/providers/app_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final container = ProviderContainer();

  // Initialize 100% offline local defaults & sync with Android background worker.
  await container.read(dispatchRepositoryProvider).ensureDefaultSettings();
  await container.read(offlineSyncServiceProvider).pullPendingEventsFromNative();
  await container.read(offlineSyncServiceProvider).pushConfigToNative();

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const AfterCallApp(),
    ),
  );
}
