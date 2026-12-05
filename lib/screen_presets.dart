import 'package:flutter/material.dart';

import 'naqsh_theme.dart';
import 'presets.dart';
import 'session.dart';
import 'widgets.dart';

class PresetsScreen extends StatelessWidget {
  const PresetsScreen({super.key, required this.session});
  final EditorSession session;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const NHeader(title: S.homePresets),
              Expanded(child: PresetList(session: session)),
            ],
          ),
        ),
      );
}

class PresetList extends StatefulWidget {
  const PresetList({super.key, required this.session});
  final EditorSession session;
  @override
  State<PresetList> createState() => _PresetListState();
}

class _PresetListState extends State<PresetList> {
  List<Preset> _user = [];
  String? _note;

  @override
  void initState() {
    super.initState();
    PresetStore.loadUser().then((l) {
      if (mounted) setState(() => _user = l);
    });
  }

  Future<void> _save() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (c) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: NC.panel,
          title: Text(S.presetName, style: ntext(NT.body, w: FontWeight.w800)),
          content: TextField(controller: ctrl, autofocus: true, style: ntext(NT.body)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(S.cancel, style: ntext(NT.small, color: NC.textDim))),
            TextButton(
                onPressed: () => Navigator.pop(c, ctrl.text.trim()),
                child: Text(S.save, style: ntext(NT.small, color: NC.gold, w: FontWeight.w800))),
          ],
        ),
      ),
    );
    if (name == null || name.isEmpty) return;
    if (_user.any((p) => p.name == name) || builtinPresets.any((p) => p.name == name)) {
      setState(() => _note = S.presetNamesTaken);
      return;
    }
    final next = [..._user, widget.session.toPreset(name)];
    await PresetStore.saveUser(next);
    setState(() {
      _user = next;
      _note = S.presetSaved;
    });
  }

  Future<void> _delete(Preset p) async {
    final next = _user.where((e) => e != p).toList();
    await PresetStore.saveUser(next);
    setState(() => _user = next);
  }

  @override
  Widget build(BuildContext context) {
    final all = [...builtinPresets, ..._user];
    return ListView(
      padding: const EdgeInsets.all(NS.page),
      children: [
        NButton(label: S.presetSave, icon: Icons.bookmark_add_outlined, onTap: _save),
        if (_note != null)
          Padding(
            padding: const EdgeInsets.only(top: NS.sm),
            child: StatusLine(text: _note!, color: NC.good, icon: Icons.check_rounded),
          ),
        const SizedBox(height: NS.md),
        for (var i = 0; i < all.length; i++)
          Reveal(
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: NS.sm),
              child: NTile(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(all[i].name, style: ntext(NT.body, w: FontWeight.w800, engraved: true)),
                          Text(all[i].builtin ? S.presetBuiltin : '', style: ntext(NT.tiny, color: NC.textDim)),
                        ],
                      ),
                    ),
                    ChipTile(
                      label: S.presetApply,
                      selected: false,
                      onTap: () {
                        widget.session.applyPreset(all[i]);
                        setState(() => _note = '${S.presetApply}: ${all[i].name}');
                      },
                    ),
                    if (!all[i].builtin) ...[
                      const SizedBox(width: NS.sm),
                      ChipTile(label: S.presetDelete, selected: false, onTap: () => _delete(all[i])),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
