import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/phone_normalizer.dart';
import '../../providers/app_providers.dart';

class ContactsScreen extends ConsumerWidget {
  const ContactsScreen({super.key});

  static const PhoneNormalizer _normalizer = PhoneNormalizer();

  Future<void> _toggleSkipSaved(
    WidgetRef ref,
    AutomationSettingsCacheData current,
    bool value,
  ) async {
    final db = ref.read(appDatabaseProvider);
    await db.upsertSettings(
      AutomationSettingsCacheCompanion(
        id: const Value(1),
        userId: Value(current.userId),
        masterEnabled: Value(current.masterEnabled),
        triggerIncoming: Value(current.triggerIncoming),
        triggerOutgoing: Value(current.triggerOutgoing),
        triggerMissed: Value(current.triggerMissed),
        whatsappEnabled: Value(current.whatsappEnabled),
        smsEnabled: Value(current.smsEnabled),
        useAndroidLocalWhatsappFallback: Value(current.useAndroidLocalWhatsappFallback),
        smsSimSlot: Value(current.smsSimSlot),
        smsSimSubscriptionId: Value(current.smsSimSubscriptionId),
        smsSenderNumber: Value(current.smsSenderNumber),
        whatsappSimSlot: Value(current.whatsappSimSlot),
        whatsappSenderNumber: Value(current.whatsappSenderNumber),
        whatsappPhoneNumberId: Value(current.whatsappPhoneNumberId),
        whatsappLocalPackage: Value(current.whatsappLocalPackage),
        repeatGapDays: Value(current.repeatGapDays),
        sendOnceEver: Value(current.sendOnceEver),
        dailySmsCap: Value(current.dailySmsCap),
        skipSavedContacts: Value(value),
        defaultCountryIso: Value(current.defaultCountryIso),
        updatedAtMs: Value(DateTime.now().toUtc().millisecondsSinceEpoch),
      ),
    );
    await ref.read(offlineSyncServiceProvider).pushConfigToNative();
  }

  Future<void> _addManualNumber(BuildContext context, WidgetRef ref, String defaultIso) async {
    final controller = TextEditingController();
    final labelCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('Block Phone Number'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone Number',
                  hintText: '+91 98765 43210',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: labelCtrl,
                decoration: const InputDecoration(labelText: 'Label (optional)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Block'),
            ),
          ],
        );
      },
    );

    final rawPhone = controller.text;
    final rawLabel = labelCtrl.text.trim();
    controller.dispose();
    labelCtrl.dispose();

    if (saved != true) return;
    final e164 = _normalizer.normalizeToE164(
      rawPhone,
      defaultCountryIso: defaultIso,
    );
    if (e164 == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid phone number.')),
        );
      }
      return;
    }

    final db = ref.read(appDatabaseProvider);
    await db.into(db.blocklistEntries).insertOnConflictUpdate(
      BlocklistEntriesCompanion.insert(
        phoneE164: e164,
        label: Value(rawLabel.isEmpty ? null : rawLabel),
        source: const Value('manual'),
        addedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
    );
    await ref.read(offlineSyncServiceProvider).pushConfigToNative();
  }

  Future<void> _importFromContacts(BuildContext context, WidgetRef ref, String defaultIso) async {
    final granted = await FlutterContacts.requestPermission(readonly: true);
    if (!granted) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Contacts permission denied.')),
        );
      }
      return;
    }

    final contact = await FlutterContacts.openExternalPick();
    if (contact == null || contact.phones.isEmpty) return;

    final raw = contact.phones.first.number;
    final e164 = _normalizer.normalizeToE164(raw, defaultCountryIso: defaultIso);
    if (e164 == null) return;

    final db = ref.read(appDatabaseProvider);
    await db.into(db.blocklistEntries).insertOnConflictUpdate(
      BlocklistEntriesCompanion.insert(
        phoneE164: e164,
        label: Value(contact.displayName.isEmpty ? null : contact.displayName),
        source: const Value('contacts'),
        addedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
    );
    await ref.read(offlineSyncServiceProvider).pushConfigToNative();
  }

  Future<void> _removeBlocked(WidgetRef ref, String phoneE164) async {
    final db = ref.read(appDatabaseProvider);
    await (db.delete(db.blocklistEntries)..where((t) => t.phoneE164.equals(phoneE164))).go();
    await ref.read(offlineSyncServiceProvider).pushConfigToNative();
  }

  Future<void> _confirmResetLogs(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Reset Cooldown & Logs?'),
        content: const Text(
          'Clears local call history, repeat-gap cooldown records, and today’s SMS counter.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    await ref.read(offlineSyncServiceProvider).clearCooldownAndDailyStats();
    ref.invalidate(dailySmsCountProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(settingsStreamProvider);
    final blocklistAsync = ref.watch(blocklistStreamProvider);
    final settings = settingsAsync.valueOrNull;
    final defaultIso = settings?.defaultCountryIso ?? 'IN';

    return Scaffold(
      appBar: AppBar(title: const Text('Contacts & Privacy')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (settings != null)
            Card(
              child: SwitchListTile(
                title: const Text('Skip Saved Contacts'),
                subtitle: const Text(
                  'Send automated follow-ups only to unsaved caller numbers.',
                  style: TextStyle(fontSize: 12),
                ),
                value: settings.skipSavedContacts,
                onChanged: (bool val) => _toggleSkipSaved(ref, settings, val),
              ),
            ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Blocked Numbers',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _addManualNumber(context, ref, defaultIso),
                          icon: const Icon(Icons.dialpad, size: 18),
                          label: const Text('Add Number'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _importFromContacts(context, ref, defaultIso),
                          icon: const Icon(Icons.contacts_outlined, size: 18),
                          label: const Text('Pick Contact'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  blocklistAsync.when(
                    loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    error: (Object err, StackTrace _) => Text('Error: $err'),
                    data: (List<BlocklistEntry> items) {
                      if (items.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'No blocked numbers yet.',
                            style: TextStyle(fontSize: 13, color: AppTheme.inkMuted),
                          ),
                        );
                      }
                      return ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (BuildContext context, int index) {
                          final entry = items[index];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              entry.phoneE164,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            subtitle: entry.label != null ? Text(entry.label!) : null,
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _removeBlocked(ref, entry.phoneE164),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'On-Device Privacy Notice',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'All call-state checks, SMS history, compressed card images, blocklist entries, and cooldown logs stay 100% locally inside your phone SQLite database. No external server or Firebase cloud is used.',
                    style: TextStyle(fontSize: 13, color: AppTheme.inkMuted, height: 1.45),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _confirmResetLogs(context, ref),
                      icon: const Icon(Icons.restart_alt),
                      label: const Text('Reset Cooldown & Daily Stats'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
