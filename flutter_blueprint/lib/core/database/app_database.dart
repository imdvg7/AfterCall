import 'package:drift/drift.dart';

import 'database_connection.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    AutomationSettingsCache,
    MessageAssets,
    BlocklistEntries,
    ContactDispatchLog,
    DispatchHistoryLog,
    DailySmsCounter,
    DebounceLocks,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? openAppConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          // Version 1 is the initial schema; incremental migrations attach here.
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON;');
          await customStatement('PRAGMA journal_mode = WAL;');
          await customStatement('PRAGMA busy_timeout = 5000;');
        },
      );

  // ---------------------------------------------------------------------------
  // Settings Cache
  // ---------------------------------------------------------------------------
  Future<AutomationSettingsCacheData?> getSettings() {
    return (select(automationSettingsCache)..where((t) => t.id.equals(1)))
        .getSingleOrNull();
  }

  Stream<AutomationSettingsCacheData?> watchSettings() {
    return (select(automationSettingsCache)..where((t) => t.id.equals(1)))
        .watchSingleOrNull();
  }

  Future<void> upsertSettings(AutomationSettingsCacheCompanion entry) {
    return into(automationSettingsCache).insertOnConflictUpdate(entry);
  }

  // ---------------------------------------------------------------------------
  // Active Assets
  // ---------------------------------------------------------------------------
  Future<List<MessageAsset>> getActiveAssets() {
    return (select(messageAssets)
          ..where((t) => t.isActive.equals(true))
          ..orderBy([
            (t) => OrderingTerm.asc(t.type),
            (t) => OrderingTerm.asc(t.sortOrder),
          ]))
        .get();
  }

  Stream<List<MessageAsset>> watchAllAssets() {
    return (select(messageAssets)
          ..orderBy([
            (t) => OrderingTerm.asc(t.type),
            (t) => OrderingTerm.asc(t.sortOrder),
          ]))
        .watch();
  }

  // ---------------------------------------------------------------------------
  // Blocklist
  // ---------------------------------------------------------------------------
  Future<bool> isBlocked(String phoneE164) async {
    final row = await (select(blocklistEntries)
          ..where((t) => t.phoneE164.equals(phoneE164)))
        .getSingleOrNull();
    return row != null;
  }

  // ---------------------------------------------------------------------------
  // Core Cooldown Ledger (contact_dispatch_log)
  // ---------------------------------------------------------------------------
  Future<ContactDispatchRecord?> getDispatchRecord(String phoneE164) {
    return (select(contactDispatchLog)
          ..where((t) => t.phoneE164.equals(phoneE164)))
        .getSingleOrNull();
  }

  Future<void> recordSuccessfulDispatch({
    required String phoneE164,
    required int sentAtMs,
    required List<String> channelsSent,
  }) async {
    await transaction(() async {
      final existing = await getDispatchRecord(phoneE164);
      final channelCsv = channelsSent.join(',');
      if (existing == null) {
        await into(contactDispatchLog).insert(
          ContactDispatchLogCompanion.insert(
            phoneE164: phoneE164,
            lastSentAt: sentAtMs,
            lastChannelsSent: channelCsv,
            totalSentCount: const Value(1),
          ),
        );
      } else {
        await (update(contactDispatchLog)
              ..where((t) => t.phoneE164.equals(phoneE164)))
            .write(
          ContactDispatchLogCompanion(
            lastSentAt: Value(sentAtMs),
            lastChannelsSent: Value(channelCsv),
            totalSentCount: Value(existing.totalSentCount + 1),
          ),
        );
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Daily SMS Safety Counter
  // ---------------------------------------------------------------------------
  Future<int> getDailySmsCount(String dateKey) async {
    final row = await (select(dailySmsCounter)
          ..where((t) => t.dateKey.equals(dateKey)))
        .getSingleOrNull();
    return row?.sentCount ?? 0;
  }

  Future<int> incrementDailySmsCount({
    required String dateKey,
    required int nowMs,
  }) async {
    return transaction(() async {
      final current = await getDailySmsCount(dateKey);
      final next = current + 1;
      await into(dailySmsCounter).insertOnConflictUpdate(
        DailySmsCounterCompanion(
          dateKey: Value(dateKey),
          sentCount: Value(next),
          updatedAtMs: Value(nowMs),
        ),
      );
      return next;
    });
  }

  // ---------------------------------------------------------------------------
  // Idempotency / 30s Debounce Lock
  // ---------------------------------------------------------------------------
  Future<bool> acquireDebounceLock({
    required String phoneE164,
    required int nowMs,
    required String callSignature,
    int windowMs = 30000,
  }) async {
    return transaction(() async {
      final existing = await (select(debounceLocks)
            ..where((t) => t.phoneE164.equals(phoneE164)))
          .getSingleOrNull();

      if (existing != null && (nowMs - existing.lastEventAtMs) < windowMs) {
        return false;
      }

      await into(debounceLocks).insertOnConflictUpdate(
        DebounceLocksCompanion(
          phoneE164: Value(phoneE164),
          lastEventAtMs: Value(nowMs),
          callSignature: Value(callSignature),
        ),
      );
      return true;
    });
  }

  // ---------------------------------------------------------------------------
  // Recent Activity Stream
  // ---------------------------------------------------------------------------
  Stream<List<DispatchHistoryLogData>> watchRecentHistory({int limit = 50}) {
    return (select(dispatchHistoryLog)
          ..orderBy([(t) => OrderingTerm.desc(t.occurredAtMs)])
          ..limit(limit))
        .watch();
  }

  /// Removes all user-scoped local records on account sign-out.
  Future<void> clearAllUserData() async {
    await transaction(() async {
      await delete(automationSettingsCache).go();
      await delete(messageAssets).go();
      await delete(blocklistEntries).go();
      await delete(contactDispatchLog).go();
      await delete(dispatchHistoryLog).go();
      await delete(dailySmsCounter).go();
      await delete(debounceLocks).go();
    });
  }
}
