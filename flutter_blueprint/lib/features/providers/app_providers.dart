import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/permissions/android_permission_service.dart';
import '../assets/data/local_image_compressor.dart';
import '../dispatch/data/drift_dispatch_repository.dart';
import '../dispatch/data/native_call_channel.dart';
import '../dispatch/data/offline_sync_service.dart';
import '../dispatch/domain/dispatch_decision_engine.dart';

/// Singleton offline Drift SQLite database provider.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Native Kotlin MethodChannel bridge provider.
final nativeCallChannelProvider = Provider<NativeCallChannel>((ref) {
  return NativeCallChannel();
});

/// Android 13–15 runtime permission helper provider.
final permissionServiceProvider = Provider<AndroidPermissionService>((ref) {
  return const AndroidPermissionService();
});

/// On-device <= 500 KB gallery image compressor.
final imageCompressorProvider = Provider<LocalImageCompressor>((ref) {
  return LocalImageCompressor();
});

/// Concrete offline DispatchStateRepository backed by Drift SQLite.
final dispatchRepositoryProvider = Provider<DriftDispatchStateRepository>((ref) {
  return DriftDispatchStateRepository(ref.watch(appDatabaseProvider));
});

/// Deterministic 7-step cooldown decision engine.
final dispatchDecisionEngineProvider = Provider<DispatchDecisionEngine>((ref) {
  return DispatchDecisionEngine(
    repository: ref.watch(dispatchRepositoryProvider),
  );
});

/// Keeps Drift SQLite mirrored into Android background worker storage.
final offlineSyncServiceProvider = Provider<OfflineSyncService>((ref) {
  return OfflineSyncService(
    db: ref.watch(appDatabaseProvider),
    nativeChannel: ref.watch(nativeCallChannelProvider),
  );
});

/// Live discovered dual-SIM slots on Android (powers independent SMS & WhatsApp pickers).
final activeSimsProvider = FutureProvider<List<DeviceSimInfo>>((ref) async {
  return ref.watch(nativeCallChannelProvider).getActiveSims();
});

/// True when the opt-in WhatsApp Auto-Send AccessibilityService is enabled on Android.
final whatsappAutoSendEnabledProvider = FutureProvider<bool>((ref) async {
  return ref.watch(nativeCallChannelProvider).isWhatsAppAutoSendEnabled();
});

/// Reactive settings stream powering Home, Rules & Settings, and Assets screens.
final settingsStreamProvider = StreamProvider<AutomationSettingsCacheData?>((ref) {
  return ref.watch(appDatabaseProvider).watchSettings();
});

/// Reactive message assets list stream.
final assetsStreamProvider = StreamProvider<List<MessageAsset>>((ref) {
  return ref.watch(appDatabaseProvider).watchAllAssets();
});

/// Reactive recent dispatch history stream (latest 50 call events).
final recentHistoryProvider = StreamProvider<List<DispatchHistoryLogData>>((ref) {
  return ref.watch(appDatabaseProvider).watchRecentHistory(limit: 50);
});

/// Reactive blocklist stream.
final blocklistStreamProvider = StreamProvider<List<BlocklistEntry>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.select(db.blocklistEntries).watch();
});

/// Today's local UTC SMS send counter.
final dailySmsCountProvider = FutureProvider<int>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final key = DispatchDecisionEngine.formatUtcDateKey(
    DateTime.now().toUtc().millisecondsSinceEpoch,
  );
  return db.getDailySmsCount(key);
});
