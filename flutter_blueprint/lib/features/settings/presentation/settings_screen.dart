import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../dispatch/data/native_call_channel.dart';
import '../../providers/app_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _save(
    WidgetRef ref,
    AutomationSettingsCacheData current, {
    bool? triggerIncoming,
    bool? triggerOutgoing,
    bool? triggerMissed,
    bool? whatsappEnabled,
    bool? smsEnabled,
    int? smsSimSlot,
    int? smsSimSubscriptionId,
    String? smsSenderNumber,
    int? whatsappSimSlot,
    String? whatsappSenderNumber,
    String? whatsappLocalPackage,
    int? repeatGapDays,
    bool? sendOnceEver,
    int? dailySmsCap,
    String? defaultCountryIso,
  }) async {
    final db = ref.read(appDatabaseProvider);
    await db.upsertSettings(
      AutomationSettingsCacheCompanion(
        id: const Value(1),
        userId: Value(current.userId),
        masterEnabled: Value(current.masterEnabled),
        triggerIncoming: Value(triggerIncoming ?? current.triggerIncoming),
        triggerOutgoing: Value(triggerOutgoing ?? current.triggerOutgoing),
        triggerMissed: Value(triggerMissed ?? current.triggerMissed),
        whatsappEnabled: Value(whatsappEnabled ?? current.whatsappEnabled),
        smsEnabled: Value(smsEnabled ?? current.smsEnabled),
        useAndroidLocalWhatsappFallback: Value(current.useAndroidLocalWhatsappFallback),
        smsSimSlot: Value(smsSimSlot ?? current.smsSimSlot),
        smsSimSubscriptionId: Value(smsSimSubscriptionId ?? current.smsSimSubscriptionId),
        smsSenderNumber: Value(smsSenderNumber ?? current.smsSenderNumber),
        whatsappSimSlot: Value(whatsappSimSlot ?? current.whatsappSimSlot),
        whatsappSenderNumber: Value(whatsappSenderNumber ?? current.whatsappSenderNumber),
        whatsappPhoneNumberId: Value(current.whatsappPhoneNumberId),
        whatsappLocalPackage: Value(whatsappLocalPackage ?? current.whatsappLocalPackage),
        repeatGapDays: Value(repeatGapDays ?? current.repeatGapDays),
        sendOnceEver: Value(sendOnceEver ?? current.sendOnceEver),
        dailySmsCap: Value(dailySmsCap ?? current.dailySmsCap),
        skipSavedContacts: Value(current.skipSavedContacts),
        defaultCountryIso: Value(defaultCountryIso ?? current.defaultCountryIso),
        updatedAtMs: Value(DateTime.now().toUtc().millisecondsSinceEpoch),
      ),
    );
    await ref.read(offlineSyncServiceProvider).pushConfigToNative();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(settingsStreamProvider);
    final simsAsync = ref.watch(activeSimsProvider);
    final autoSendEnabled = ref.watch(whatsappAutoSendEnabledProvider).valueOrNull ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Rules & Settings')),
      body: settingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        error: (Object err, StackTrace _) => Center(child: Text('Error: $err')),
        data: (AutomationSettingsCacheData? settings) {
          if (settings == null) {
            return const Center(child: CircularProgressIndicator(strokeWidth: 2));
          }

          final rawSims = simsAsync.valueOrNull ?? const <DeviceSimInfo>[];
          final seenSlots = <int>{};
          final detectedSims = <DeviceSimInfo>[];
          for (final sim in rawSims) {
            if (sim.simSlot >= 0 && seenSlots.add(sim.simSlot)) {
              detectedSims.add(sim);
            }
          }
          final validSlots = <int>{
            -1,
            if (detectedSims.isEmpty) ...<int>[0, 1] else ...seenSlots,
          };
          final safeSmsSlot = validSlots.contains(settings.smsSimSlot) ? settings.smsSimSlot : -1;
          final safeWaSlot = validSlots.contains(settings.whatsappSimSlot) ? settings.whatsappSimSlot : -1;
          const supportedIsos = <String>{'IN', 'US', 'GB', 'AE', 'SG', 'AU'};
          final safeCountryIso = supportedIsos.contains(settings.defaultCountryIso)
              ? settings.defaultCountryIso
              : 'IN';
          final safeWaPackage = settings.whatsappLocalPackage == 'com.whatsapp.w4b'
              ? 'com.whatsapp.w4b'
              : 'com.whatsapp';

          final simDropdownItems = <DropdownMenuItem<int>>[
            const DropdownMenuItem<int>(
              value: -1,
              child: Text('System Default SIM'),
            ),
            if (detectedSims.isEmpty) ...const <DropdownMenuItem<int>>[
              DropdownMenuItem<int>(value: 0, child: Text('SIM 1')),
              DropdownMenuItem<int>(value: 1, child: Text('SIM 2')),
            ] else
              ...detectedSims.map(
                (DeviceSimInfo sim) => DropdownMenuItem<int>(
                  value: sim.simSlot,
                  child: Text(sim.label, overflow: TextOverflow.ellipsis),
                ),
              ),
          ];

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Section 1: Anti-Spam Repeat Message Control
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Repeat Message Control',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Minimum Gap Between Messages',
                            style: TextStyle(fontSize: 13, color: AppTheme.inkMuted),
                          ),
                          Text(
                            settings.sendOnceEver
                                ? 'Once Ever'
                                : '${settings.repeatGapDays} days',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.accent,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        min: 0,
                        max: 365,
                        divisions: 365,
                        value: settings.repeatGapDays.toDouble().clamp(0, 365),
                        onChanged: settings.sendOnceEver
                            ? null
                            : (double val) => _save(
                                  ref,
                                  settings,
                                  repeatGapDays: val.round(),
                                ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Send Only Once Ever'),
                        subtitle: const Text(
                          'Never send a second follow-up to the same phone number.',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: settings.sendOnceEver,
                        onChanged: (bool val) => _save(ref, settings, sendOnceEver: val),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Section 2: Call Direction Triggers
              Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Text(
                        'Call Triggers',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                    ),
                    SwitchListTile(
                      title: const Text('Incoming Calls'),
                      value: settings.triggerIncoming,
                      onChanged: (bool v) => _save(ref, settings, triggerIncoming: v),
                    ),
                    SwitchListTile(
                      title: const Text('Outgoing Calls'),
                      value: settings.triggerOutgoing,
                      onChanged: (bool v) => _save(ref, settings, triggerOutgoing: v),
                    ),
                    SwitchListTile(
                      title: const Text('Missed Calls'),
                      value: settings.triggerMissed,
                      onChanged: (bool v) => _save(ref, settings, triggerMissed: v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Section 3: Independent SIM Selection for Auto SMS & Auto WhatsApp
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Channels & Independent SIM Selection',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Auto SMS After Call'),
                        subtitle: const Text(
                          'Direct on-device dual-SIM SMS dispatch',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: settings.smsEnabled,
                        onChanged: (bool v) => _save(ref, settings, smsEnabled: v),
                      ),
                      if (settings.smsEnabled) ...[
                        const SizedBox(height: 6),
                        DropdownButtonFormField<int>(
                          value: safeSmsSlot,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'SIM for Auto SMS',
                          ),
                          items: simDropdownItems,
                          onChanged: (int? slot) {
                            if (slot == null) return;
                            final matched = detectedSims
                                .where((DeviceSimInfo s) => s.simSlot == slot)
                                .firstOrNull;
                            _save(
                              ref,
                              settings,
                              smsSimSlot: slot,
                              smsSimSubscriptionId: matched?.subscriptionId,
                              smsSenderNumber: matched?.phoneNumber,
                            );
                          },
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Daily SMS Safety Cap',
                              style: TextStyle(fontSize: 13, color: AppTheme.inkMuted),
                            ),
                            Text(
                              '${settings.dailySmsCap} / day',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        Slider(
                          min: 10,
                          max: 500,
                          divisions: 49,
                          value: settings.dailySmsCap.toDouble().clamp(10, 500),
                          onChanged: (double v) => _save(
                            ref,
                            settings,
                            dailySmsCap: v.round(),
                          ),
                        ),
                      ],
                      const Divider(height: 24),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Auto WhatsApp After Call'),
                        subtitle: const Text(
                          'Local one-tap alert attaching active card, image & link',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: settings.whatsappEnabled,
                        onChanged: (bool v) => _save(ref, settings, whatsappEnabled: v),
                      ),
                      if (settings.whatsappEnabled) ...[
                        const SizedBox(height: 6),
                        DropdownButtonFormField<int>(
                          value: safeWaSlot,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'SIM / Line for Auto WhatsApp',
                          ),
                          items: simDropdownItems,
                          onChanged: (int? slot) {
                            if (slot == null) return;
                            final matched = detectedSims
                                .where((DeviceSimInfo s) => s.simSlot == slot)
                                .firstOrNull;
                            _save(
                              ref,
                              settings,
                              whatsappSimSlot: slot,
                              whatsappSenderNumber: matched?.phoneNumber,
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        SegmentedButton<String>(
                          segments: const <ButtonSegment<String>>[
                            ButtonSegment<String>(
                              value: 'com.whatsapp',
                              label: Text('WhatsApp'),
                            ),
                            ButtonSegment<String>(
                              value: 'com.whatsapp.w4b',
                              label: Text('WA Business'),
                            ),
                          ],
                          selected: <String>{safeWaPackage},
                          onSelectionChanged: (Set<String> selection) {
                            _save(
                              ref,
                              settings,
                              whatsappLocalPackage: selection.first,
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: autoSendEnabled
                                ? const Color(0xFFECFDF3)
                                : const Color(0xFFFFF7ED),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: autoSendEnabled
                                  ? const Color(0xFFBBF7D0)
                                  : const Color(0xFFFED7AA),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                autoSendEnabled
                                    ? Icons.check_circle_outline
                                    : Icons.touch_app_outlined,
                                size: 20,
                                color: autoSendEnabled
                                    ? const Color(0xFF15803D)
                                    : const Color(0xFFC2410C),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  autoSendEnabled
                                      ? 'Auto-Send is ON. Presses Send automatically after a call.'
                                      : 'Turn ON Accessibility so WhatsApp sends automatically instead of stopping in draft.',
                                  style: const TextStyle(fontSize: 12, color: AppTheme.ink),
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: () async {
                                  await ref
                                      .read(nativeCallChannelProvider)
                                      .openAccessibilitySettings();
                                },
                                child: Text(autoSendEnabled ? 'Manage' : 'Enable'),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const Divider(height: 24),
                      DropdownButtonFormField<String>(
                        value: safeCountryIso,
                        decoration: const InputDecoration(
                          labelText: 'Default Country Code (E.164)',
                        ),
                        items: const <DropdownMenuItem<String>>[
                          DropdownMenuItem<String>(value: 'IN', child: Text('India (+91)')),
                          DropdownMenuItem<String>(value: 'US', child: Text('United States (+1)')),
                          DropdownMenuItem<String>(value: 'GB', child: Text('United Kingdom (+44)')),
                          DropdownMenuItem<String>(value: 'AE', child: Text('UAE (+971)')),
                          DropdownMenuItem<String>(value: 'SG', child: Text('Singapore (+65)')),
                          DropdownMenuItem<String>(value: 'AU', child: Text('Australia (+61)')),
                        ],
                        onChanged: (String? iso) {
                          if (iso != null) {
                            _save(ref, settings, defaultCountryIso: iso);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
