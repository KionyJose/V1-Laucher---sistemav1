// ignore_for_file: file_names

import 'dart:async';

import 'package:flutter/material.dart';

import '../PrincipalCtrl.dart';

class ListVideosWidget extends StatefulWidget {
  const ListVideosWidget({super.key, required this.ctrl});

  final PrincipalCtrl ctrl;

  @override
  State<ListVideosWidget> createState() => _ListVideosWidgetState();
}

class _ListVideosWidgetState extends State<ListVideosWidget> {
  Timer? _autoplay;
  PrincipalCtrl get ctrl => widget.ctrl;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _autoplay?.cancel();
    final rota = ModalRoute.of(context);
    _autoplay = Timer.periodic(const Duration(seconds: 4), (_) {
      final paginas = ctrl.paginasVideos;
      if (rota?.isCurrent == false ||
          !ctrl.exibirVideos ||
          ctrl.mouseBloqueado ||
          ctrl.videoAtivo ||
          ctrl.focusScopeVideos.hasFocus ||
          paginas.positions.length != 1 ||
          paginas.position.isScrollingNotifier.value) {
        return;
      }
      ctrl.mudarPaginaVideos(1);
    });
  }

  @override
  void dispose() {
    _autoplay?.cancel();
    super.dispose();
  }

  Widget _card(int indice, bool destacado, VoidCallback onTap) {
    final capa = ctrl.videosYT[indice].capaG;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white12,
          borderRadius: BorderRadius.circular(25),
          image: capa.isEmpty
              ? null
              : DecorationImage(
                  opacity: 0.9,
                  image: NetworkImage(capa),
                  fit: BoxFit.cover,
                ),
          border:
              destacado ? Border.all(color: Colors.blueAccent, width: 3) : null,
        ),
        child: const Center(
          child: Icon(
            Icons.play_circle_fill,
            size: 60,
            color: Colors.white70,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final videos = ctrl.videosYT;
    if (videos.isEmpty) return const SizedBox.shrink();

    final comFoco = ctrl.focusScopeVideos.hasFocus;
    final ampliar = comFoco && !ctrl.videoAtivo;
    final visivel = ctrl.exibirVideos;
    final paginas = ctrl.controladorPaginasVideos(ampliar: ampliar);
    final selecionado = ctrl.selectedIndexVideo.clamp(0, videos.length - 1);
    final altura = MediaQuery.sizeOf(context).height;
    const sombra = Shadow(color: Colors.black, blurRadius: 10);
    return AnimatedOpacity(
      opacity: visivel ? 1 : 0,
      duration: const Duration(seconds: 2),
      curve: Curves.easeInOut,
      child: IgnorePointer(
        ignoring: !visivel,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: FocusScope(
            node: ctrl.focusScopeVideos,
            skipTraversal: !visivel,
            descendantsAreTraversable: visivel,
            onFocusChange: ctrl.focoNavegadorVideosMudou,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedOpacity(
                  opacity: ampliar ? 1 : 0,
                  duration: const Duration(milliseconds: 300),
                  child: SizedBox(
                    height: altura * 0.03,
                    child: FittedBox(
                      child: Text(
                        videos[selecionado].titulo,
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          shadows: [sombra, sombra],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 100),
                  width: double.infinity,
                  height: altura * paginas.viewportFraction,
                  child: videos.length == 1
                      ? FractionallySizedBox(
                          widthFactor: paginas.viewportFraction,
                          child: _card(0, comFoco, () {
                            unawaited(ctrl.abrirVideoPrincipal(0));
                          }),
                        )
                      : PageView.builder(
                          key: ObjectKey(videos),
                          controller: paginas,
                          onPageChanged: ctrl.paginaVideosMudou,
                          itemBuilder: (_, pagina) {
                            final indice =
                                (pagina - PrincipalCtrl.paginaInicialVideos) %
                                    videos.length;
                            return ListenableBuilder(
                              listenable: paginas,
                              child: _card(
                                indice,
                                comFoco &&
                                    pagina == ctrl.paginaSelecionadaVideos,
                                () {
                                  if (ctrl.mouseBloqueado ||
                                      ctrl.imersaoVideos ||
                                      paginas.positions.length != 1) {
                                    return;
                                  }
                                  paginas.jumpToPage(pagina);
                                  unawaited(ctrl.abrirVideoPrincipal(indice));
                                },
                              ),
                              builder: (_, card) {
                                final centro = paginas.positions.length == 1
                                    ? paginas.page ??
                                        ctrl.paginaSelecionadaVideos
                                    : ctrl.paginaSelecionadaVideos;
                                final distancia = centro - pagina;
                                final fator = (1 - distancia.abs() * 0.30)
                                    .clamp(0.0, 1.0);
                                return Transform.scale(
                                  alignment: distancia > 0
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  scale: Curves.easeOut.transform(fator),
                                  child: card,
                                );
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
