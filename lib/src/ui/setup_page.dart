import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nectar_sts_dart/nectar_sts_dart.dart';

import '../state/meter_controller.dart';

/// Personalize a fresh meter — the Flutter counterpart of
/// `dart run bin/meter.dart setup ...`.
class SetupPage extends ConsumerStatefulWidget {
  const SetupPage({super.key});

  @override
  ConsumerState<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends ConsumerState<SetupPage> {
  final _formKey = GlobalKey<FormState>();

  // Sensible defaults match bin/meter.dart's example.
  final _iin = TextEditingController(text: '600727');
  final _iain = TextEditingController(text: '12345678901');
  final _sgc = TextEditingController(text: '123456');
  final _ti = TextEditingController(text: '07');
  final _krn = TextEditingController(text: '1');
  final _keyType = TextEditingController(text: '2');
  final _vendingKey = TextEditingController(text: '0123456789ABCDEF');
  final _balance = TextEditingController(text: '0');
  final _baseDate = TextEditingController(text: '1993');

  String _dkga = '02';
  String _ea = 'sta';
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [
      _iin,
      _iain,
      _sgc,
      _ti,
      _krn,
      _keyType,
      _vendingKey,
      _balance,
      _baseDate,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Required' : null;
  String? _digits(String? v, int len) {
    if (v == null || v.trim().isEmpty) return 'Required';
    if (v.length != len) return 'Must be $len digits';
    if (!RegExp(r'^\d+$').hasMatch(v)) return 'Digits only';
    return null;
  }

  Uint8List _parseHex(String h) {
    final clean = h.replaceAll(RegExp(r'\s+'), '');
    if (clean.length.isOdd) {
      throw const FormatException('Hex length must be even');
    }
    final out = Uint8List(clean.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(clean.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  Future<void> _submit() async {
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) return;

    setState(() => _busy = true);
    try {
      final bytes = _parseHex(_vendingKey.text);
      final expected = _dkga == '04' ? 20 : 8;
      if (bytes.length != expected) {
        throw FormatException(
          'Vending key must be $expected bytes for DKGA-$_dkga (got ${bytes.length})',
        );
      }

      final identity = MeterIdentity(
        issuerIdentificationNumber: _iin.text,
        individualAccountIdentificationNumber: _iain.text,
        keyType: int.parse(_keyType.text),
        supplyGroupCode: _sgc.text,
        tariffIndex: _ti.text,
        keyRevisionNumber: int.parse(_krn.text),
        decoderKeyGenerationAlgorithm: _dkga,
        baseDate: _dkga == '04' ? _baseDate.text : null,
      );

      await ref
          .read(meterControllerProvider.notifier)
          .setup(
            identity: identity,
            vendingKeyBytes: bytes,
            encryptionAlgorithm: _ea,
            initialBalanceKwh: double.tryParse(_balance.text) ?? 0,
          );

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Meter personalized.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Setup failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Personalize meter',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Mirrors the utility provisioning step: derives the '
              'meter\'s decoder key from a vending key + identity.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _iin,
              decoration: const InputDecoration(
                labelText: 'Issuer Identification Number (IIN)',
                helperText: '6 digits',
              ),
              validator: (v) => _digits(v, 6),
            ),
            TextFormField(
              controller: _iain,
              decoration: const InputDecoration(
                labelText: 'Decoder Reference Number (IAIN)',
                helperText: '11 digits',
              ),
              validator: (v) => _digits(v, 11),
            ),
            TextFormField(
              controller: _sgc,
              decoration: const InputDecoration(
                labelText: 'Supply Group Code (SGC)',
                helperText: '6 digits',
              ),
              validator: (v) => _digits(v, 6),
            ),
            TextFormField(
              controller: _ti,
              decoration: const InputDecoration(
                labelText: 'Tariff Index (TI)',
                helperText: '2 digits',
              ),
              validator: (v) => _digits(v, 2),
            ),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _krn,
                    decoration: const InputDecoration(
                      labelText: 'Key Revision Number',
                      helperText: '1..9',
                    ),
                    validator: _required,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _keyType,
                    decoration: const InputDecoration(
                      labelText: 'Key Type',
                      helperText: '0..3',
                    ),
                    validator: _required,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _dkga,
              items: const [
                DropdownMenuItem(value: '02', child: Text('DKGA-02 (DES)')),
                DropdownMenuItem(
                  value: '04',
                  child: Text('DKGA-04 (HMAC-SHA-256)'),
                ),
              ],
              decoration: const InputDecoration(
                labelText: 'Decoder-key generation algorithm',
              ),
              onChanged: (v) => setState(() => _dkga = v ?? '02'),
            ),
            DropdownButtonFormField<String>(
              initialValue: _ea,
              items: const [
                DropdownMenuItem(value: 'sta', child: Text('STA (EA07)')),
                DropdownMenuItem(value: 'dea', child: Text('DEA (EA09 / DES)')),
                DropdownMenuItem(value: 'misty1', child: Text('MISTY1 (EA11)')),
              ],
              decoration: const InputDecoration(
                labelText: 'Encryption algorithm',
              ),
              onChanged: (v) => setState(() => _ea = v ?? 'sta'),
            ),
            if (_dkga == '04')
              DropdownButtonFormField<String>(
                initialValue: _baseDate.text,
                items: const [
                  DropdownMenuItem(value: '1993', child: Text('1993')),
                  DropdownMenuItem(value: '2014', child: Text('2014')),
                  DropdownMenuItem(value: '2035', child: Text('2035')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Base date (DKGA-04 only)',
                ),
                onChanged: (v) => setState(() => _baseDate.text = v ?? '1993'),
              ),
            TextFormField(
              controller: _vendingKey,
              decoration: InputDecoration(
                labelText: 'Vending key (hex)',
                helperText: _dkga == '04'
                    ? '20 bytes / 40 hex chars (160-bit)'
                    : '8 bytes / 16 hex chars',
              ),
              validator: _required,
            ),
            TextFormField(
              controller: _balance,
              decoration: const InputDecoration(
                labelText: 'Initial balance (kWh)',
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _busy ? null : _submit,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.electric_meter),
              label: const Text('Personalize meter'),
            ),
          ],
        ),
      ),
    );
  }
}
