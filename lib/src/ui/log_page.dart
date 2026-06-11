import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:nectar_sts_dart/nectar_sts_dart.dart';

import '../state/meter_controller.dart';

class LogPage extends ConsumerWidget {
  const LogPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(meterControllerProvider).value;
    if (snap == null) {
      return const Center(child: Text('No meter personalized.'));
    }

    final m = snap.meter;
    final credits = [...m.appliedTokens]
      ..sort((a, b) => b.appliedAt.compareTo(a.appliedAt));
    final mgmt = [...m.appliedManagementTokens]
      ..sort((a, b) => b.appliedAt.compareTo(a.appliedAt));

    if (credits.isEmpty && mgmt.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'No tokens applied yet. Apply a credit or management '
            'token from the Apply tab to populate this log.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          TabBar(
            tabs: [
              Tab(text: 'Credit (${credits.length})'),
              Tab(text: 'Management (${mgmt.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [_CreditList(credits), _ManagementList(mgmt)],
            ),
          ),
        ],
      ),
    );
  }
}

class _CreditList extends StatelessWidget {
  final List<AppliedTokenRecord> records;
  const _CreditList(this.records);

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('yyyy-MM-dd HH:mm:ss');
    if (records.isEmpty) {
      return const Center(child: Text('No credit tokens applied.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(8),
      itemCount: records.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final r = records[i];
        return ListTile(
          leading: const Icon(Icons.bolt, color: Colors.green),
          title: Text(
            '+${r.amountKwh.toStringAsFixed(3)} kWh',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            'TID ${r.tidMinutes}\n'
            'issued ${fmt.format(r.issuedAt.toLocal())} · '
            'applied ${fmt.format(r.appliedAt.toLocal())}',
          ),
          trailing: SelectableText(
            r.tokenNo,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
          isThreeLine: true,
        );
      },
    );
  }
}

class _ManagementList extends StatelessWidget {
  final List<AppliedManagementTokenRecord> records;
  const _ManagementList(this.records);

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('yyyy-MM-dd HH:mm:ss');
    if (records.isEmpty) {
      return const Center(child: Text('No management tokens applied.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(8),
      itemCount: records.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final r = records[i];
        return ListTile(
          leading: const Icon(Icons.tune, color: Colors.blueGrey),
          title: Text(r.tokenType),
          subtitle: Text(
            'register=${r.registerValue}  ·  TID ${r.tidMinutes}\n'
            'issued ${fmt.format(r.issuedAt.toLocal())} · '
            'applied ${fmt.format(r.appliedAt.toLocal())}',
          ),
          trailing: SelectableText(
            r.tokenNo,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
          isThreeLine: true,
        );
      },
    );
  }
}
