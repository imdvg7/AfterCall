import 'dart:io';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../settings/data/dial_code_helper.dart';
import '../domain/dispatch_decision_engine.dart';
import 'native_call_channel.dart';

/// Synchronizes local Drift SQLite data with Android's private background worker store
/// and reconciles background call-event audit rows back into SQLite when the app opens.
/// Zero cloud server calls.
class OfflineSyncService {
  OfflineSyncService({
    required AppDatabase db,
    required NativeCallChannel nativeChannel,
    Uuid uuid = const Uuid(),
  })  : _db = db,
        _nativeChannel = nativeChannel,
        _uuid = uuid;

  final AppDatabase _db;
  final NativeCallChannel _nativeChannel;
  final Uuid _uuid;

  /// Mirrors current settings (including independent SMS & WhatsApp SIM selections),
  /// active assets (text + links + local compressed image path), and blocklist to Android.
  Future<void> pushConfigToNative() async {
    if (!Platform.isAndroid) return;

    final settings = await _db.getSettings();
    if (settings == null) return;

    final activeAssets = await _db.getActiveAssets();
    final blockedRows = await _db.select(_db.blocklistEntries).get();

    final textParts = <String>[];
    final linkParts = <String>[];
    String? primaryImageLocalPath;

    for (final asset in activeAssets) {
      switch (asset.type) {
        case 'text_card':
          final body = asset.textBody?.trim();
          if (body != null && body.isNotEmpty) {
            textParts.add(body);
          }
        case 'business_link':
          final url = asset.url?.trim();
          if (url != null && url.isNotEmpty) {
            linkParts.add(url);
          }
        case 'card_image':
          final path = asset.localFilePath?.trim();
          if (primaryImageLocalPath == null &&
              path != null &&
              path.isNotEmpty &&
              File(path).existsSync()) {
            primaryImageLocalPath = path;
          }
      }
    }

    final combinedBuffer = StringBuffer();
    if (textParts.isNotEmpty) {
      combinedBuffer.write(textParts.join('\n\n'));
    }
    if (linkParts.isNotEmpty) {
      if (combinedBuffer.isNotEmpty) combinedBuffer.write('\n\n');
      combinedBuffer.write(linkParts.join('\n'));
    }

    final payload = <String, Object?>{
      'masterEnabled': settings.masterEnabled,
      'triggerIncoming': settings.triggerIncoming,
      'triggerOutgoing': settings.triggerOutgoing,
      'triggerMissed': settings.triggerMissed,
      'whatsappEnabled': settings.whatsappEnabled,
      'smsEnabled': settings.smsEnabled,
      'repeatGapDays': settings.repeatGapDays,
      'sendOnceEver': settings.sendOnceEver,
      'dailySmsCap': settings.dailySmsCap,
      'skipSavedContacts': settings.skipSavedContacts,
      'defaultCountryIso': settings.defaultCountryIso,
      'defaultDialCode': dialCodeForIso(settings.defaultCountryIso),
      // Independent SIM / Line Selections
      'smsSimSlot': settings.smsSimSlot,
      'smsSimSubscriptionId': settings.smsSimSubscriptionId,
      'smsSenderNumber': settings.smsSenderNumber,
      'whatsappSimSlot': settings.whatsappSimSlot,
      'whatsappSenderNumber': settings.whatsappSenderNumber,
      'whatsappLocalPackage': settings.whatsappLocalPackage,
      // Active Offline Assets
      'combinedTextBody': combinedBuffer.toString(),
      'primaryImageLocalPath': primaryImageLocalPath ?? '',
      // Blocklist (E.164)
      'blocklist': blockedRows.map((e) => e.phoneE164).toList(growable: false),
    };

    await _nativeChannel.syncOfflineConfig(payload);
  }

  /// Drains background events recorded by `PostCallDispatchWorker` while Flutter was closed
  /// and inserts them atomically into Drift SQLite tables.
  Future<int> pullPendingEventsFromNative() async {
    if (!Platform.isAndroid) return 0;

    final pending = await _nativeChannel.consumePendingEvents();
    if (pending.isEmpty) return 0;

    var imported = 0;
    await _db.transaction(() async {
      for (final raw in pending) {
        final phoneE164 = (raw['phoneE164'] as String?) ?? 'UNKNOWN';
        final direction = (raw['callDirection'] as String?) ?? 'incoming';
        final status = (raw['status'] as String?) ?? 'SKIPPED_INVALID_NUMBER';
        final detail = raw['detailMessage'] as String?;
        final occurredAtMs =
            (raw['occurredAtMs'] as int?) ??
            DateTime.now().toUtc().millisecondsSinceEpoch;

        await _db.into(_db.dispatchHistoryLog).insert(
          DispatchHistoryLogCompanion.insert(
            id: _uuid.v4(),
            phoneE164: phoneE164,
            callDirection: direction,
            status: status,
            channelsAttempted: status == 'SENT'
                ? const Value('whatsapp,sms')
                : status == 'PARTIAL_SENT'
                    ? const Value('whatsapp')
                    : const Value(''),
            detailMessage: Value(detail),
            occurredAtMs: occurredAtMs,
            syncedToCloud: const Value(false),
          ),
        );

        if ((status == 'SENT' || status == 'PARTIAL_SENT') &&
            phoneE164 != 'UNKNOWN') {
          final channels = status == 'SENT' ? ['whatsapp', 'sms'] : ['whatsapp'];
          await _db.recordSuccessfulDispatch(
            phoneE164: phoneE164,
            sentAtMs: occurredAtMs,
            channelsSent: channels,
          );
          if (status == 'SENT') {
            final dateKey = DispatchDecisionEngine.formatUtcDateKey(occurredAtMs);
            await _db.incrementDailySmsCount(
              dateKey: dateKey,
              nowMs: occurredAtMs,
            );
          }
        }
        imported++;
      }
    });

    return imported;
  }

  /// Convenience wipe used when the user resets all local logs from Settings.
  Future<void> clearCooldownAndDailyStats() async {
    await _db.transaction(() async {
      await _db.delete(_db.contactDispatchLog).go();
      await _db.delete(_db.dispatchHistoryLog).go();
      await _db.delete(_db.dailySmsCounter).go();
      await _db.delete(_db.debounceLocks).go();
    });
    if (Platform.isAndroid) {
      await _nativeChannel.resetLocalCooldownCache();
    }
  }
}
