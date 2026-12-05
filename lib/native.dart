import 'dart:typed_data';

import 'package:flutter/services.dart';

enum ModelState { unknown, ready, missing, downloading, unavailable }

enum SegStatus { ok, empty, failed, error }

class SegResult {
  const SegResult(this.status, [this.mask, this.width = 0, this.height = 0, this.engine]);
  final SegStatus status;
  final Uint8List? mask;
  final int width;
  final int height;

  /// المحرك الذي أنتج القناع فعلًا: 'mlkit' أو 'modnet' أو 'u2net' أو 'selfie'.
  final String? engine;
}

/// الجسر إلى أندرويد. القص على الجهاز: Google ML Kit عند توفّر خدمات جوجل،
/// وإلا نموذج U2-Net المدمج داخل التطبيق.
class Native {
  const Native._();
  static const _ch = MethodChannel('naqsh/native');

  static Future<List<String>> pickImages({bool multiple = false}) async {
    final r = await _ch.invokeMethod<List<Object?>>('pickImages', {'multiple': multiple});
    return (r ?? const []).whereType<String>().toList();
  }

  static ModelState _state(String? s) {
    switch (s) {
      case 'ready':
        return ModelState.ready;
      case 'missing':
        return ModelState.missing;
      case 'downloading':
        return ModelState.downloading;
      default:
        return ModelState.unavailable;
    }
  }

  static Future<ModelState> modelStatus() async {
    try {
      return _state(await _ch.invokeMethod<String>('modelStatus'));
    } catch (_) {
      return ModelState.unavailable;
    }
  }

  static Future<ModelState> installModel() async {
    try {
      return _state(await _ch.invokeMethod<String>('installModel'));
    } catch (_) {
      return ModelState.unavailable;
    }
  }

  static Future<SegResult> segment(String path, {String engine = 'auto'}) async {
    try {
      final r = await _ch.invokeMethod<Map<Object?, Object?>>('segment', {'path': path, 'engine': engine});
      final status = r?['status'];
      if (status == 'ok') {
        return SegResult(SegStatus.ok, r!['mask'] as Uint8List, r['width'] as int, r['height'] as int,
            r['engine'] as String?);
      }
      if (status == 'empty') return const SegResult(SegStatus.empty);
      if (status == 'failed') return const SegResult(SegStatus.failed);
      return const SegResult(SegStatus.error);
    } catch (_) {
      return const SegResult(SegStatus.error);
    }
  }

  static Future<String?> saveFile(String name, Uint8List bytes, String mime) async {
    try {
      return await _ch.invokeMethod<String>('saveFile', {'name': name, 'bytes': bytes, 'mime': mime});
    } catch (_) {
      return null;
    }
  }

  /// ينسخ صورة محفوظة بالاسم إلى الحافظة.
  static Future<bool> copyImage(String name) async {
    try {
      return await _ch.invokeMethod<bool>('copyImage', {'name': name}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// يفتح مجلد التصدير Download/Naqsh في مدير الملفات.
  static Future<bool> openFolder() async {
    try {
      return await _ch.invokeMethod<bool>('openFolder') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String> filesDir() async => (await _ch.invokeMethod<String>('filesDir'))!;
  static Future<String> cacheDir() async => (await _ch.invokeMethod<String>('cacheDir'))!;
}
