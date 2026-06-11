import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nectar_sts_dart/nectar_sts_dart.dart';

import '../state/meter_controller.dart';
import 'widgets/section_card.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(meterControllerProvider).value;
    if (snap == null) {
      return const _EmptyState();
    }
    final meter = snap.meter;
    final theme = Theme.of(context);
    final balanceColor = meter.balanceKwh > 0
        ? theme.colorScheme.primary
        : theme.colorScheme.error;

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(meterControllerProvider),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Available credit',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${meter.balanceKwh.toStringAsFixed(3)} kWh',
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: balanceColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Encryption: ${meter.encryptionAlgorithmName.toUpperCase()}'
                    '  ·  DKGA-${meter.identity.decoderKeyGenerationAlgorithm}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          SectionCard(
            title: 'Identity',
            icon: Icons.badge,
            children: [
              KvRow('IIN', meter.identity.issuerIdentificationNumber),
              KvRow(
                'IAIN (decoder ref)',
                meter.identity.individualAccountIdentificationNumber,
              ),
              KvRow('Supply Group Code', meter.identity.supplyGroupCode),
              KvRow('Tariff Index', meter.identity.tariffIndex),
              KvRow(
                'Key Revision Number',
                meter.identity.keyRevisionNumber.toString(),
              ),
              KvRow('Key Type', meter.identity.keyType.toString()),
              if (meter.identity.baseDate != null)
                KvRow('Base date', meter.identity.baseDate!),
            ],
          ),
          SectionCard(
            title: 'Decoder key',
            icon: Icons.vpn_key,
            children: [
              KvRow(
                'Hex',
                _toHex(meter.decoderKeyBytes),
                valueStyle: const TextStyle(fontFamily: 'monospace'),
              ),
              KvRow('Length', '${meter.decoderKeyBytes.length} bytes'),
              if (meter.keyExpiryNumber != null)
                KvRow('Key Expiry Number', meter.keyExpiryNumber.toString()),
            ],
          ),
          SectionCard(
            title: 'Status',
            icon: Icons.tune,
            children: [
              KvRow(
                'Maximum Power Limit',
                meter.maximumPowerLimit?.toString() ?? '— not set —',
              ),
              KvRow(
                'Max Phase Power Unbalance',
                meter.maximumPhasePowerUnbalanceLimit?.toString() ??
                    '— not set —',
              ),
              KvRow(
                'Tariff Rate',
                meter.tariffRate?.toString() ?? '— not set —',
              ),
              KvRow(
                'Tamper latched',
                meter.tamperLatched ? 'YES' : 'no',
                valueStyle: meter.tamperLatched
                    ? TextStyle(
                        color: theme.colorScheme.error,
                        fontWeight: FontWeight.bold,
                      )
                    : null,
              ),
              KvRow('Applied tokens', _appliedSummary(meter)),
            ],
          ),
        ],
      ),
    );
  }

  String _appliedSummary(VirtualMeter m) {
    return '${m.appliedTokens.length} credit  ·  '
        '${m.appliedManagementTokens.length} management';
  }

  String _toHex(List<int> bytes) {
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.electric_meter, size: 64),
            const SizedBox(height: 12),
            Text(
              'No meter personalized yet.',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Open the Setup tab to provision a virtual meter from a '
              'vending key + identity, or import an existing meter '
              'JSON file from the Admin tab.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
