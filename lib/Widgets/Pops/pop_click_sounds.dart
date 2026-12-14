import 'dart:async';

import 'package:flutter/material.dart';

import '../../Controllers/SonsSistema.dart';
import '../../Interface/launcher_pad_scope.dart';
import '../../Modelos/click_sound_preset.dart';

Future<ClickSoundPreset?> showClickSounds(
        BuildContext context, ClickSoundPreset initial) =>
    showDialog<ClickSoundPreset>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _ClickSounds(initial: initial));

class _ClickSounds extends StatefulWidget {
  const _ClickSounds({required this.initial});
  final ClickSoundPreset initial;

  @override
  State<_ClickSounds> createState() => _ClickSoundsState();
}

class _ClickSoundsState extends State<_ClickSounds> {
  late bool _useInterface = widget.initial.useInterface;
  late String _movement = widget.initial.movement;
  late String _click = widget.initial.click;

  Future<void> _choose(bool movement) async {
    final selected = movement ? _movement : _click;
    final result = await showDialog<String>(
        context: context,
        builder: (dialogContext) => LauncherPadScope(
            menu: false,
            child: AlertDialog(
                title: Text(movement ? 'Som de movimento' : 'Som de clique'),
                content: SizedBox(
                    width: 520,
                    child: SingleChildScrollView(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                      for (final sound in ClickSoundOption.options)
                        Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(children: [
                              Expanded(
                                  child: TextButton(
                                      autofocus: sound.asset == selected,
                                      onPressed: () =>
                                          Navigator.of(dialogContext)
                                              .pop(sound.asset),
                                      child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                              '${sound.asset == selected ? '✓  ' : ''}${sound.label}')))),
                              IconButton(
                                  tooltip: 'Ouvir ${sound.label}',
                                  onPressed: () => unawaited(
                                      SonsSistema.previewClickSound(
                                          sound.asset)),
                                  icon: const Icon(Icons.play_circle_outline)),
                            ])),
                    ]))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: const Text('Voltar')),
                ])));
    if (!mounted || result == null) return;
    await SonsSistema.preload(result);
    if (!mounted) return;
    setState(() {
      if (movement) {
        _movement = result;
      } else {
        _click = result;
      }
    });
  }

  Widget _sound(bool movement) {
    final sound = movement ? _movement : _click;
    return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(children: [
          Expanded(
              child: OutlinedButton(
                  onPressed: () => _choose(movement),
                  child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Align(
                          alignment: Alignment.centerLeft,
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                    movement
                                        ? 'Som de movimento'
                                        : 'Som de clique',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 6),
                                Text(ClickSoundOption.labelFor(sound)),
                              ]))))),
          const SizedBox(width: 8),
          IconButton(
              tooltip: 'Ouvir som selecionado',
              onPressed: () => unawaited(SonsSistema.previewClickSound(sound)),
              icon: const Icon(Icons.play_circle_outline)),
        ]));
  }

  @override
  Widget build(BuildContext context) => LauncherPadScope(
      menu: false,
      child: AlertDialog(
          title: const Text('Sons de cliques'),
          content: SizedBox(
              width: 540,
              child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                SwitchListTile(
                    autofocus: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Usar som da interface'),
                    subtitle: Text(_useInterface
                        ? 'Cada interface usa seus próprios sons.'
                        : 'O preset abaixo vale para todas as interfaces.'),
                    value: _useInterface,
                    onChanged: (value) =>
                        setState(() => _useInterface = value)),
                _sound(true),
                _sound(false),
                const SizedBox(height: 18),
                const Text('Confirme as opções e salve nas Configurações.',
                    style: TextStyle(fontSize: 12, color: Colors.white60)),
              ]))),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.of(context).pop(ClickSoundPreset(
                    useInterface: _useInterface,
                    movement: _movement,
                    click: _click)),
                child: const Text('Confirmar opções')),
          ]));
}

/// Nulo mantém a edição aberta; true salva e false descarta as alterações.
Future<bool?> confirmConfigExit(BuildContext context) => showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => LauncherPadScope(
        menu: false,
        child: AlertDialog(
            title: const Text('Sair das Configurações?'),
            content: const Text('Deseja salvar as alterações antes de sair?'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Sair sem salvar')),
              FilledButton(
                  autofocus: true,
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Salvar e sair')),
            ])));
