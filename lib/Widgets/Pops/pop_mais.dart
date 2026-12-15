import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../Controllers/JanelaCtrl.dart';
import '../../Interface/futuristic_material.dart';
import '../../Interface/game_launch_overlay.dart';
import '../../Interface/launcher_more_grid.dart';
import '../../System/windows_store_shortcuts.dart';

class PopMais {
  static Future<String> mais(BuildContext context,
      {bool futuristic = false}) async {
    final scene = futuristic ? await GlassScene.capture() : null;
    if (!context.mounted) {
      scene?.dispose();
      return '';
    }
    try {
      final route = DialogRoute<Object>(
        context: context,
        barrierColor:
            futuristic ? const Color(0x800B0915) : Colors.black54,
        builder: (_) => LauncherMoreGrid(
          scene: scene,
          futuristic: futuristic,
        ),
      );
      final result =
          await Navigator.of(context, rootNavigator: true).push(route);
      // RawImage remains mounted during the route's exit animation.
      await route.completed;
      if (result is WindowsStore && context.mounted) {
        try {
          await _abrirLoja(context, result);
        } catch (erro) {
          debugPrint('Não foi possível abrir ${result.name}: $erro');
          if (context.mounted) {
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
              content: Text('Não foi possível abrir ${result.name}.'),
            ));
          }
        }
        return '';
      }
      return result is String ? result : '';
    } finally {
      scene?.dispose();
    }
  }

  static Future<void> _abrirLoja(BuildContext context, WindowsStore loja) async {
    final janela = context.read<JanelaCtrl>();
    final animacao = GameLaunchOverlay.show(context, name: loja.name);
    try {
      final animacaoExibida = await Future.any([
        animacao.waitBeforeGame().then((_) => true),
        animacao.completed.then((_) => false),
      ]);
      if (!context.mounted || !animacaoExibida) return;

      await janela.abrirAplicativoExterno(
        () async {
          await loja.open();
          animacao.markStarted();
        },
        encerrarEspera: animacao.completed,
      );
    } finally {
      await animacao.dispose();
    }
  }
}
