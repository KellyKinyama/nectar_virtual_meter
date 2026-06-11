import 'dart:convert';
import 'dart:io' show File;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nectar_sts_dart/nectar_sts_dart.dart';

import '../state/meter_controller.dart';
import 'widgets/section_card.dart';

class AdminPage extends ConsumerWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(meterControllerProvider).value;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (snap != null) _KctSection(snap.meter),
        if (snap != null) _TamperSection(snap.meter),
        const _ImportExportSection(),
        const _DangerSection(),
      ],
    );
  }
}

class _KctSection extends StatelessWidget {
  final VirtualMeter meter;
  const _KctSection(this.meter);

  @override
  Widget build(BuildContext context) {
    final sections = <Widget>[];

    void add(String label, PendingKctSection? p) {
      sections.add(
        KvRow(
          label,
          p == null
              ? '— not staged —'
              : 'staged at '
                    '${p.stagedAt.toLocal().toIso8601String()}',
        ),
      );
    }

    add('1st section', meter.pending1stSection);
    add('2nd section', meter.pending2ndSection);
    if (meter.encryptionAlgorithmName == 'misty1') {
      add('3rd section', meter.pending3rdSection);
      add('4th section', meter.pending4thSection);
    }

    final hasAny =
        meter.pending1stSection != null ||
        meter.pending2ndSection != null ||
        meter.pending3rdSection != null ||
        meter.pending4thSection != null;

    return SectionCard(
      title: 'Key Change Token (KCT) staging',
      icon: Icons.key,
      accent: hasAny ? Colors.amber : null,
      children: [
        const Text(
          'A real meter buffers exactly one in-flight 1st + 2nd '
          'section (4 for MISTY1). Rotation fires when all required '
          'halves are present.',
        ),
        const SizedBox(height: 12),
        ...sections,
      ],
    );
  }
}

class _TamperSection extends ConsumerWidget {
  final VirtualMeter meter;
  const _TamperSection(this.meter);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SectionCard(
      title: 'Tamper simulator',
      icon: Icons.security,
      accent: meter.tamperLatched ? Colors.red : null,
      children: [
        KvRow('Tamper latched', meter.tamperLatched ? 'YES' : 'no'),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: meter.tamperLatched
              ? null
              : () => ref.read(meterControllerProvider.notifier).tripTamper(),
          icon: const Icon(Icons.warning),
          label: const Text('Trip tamper sensor'),
        ),
        const SizedBox(height: 6),
        const Text(
          'Clear by applying a ClearTamperCondition_25 token.',
          style: TextStyle(fontStyle: FontStyle.italic, fontSize: 12),
        ),
      ],
    );
  }
}

class _ImportExportSection extends ConsumerWidget {
  const _ImportExportSection();

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final raw = ref.read(meterControllerProvider.notifier).exportJson();
    if (raw == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No meter to export.')));
      return;
    }

    if (kIsWeb) {
      await Clipboard.setData(ClipboardData(text: raw));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Meter JSON copied to clipboard.')),
      );
      return;
    }

    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Export meter JSON',
      fileName: 'meter.json',
      type: FileType.custom,
      allowedExtensions: const ['json'],
      bytes: utf8.encode(raw),
    );
    if (!context.mounted) return;
    if (path == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Export cancelled.')));
      return;
    }
    // On desktop, saveFile only returns the chosen path — write the
    // bytes ourselves to be safe.
    try {
      await File(path).writeAsString(raw);
    } catch (_) {
      // file_picker may have already persisted the bytes parameter
      // on platforms where saveFile supports it.
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Saved to $path')));
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final picked = await FilePicker.platform.pickFiles(
      dialogTitle: 'Import meter JSON',
      type: FileType.custom,
      allowedExtensions: const ['json'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    final f = picked.files.single;
    String raw;
    if (f.bytes != null) {
      raw = utf8.decode(f.bytes!);
    } else if (f.path != null && !kIsWeb) {
      raw = await File(f.path!).readAsString();
    } else {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not read file contents.')),
      );
      return;
    }
    try {
      await ref.read(meterControllerProvider.notifier).importJson(raw);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Meter imported.')));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Import failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(meterControllerProvider).value;
    return SectionCard(
      title: 'Import / export',
      icon: Icons.import_export,
      children: [
        const Text(
          'Meter state is a single JSON document — the same shape '
          'written by `dart run bin/meter.dart`. Use export to back '
          'up or share, import to load somebody else\'s.',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: snap == null ? null : () => _export(context, ref),
              icon: const Icon(Icons.download),
              label: const Text('Export meter'),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _import(context, ref),
              icon: const Icon(Icons.upload),
              label: const Text('Import meter'),
            ),
          ],
        ),
      ],
    );
  }
}

class _DangerSection extends ConsumerWidget {
  const _DangerSection();

  Future<void> _confirmAndReset(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Forget meter?'),
        content: const Text(
          'This wipes the locally stored meter (decoder key, balance, '
          'applied-token log). You can re-personalize from Setup or '
          're-import from a JSON export. There is no undo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Forget'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(meterControllerProvider.notifier).reset();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SectionCard(
      title: 'Danger zone',
      icon: Icons.warning,
      accent: Colors.red,
      children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => _confirmAndReset(context, ref),
          icon: const Icon(Icons.delete_forever),
          label: const Text('Forget meter'),
        ),
      ],
    );
  }
}
