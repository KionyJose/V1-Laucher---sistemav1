import 'package:flutter/material.dart';

import '../Controllers/launcher_window_controller.dart';
import '../Modelos/IconeInicial.dart';
import '../Tela/Tela Principal/PrincipalCtrl.dart';
import '../Tela/Tela Principal/PrincipalPage.dart';

/// Renderiza a tela do launcher com dados e seleção próprios.
class LauncherStylePreview extends StatefulWidget {
  const LauncherStylePreview({
    super.key,
    required this.style,
    required this.jogos,
    required this.indice,
  });

  final String style;
  final List<IconInicial> jogos;
  final int indice;

  @override
  State<LauncherStylePreview> createState() => _LauncherStylePreviewState();
}

class _LauncherStylePreviewState extends State<LauncherStylePreview> {
  static const _area = Size(1280, 720);
  late final _controller = PrincipalCtrl.previa(
    context,
    widget.style,
    widget.jogos,
  )..selecionarJogoPrevia(widget.indice);

  @override
  void didUpdateWidget(covariant LauncherStylePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.indice != widget.indice) {
      _controller.selecionarJogoPrevia(widget.indice);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slim = _controller.slimMode;
    final areaDaTela = slim
        ? Size(_area.width,
            _area.height * LauncherWindowController.slimHeightFraction)
        : _area;
    final tela = SizedBox.fromSize(
      size: areaDaTela,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(
          size: areaDaTela,
          padding: EdgeInsets.zero,
          viewPadding: EdgeInsets.zero,
          viewInsets: EdgeInsets.zero,
        ),
        child: ScaffoldMessenger(
          child: PrincipalPage.previa(controller: _controller),
        ),
      ),
    );

    return ExcludeSemantics(
      child: ExcludeFocus(
        child: IgnorePointer(
          child: AspectRatio(
            aspectRatio: _area.aspectRatio,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: FittedBox(
                child: SizedBox.fromSize(
                  size: _area,
                  child: RepaintBoundary(
                    child: slim
                        ? ColoredBox(
                            color: const Color(0xFF172438),
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: tela,
                            ),
                          )
                        : tela,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
