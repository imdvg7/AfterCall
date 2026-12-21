import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';

class AssetsScreen extends ConsumerWidget {
  const AssetsScreen({super.key});

  static const Uuid _uuid = Uuid();

  Future<void> _toggleAsset(WidgetRef ref, MessageAsset asset, bool next) async {
    final db = ref.read(appDatabaseProvider);
    await (db.update(db.messageAssets)..where((t) => t.id.equals(asset.id))).write(
      MessageAssetsCompanion(
        isActive: Value(next),
        updatedAtMs: Value(DateTime.now().toUtc().millisecondsSinceEpoch),
      ),
    );
    await ref.read(offlineSyncServiceProvider).pushConfigToNative();
  }

  Future<void> _deleteAsset(WidgetRef ref, MessageAsset asset) async {
    final db = ref.read(appDatabaseProvider);
    if (asset.type == 'card_image') {
      await ref.read(imageCompressorProvider).deleteLocalImage(asset.localFilePath);
    }
    await (db.delete(db.messageAssets)..where((t) => t.id.equals(asset.id))).go();
    await ref.read(offlineSyncServiceProvider).pushConfigToNative();
  }

  Future<void> _showAddChooser(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.text_snippet_outlined, color: AppTheme.accent),
                title: const Text('Add Text Contact Card'),
                subtitle: const Text('Business intro, hours, address, services'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _addTextOrLinkDialog(context, ref, isLink: false);
                },
              ),
              ListTile(
                leading: const Icon(Icons.image_outlined, color: AppTheme.accent),
                title: const Text('Add Contact Card Image'),
                subtitle: const Text('Auto-compressed locally to <= 500 KB'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _addCompressedImage(context, ref);
                },
              ),
              ListTile(
                leading: const Icon(Icons.link_outlined, color: AppTheme.accent),
                title: const Text('Add Business Link'),
                subtitle: const Text('Website, booking page, digital vCard, or Maps'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _addTextOrLinkDialog(context, ref, isLink: true);
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  Future<void> _addTextOrLinkDialog(
    BuildContext context,
    WidgetRef ref, {
    required bool isLink,
  }) async {
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: Text(isLink ? 'New Business Link' : 'New Text Contact Card'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                  validator: (String? v) =>
                      (v == null || v.trim().isEmpty) ? 'Enter a title' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: contentCtrl,
                  maxLines: isLink ? 1 : 4,
                  keyboardType: isLink ? TextInputType.url : TextInputType.multiline,
                  decoration: InputDecoration(
                    labelText: isLink ? 'HTTPS URL' : 'Message Body',
                    hintText: isLink ? 'https://example.com/book' : null,
                  ),
                  validator: (String? v) {
                    final val = v?.trim() ?? '';
                    if (val.isEmpty) return 'Required';
                    if (isLink && !val.startsWith('https://')) {
                      return 'Must start with https://';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() == true) {
                  Navigator.of(ctx).pop(true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    final titleText = titleCtrl.text.trim();
    final contentText = contentCtrl.text.trim();
    titleCtrl.dispose();
    contentCtrl.dispose();

    if (saved != true) return;
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final db = ref.read(appDatabaseProvider);
    await db.into(db.messageAssets).insert(
      MessageAssetsCompanion.insert(
        id: _uuid.v4(),
        userId: 'local_device',
        type: isLink ? 'business_link' : 'text_card',
        title: titleText,
        textBody: isLink ? const Value.absent() : Value(contentText),
        url: isLink ? Value(contentText) : const Value.absent(),
        isActive: const Value(true),
        sortOrder: const Value(0),
        createdAtMs: nowMs,
        updatedAtMs: nowMs,
      ),
    );
    await ref.read(offlineSyncServiceProvider).pushConfigToNative();
  }

  Future<void> _addCompressedImage(BuildContext context, WidgetRef ref) async {
    try {
      final result = await ref.read(imageCompressorProvider).pickAndCompress();
      if (result == null) return;

      final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      final db = ref.read(appDatabaseProvider);
      await db.into(db.messageAssets).insert(
        MessageAssetsCompanion.insert(
          id: _uuid.v4(),
          userId: 'local_device',
          type: 'card_image',
          title: result.fileName,
          localFilePath: Value(result.localPath),
          fileSizeBytes: Value(result.fileSizeBytes),
          isActive: const Value(true),
          sortOrder: const Value(0),
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        ),
      );
      await ref.read(offlineSyncServiceProvider).pushConfigToNative();
      if (context.mounted) {
        final kb = (result.fileSizeBytes / 1024).round();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Card image saved locally ($kb KB).')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Image error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assetsAsync = ref.watch(assetsStreamProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Message Assets')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddChooser(context, ref),
        backgroundColor: AppTheme.accent,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Asset'),
      ),
      body: assetsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        error: (Object err, StackTrace _) => Center(child: Text('Error: $err')),
        data: (List<MessageAsset> allAssets) {
          final textCards = allAssets.where((a) => a.type == 'text_card').toList();
          final images = allAssets.where((a) => a.type == 'card_image').toList();
          final links = allAssets.where((a) => a.type == 'business_link').toList();

          if (allAssets.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  'Tap "Add Asset" to create your first Text Contact Card, compressed Card Image (<= 500 KB), or Business Link.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.inkMuted),
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              _AssetGroup(
                title: 'Text Contact Cards',
                icon: Icons.text_snippet_outlined,
                items: textCards,
                onToggle: (MessageAsset a, bool v) => _toggleAsset(ref, a, v),
                onDelete: (MessageAsset a) => _deleteAsset(ref, a),
              ),
              const SizedBox(height: 16),
              _AssetGroup(
                title: 'Contact Card Images (<= 500 KB)',
                icon: Icons.image_outlined,
                items: images,
                onToggle: (MessageAsset a, bool v) => _toggleAsset(ref, a, v),
                onDelete: (MessageAsset a) => _deleteAsset(ref, a),
              ),
              const SizedBox(height: 16),
              _AssetGroup(
                title: 'Business Links',
                icon: Icons.link_outlined,
                items: links,
                onToggle: (MessageAsset a, bool v) => _toggleAsset(ref, a, v),
                onDelete: (MessageAsset a) => _deleteAsset(ref, a),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AssetGroup extends StatelessWidget {
  const _AssetGroup({
    required this.title,
    required this.icon,
    required this.items,
    required this.onToggle,
    required this.onDelete,
  });

  final String title;
  final IconData icon;
  final List<MessageAsset> items;
  final void Function(MessageAsset asset, bool value) onToggle;
  final void Function(MessageAsset asset) onDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.inkMuted,
          ),
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'None added yet.',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
              ),
            ),
          )
        else
          Card(
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
              itemBuilder: (BuildContext context, int index) {
                final item = items[index];
                final subtitle = switch (item.type) {
                  'text_card' => item.textBody ?? '',
                  'business_link' => item.url ?? '',
                  _ => '${((item.fileSizeBytes ?? 0) / 1024).round()} KB · local file',
                };

                return ListTile(
                  leading: Icon(icon, color: AppTheme.accent),
                  title: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppTheme.inkMuted),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        value: item.isActive,
                        onChanged: (bool next) => onToggle(item, next),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 20),
                        color: Colors.grey.shade500,
                        onPressed: () => onDelete(item),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
