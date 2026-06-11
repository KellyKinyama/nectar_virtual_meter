/// Cross-platform persistence for the [VirtualMeter] JSON document.
///
/// Backed by [SharedPreferences] so the same code path works on
/// Windows, Linux, Android and Web. The meter's `dart:io` `save()` /
/// `load()` methods are intentionally not used here — they would
/// break the Web build.
library;

import 'dart:convert';

import 'package:nectar_sts_dart/nectar_sts_dart.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MeterStore {
  static const _key = 'nectar_virtual_meter.json';

  Future<VirtualMeter?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return null;
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return VirtualMeter.fromJson(json);
  }

  Future<void> save(VirtualMeter meter) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(meter.toJson()));
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  /// Encode the meter as a pretty-printed JSON string suitable for
  /// "Export" — same on-disk shape produced by `VirtualMeter.save`.
  String exportJson(VirtualMeter meter) {
    const enc = JsonEncoder.withIndent('  ');
    return '${enc.convert(meter.toJson())}\n';
  }

  /// Decode + load a meter from an imported JSON document.
  VirtualMeter importJson(String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return VirtualMeter.fromJson(json);
  }
}
