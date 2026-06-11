import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/meter_controller.dart';
import 'widgets/result_dialog.dart';

class ApplyTokenPage extends ConsumerStatefulWidget {
  const ApplyTokenPage({super.key});

  @override
  ConsumerState<ApplyTokenPage> createState() => _ApplyTokenPageState();
}

class _ApplyTokenPageState extends ConsumerState<ApplyTokenPage> {
  final _ctrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final token = _ctrl.text.replaceAll(RegExp(r'\s+'), '');
    if (token.length != 20 || !RegExp(r'^\d{20}$').hasMatch(token)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Token must be exactly 20 digits.')),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final result = await ref
          .read(meterControllerProvider.notifier)
          .applyToken(token);
      if (!mounted) return;
      await showApplyResultDialog(context, result);
      _ctrl.clear();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Apply failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) {
      setState(() => _ctrl.text = data!.text!.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final snap = ref.watch(meterControllerProvider).value;
    if (snap == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Personalize a meter first (Setup tab) before applying tokens.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Punch in token', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text(
            'Enter the 20 digits printed on the customer receipt. The '
            'meter will decrypt, verify CRC, check for replay and '
            'apply the credit / management action.',
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _ctrl,
            decoration: InputDecoration(
              labelText: '20-digit token',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: const Icon(Icons.paste),
                tooltip: 'Paste',
                onPressed: _paste,
              ),
            ),
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 22,
              letterSpacing: 2,
            ),
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(20),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _busy ? null : _apply,
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.input),
            label: const Text('Apply token'),
          ),
        ],
      ),
    );
  }
}
