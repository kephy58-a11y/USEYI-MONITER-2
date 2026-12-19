import 'dart:convert';
import 'dart:io';

import '../services/cloud_sync.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class DataTransferScreen extends StatefulWidget {
  const DataTransferScreen({super.key});

  @override
  State<DataTransferScreen> createState() => _DataTransferScreenState();
}

class _DataTransferScreenState extends State<DataTransferScreen> {
  bool _busy = false;
  String _status = 'Create a backup on this phone, then send the file to the other phone.';
  static const _boxNames = ['students', 'attendance', 'settings', 'programs', 'activities'];

  Future<void> _exportBackup() async {
    setState(() { _busy = true; _status = 'Preparing your backup…'; });
    try {
      final data = <String, dynamic>{
        'format': 'USYEI_MONITOR_BACKUP',
        'version': 1,
        'createdAt': DateTime.now().toIso8601String(),
        'boxes': {
          for (final name in _boxNames)
            name: {
              for (final key in Hive.box(name).keys)
                '$key': Hive.box(name).get(key),
            },
        },
      };
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/USYEI_Monitor_Backup_${DateTime.now().millisecondsSinceEpoch}.json');
      await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data), flush: true);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        text: 'USYEI Monitor complete offline backup. Keep this file safe.',
      ));
      if (mounted) setState(() => _status = 'Backup created. Send the file to the other phone using Bluetooth, Quick Share, WhatsApp or a cable.');
    } catch (e) {
      if (mounted) setState(() => _status = 'Backup failed: $e');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _importBackup() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore backup?'),
        content: const Text('The backup will be merged with this phone. Existing records with the same IDs/keys will be kept; missing records will be added. Make a backup of this phone first if it already contains important data.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Choose backup'))],
      ),
    );
    if (confirm != true) return;
    setState(() { _busy = true; _status = 'Choose a USYEI Monitor backup file…'; });
    try {
      final pickedFile = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (pickedFile == null) {
        if (mounted) setState(() => _status = 'No backup file selected.');
        return;
      }
      final backupBytes = await pickedFile.readAsBytes();
      final decoded = jsonDecode(utf8.decode(backupBytes));
      if (decoded is! Map || decoded['format'] != 'USYEI_MONITOR_BACKUP' || decoded['boxes'] is! Map) {
        throw const FormatException('This is not a valid USYEI Monitor backup.');
      }
      final boxes = Map<String, dynamic>.from(decoded['boxes'] as Map);
      var added = 0;
      for (final name in _boxNames) {
        final raw = boxes[name];
        if (raw is! Map) continue;
        final box = Hive.box(name);
        for (final entry in raw.entries) {
          if (!box.containsKey(entry.key)) {
            await box.put(entry.key, entry.value);
            added++;
          }
        }
      }
      CloudSync.pushAllUnsynced();
      if (mounted) setState(() => _status = 'Restore completed. $added new records were added. Existing records were not overwritten.');
    } catch (e) {
      if (mounted) setState(() => _status = 'Restore failed: $e');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Offline Data Transfer')),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(18)), child: Row(children: [Icon(Icons.offline_share_rounded, size: 38, color: theme.colorScheme.onPrimaryContainer), const SizedBox(width: 14), Expanded(child: Text('Move your USYEI Monitor records between phones without internet.', style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer, fontWeight: FontWeight.w800)))])),
        const SizedBox(height: 18),
        Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.upload_file_rounded, size: 34), const SizedBox(height: 10), Text('1. Create backup', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)), const SizedBox(height: 6), const Text('Export students, profile photos, attendance, programmes, activities and settings into one backup file.'), const SizedBox(height: 14), FilledButton.icon(onPressed: _busy ? null : _exportBackup, icon: const Icon(Icons.share_rounded), label: const Text('Create & share backup'))]))),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.download_for_offline_rounded, size: 34), const SizedBox(height: 10), Text('2. Restore on new phone', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)), const SizedBox(height: 6), const Text('Receive the backup file by Bluetooth, Quick Share, WhatsApp or USB. Open USYEI Monitor on the new phone and select that file here.'), const SizedBox(height: 14), OutlinedButton.icon(onPressed: _busy ? null : _importBackup, icon: const Icon(Icons.folder_open_rounded), label: const Text('Choose backup to restore'))]))),
        const SizedBox(height: 16),
        if (_busy) const LinearProgressIndicator(),
        Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: theme.colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(14)), child: Text(_status, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600))),
        const SizedBox(height: 14),
        Text('Important: Keep the original phone and its data until you have opened the restored app and checked student photos and attendance. This offline method does not synchronise phones automatically; create and share a fresh backup whenever you need to transfer newer changes.', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ]),
    );
  }
}
