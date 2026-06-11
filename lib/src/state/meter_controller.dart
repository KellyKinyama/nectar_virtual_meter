/// Riverpod controller wrapping a [VirtualMeter] instance.
///
/// The meter is mutable (Class 2 token application mutates fields in
/// place), so to make Riverpod actually notify on every change we
/// wrap it in a [MeterSnapshot] whose monotonically-increasing
/// `revision` guarantees a fresh state value each time.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nectar_sts_dart/nectar_sts_dart.dart';

import 'meter_store.dart';

/// Snapshot of a [VirtualMeter] paired with a revision counter so
/// that Riverpod observers rebuild on every mutation, even when the
/// underlying [VirtualMeter] reference stays the same.
class MeterSnapshot {
  final VirtualMeter meter;
  final int revision;
  const MeterSnapshot(this.meter, this.revision);
}

final meterStoreProvider = Provider<MeterStore>((ref) => MeterStore());

final meterControllerProvider =
    AsyncNotifierProvider<MeterController, MeterSnapshot?>(MeterController.new);

class MeterController extends AsyncNotifier<MeterSnapshot?> {
  int _revision = 0;

  @override
  Future<MeterSnapshot?> build() async {
    final store = ref.read(meterStoreProvider);
    final meter = await store.load();
    if (meter == null) return null;
    return MeterSnapshot(meter, _revision++);
  }

  Future<void> _persist(VirtualMeter meter) async {
    final store = ref.read(meterStoreProvider);
    await store.save(meter);
    state = AsyncData(MeterSnapshot(meter, ++_revision));
  }

  /// Personalize a fresh meter (factory provisioning).
  Future<void> setup({
    required MeterIdentity identity,
    required Uint8List vendingKeyBytes,
    required String encryptionAlgorithm,
    required double initialBalanceKwh,
  }) async {
    state = const AsyncLoading();
    try {
      final meter = VirtualMeter.setup(
        identity: identity,
        vendingKeyBytes: vendingKeyBytes,
        encryptionAlgorithm: encryptionAlgorithm,
        initialBalanceKwh: initialBalanceKwh,
      );
      await _persist(meter);
    } catch (e, st) {
      state = AsyncError(e, st);
      rethrow;
    }
  }

  /// Apply a 20-digit token. Returns the typed [ApplyResult].
  Future<ApplyResult> applyToken(String tokenNo) async {
    final snap = state.value;
    if (snap == null) {
      throw StateError('No meter is personalized.');
    }
    final result = snap.meter.applyToken(tokenNo);
    // Even ApplyRejected can mutate nothing — but persist anyway so
    // applied_tokens, applied_management_tokens and any rotated key
    // material survive a restart.
    await _persist(snap.meter);
    return result;
  }

  /// Simulate a tamper event firing on the meter hardware.
  Future<void> tripTamper() async {
    final snap = state.value;
    if (snap == null) return;
    snap.meter.tripTamper();
    await _persist(snap.meter);
  }

  /// Wipe persisted state — meter is forgotten.
  Future<void> reset() async {
    final store = ref.read(meterStoreProvider);
    await store.clear();
    state = const AsyncData(null);
  }

  /// Replace the in-memory meter with one parsed from a JSON document
  /// (the import counterpart to [exportJson]).
  Future<void> importJson(String raw) async {
    state = const AsyncLoading();
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final meter = VirtualMeter.fromJson(json);
      await _persist(meter);
    } catch (e, st) {
      state = AsyncError(e, st);
      rethrow;
    }
  }

  /// Pretty-printed JSON suitable for download / share.
  String? exportJson() {
    final snap = state.value;
    if (snap == null) return null;
    return ref.read(meterStoreProvider).exportJson(snap.meter);
  }
}
