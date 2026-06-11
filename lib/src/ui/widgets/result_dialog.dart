import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nectar_sts_dart/nectar_sts_dart.dart';

/// Render any [ApplyResult] as a dialog. Title + icon colour
/// signal accepted / staged / rejected / replay at a glance.
Future<void> showApplyResultDialog(BuildContext context, ApplyResult result) {
  final spec = _classify(result);
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: Icon(spec.icon, color: spec.color, size: 36),
      title: Text(spec.title),
      content: SingleChildScrollView(
        child: Text(
          _bodyText(result),
          style: const TextStyle(fontFamily: 'monospace'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

class _Spec {
  final String title;
  final IconData icon;
  final Color color;
  const _Spec(this.title, this.icon, this.color);
}

_Spec _classify(ApplyResult r) {
  switch (r) {
    case ApplyAccepted():
      return const _Spec('Credit accepted', Icons.check_circle, Colors.green);
    case ApplyReplay():
      return const _Spec('Replay rejected', Icons.replay, Colors.orange);
    case ApplyRejected():
      return const _Spec('Rejected', Icons.error, Colors.red);
    case ApplyNonCredit():
      return const _Spec('Non-credit token', Icons.info, Colors.blueGrey);
    case ApplyKeyChange1stStaged() ||
        ApplyKeyChange2ndStaged() ||
        ApplyKeyChange3rdStaged() ||
        ApplyKeyChange4thStaged():
      return const _Spec('KCT half staged', Icons.key, Colors.amber);
    case ApplyKeyRotated():
      return const _Spec('Decoder key rotated', Icons.vpn_key, Colors.green);
    case ApplyKeyChangeRejected():
      return const _Spec('Key-change rejected', Icons.key_off, Colors.red);
    case ApplyManagementReplay():
      return const _Spec(
        'Management replay rejected',
        Icons.replay,
        Colors.orange,
      );
    case ApplyMaximumPowerLimitSet() ||
        ApplyTariffRateSet() ||
        ApplyMaximumPhasePowerUnbalanceLimitSet():
      return const _Spec('Setting applied', Icons.tune, Colors.green);
    case ApplyCreditCleared():
      return const _Spec(
        'Credit cleared',
        Icons.cleaning_services,
        Colors.green,
      );
    case ApplyTamperConditionCleared():
      return const _Spec(
        'Tamper condition cleared',
        Icons.shield,
        Colors.green,
      );
  }
}

String _bodyText(ApplyResult r) {
  final iso = DateFormat('yyyy-MM-dd HH:mm:ss');
  switch (r) {
    case ApplyAccepted(
      :final amountKwh,
      :final newBalanceKwh,
      :final tidMinutes,
      :final issuedAt,
    ):
      return 'Amount       : ${amountKwh.toStringAsFixed(3)} kWh\n'
          'New balance  : ${newBalanceKwh.toStringAsFixed(3)} kWh\n'
          'TID (minutes): $tidMinutes\n'
          'Issued at    : ${iso.format(issuedAt.toLocal())}';
    case ApplyReplay(:final tidMinutes):
      return 'This token (TID=$tidMinutes) has already been applied.';
    case ApplyRejected(:final reason):
      return reason;
    case ApplyNonCredit(:final tokenType):
      return 'Token type "$tokenType" decoded successfully but is not\n'
          'credit-bearing — balance unchanged.';
    case ApplyKeyChange1stStaged(
      :final keyExpiryNumberHighOrder,
      :final newKeyRevisionNumber,
      :final newKeyType,
      :final rolloverKeyChange,
    ):
      return '1st section staged.\n'
          'KEN high     : $keyExpiryNumberHighOrder\n'
          'New KRN      : $newKeyRevisionNumber\n'
          'New KeyType  : $newKeyType\n'
          'Rollover     : $rolloverKeyChange';
    case ApplyKeyChange2ndStaged(
      :final keyExpiryNumberLowOrder,
      :final newTariffIndex,
    ):
      return '2nd section staged.\n'
          'KEN low      : $keyExpiryNumberLowOrder\n'
          'New TI       : $newTariffIndex';
    case ApplyKeyChange3rdStaged(:final supplyGroupCodeLowOrder):
      return '3rd section staged (MISTY1).\n'
          'SGC low      : $supplyGroupCodeLowOrder';
    case ApplyKeyChange4thStaged(:final supplyGroupCodeHighOrder):
      return '4th section staged (MISTY1).\n'
          'SGC high     : $supplyGroupCodeHighOrder';
    case ApplyKeyRotated(
      :final newKeyRevisionNumber,
      :final newKeyType,
      :final keyExpiryNumber,
      :final newTariffIndex,
      :final rolloverKeyChange,
      :final newSupplyGroupCode,
    ):
      final sgc = newSupplyGroupCode == null
          ? ''
          : '\nNew SGC      : $newSupplyGroupCode';
      return 'Decoder key rotated.\n'
          'New KRN      : $newKeyRevisionNumber\n'
          'New KeyType  : $newKeyType\n'
          'KEN          : $keyExpiryNumber\n'
          'New TI       : $newTariffIndex\n'
          'Rollover     : $rolloverKeyChange'
          '$sgc';
    case ApplyKeyChangeRejected(:final reason):
      return reason;
    case ApplyManagementReplay(:final tokenType, :final tidMinutes):
      return '$tokenType already applied (TID=$tidMinutes).';
    case ApplyMaximumPowerLimitSet(:final maximumPowerLimit, :final tidMinutes):
      return 'MaximumPowerLimit -> $maximumPowerLimit (TID=$tidMinutes).';
    case ApplyCreditCleared(
      :final previousBalanceKwh,
      :final register,
      :final tidMinutes,
    ):
      return 'Balance ${previousBalanceKwh.toStringAsFixed(3)} kWh -> 0\n'
          'Register     : $register\n'
          'TID          : $tidMinutes';
    case ApplyTariffRateSet(:final tariffRate, :final tidMinutes):
      return 'TariffRate -> $tariffRate (TID=$tidMinutes).';
    case ApplyTamperConditionCleared(:final tidMinutes):
      return 'Tamper latch cleared (TID=$tidMinutes).';
    case ApplyMaximumPhasePowerUnbalanceLimitSet(
      :final maximumPhasePowerUnbalanceLimit,
      :final tidMinutes,
    ):
      return 'MPPUL -> $maximumPhasePowerUnbalanceLimit (TID=$tidMinutes).';
  }
}
