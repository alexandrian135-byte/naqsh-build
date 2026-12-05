import 'dart:typed_data';

/// ملف ICO حقيقي بعدة مقاسات. كل مقاس صورة PNG داخل الملف (مدعوم من ويندوز فيستا).
Uint8List buildIco(Map<int, Uint8List> pngBySize) {
  final sizes = pngBySize.keys.toList()..sort();
  final n = sizes.length;
  var offset = 6 + 16 * n;
  final total = offset + sizes.fold<int>(0, (a, s) => a + pngBySize[s]!.length);
  final out = ByteData(total);
  out.setUint16(0, 0, Endian.little);
  out.setUint16(2, 1, Endian.little);
  out.setUint16(4, n, Endian.little);
  final bytes = out.buffer.asUint8List();
  for (var i = 0; i < n; i++) {
    final s = sizes[i];
    final png = pngBySize[s]!;
    final e = 6 + 16 * i;
    out.setUint8(e, s >= 256 ? 0 : s);
    out.setUint8(e + 1, s >= 256 ? 0 : s);
    out.setUint8(e + 2, 0);
    out.setUint8(e + 3, 0);
    out.setUint16(e + 4, 1, Endian.little);
    out.setUint16(e + 6, 32, Endian.little);
    out.setUint32(e + 8, png.length, Endian.little);
    out.setUint32(e + 12, offset, Endian.little);
    bytes.setRange(offset, offset + png.length, png);
    offset += png.length;
  }
  return bytes;
}
