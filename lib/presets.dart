import 'dart:convert';
import 'dart:io';

import 'native.dart';
import 'naqsh_theme.dart';

/// إعدادات تُحفظ وتُطبَّق: القالب والشكل والوضع والضبط. الملصق ليس جزءًا منها.
class Preset {
  Preset({
    required this.name,
    this.builtin = false,
    this.templateId = 'classic',
    this.radius,
    this.tabFrac,
    this.tabSide,
    this.mode,
    this.scale = 1.0,
    this.dx = 0,
    this.dy = 0,
    this.feather = 0.10,
  });

  final String name;
  final bool builtin;
  final String templateId;
  final double? radius, tabFrac;
  final int? tabSide;

  /// null تلقائي، وإلا 'mask' أو 'feather' أو 'cut'.
  final String? mode;
  final double scale, dx, dy, feather;

  Map<String, Object?> toJson() => {
        'name': name,
        'templateId': templateId,
        'radius': radius,
        'tabFrac': tabFrac,
        'tabSide': tabSide,
        'mode': mode,
        'scale': scale,
        'dx': dx,
        'dy': dy,
        'feather': feather,
      };

  static Preset fromJson(Map<String, dynamic> j) => Preset(
        name: j['name'] as String,
        templateId: (j['templateId'] as String?) ?? 'classic',
        radius: (j['radius'] as num?)?.toDouble(),
        tabFrac: (j['tabFrac'] as num?)?.toDouble(),
        tabSide: (j['tabSide'] as num?)?.toInt(),
        mode: j['mode'] as String?,
        scale: (j['scale'] as num?)?.toDouble() ?? 1.0,
        dx: (j['dx'] as num?)?.toDouble() ?? 0,
        dy: (j['dy'] as num?)?.toDouble() ?? 0,
        feather: (j['feather'] as num?)?.toDouble() ?? 0.10,
      );
}

final List<Preset> builtinPresets = [
  Preset(name: S.presetPunch, builtin: true, templateId: 'classic', mode: 'cut', feather: 0.10),
  Preset(name: S.presetSoft, builtin: true, templateId: 'round', mode: 'feather', feather: 0.16),
  Preset(name: S.presetPlain, builtin: true, templateId: 'wide', mode: 'mask'),
  Preset(name: S.presetClose, builtin: true, templateId: 'flat', mode: 'feather', scale: 1.35, feather: 0.12),
];

class PresetStore {
  static Future<File> _file() async => File('${await Native.filesDir()}/presets.json');

  static Future<List<Preset>> loadUser() async {
    try {
      final f = await _file();
      if (!await f.exists()) return [];
      final list = jsonDecode(await f.readAsString()) as List<dynamic>;
      return list.map((e) => Preset.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveUser(List<Preset> list) async {
    final f = await _file();
    await f.writeAsString(jsonEncode(list.map((p) => p.toJson()).toList()));
  }
}
