// ignore_for_file: use_build_context_synchronously, file_names, deprecated_member_use
import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../Interface/contained_focus_policy.dart';
import 'package:v1_game/Class/Paad.dart';
import 'package:v1_game/Tela/Tela%20Principal/PrincipalCtrl.dart';
import 'package:v1_game/Global.dart';
import 'package:v1_game/Widgets/BarraProgressoYT.dart';
import 'package:v1_game/Widgets/LoadWid.dart';
import 'package:v1_game/Widgets/TituloGames.dart';
import 'package:v1_game/Widgets/cardGame.dart';
import 'package:v1_game/Widgets/VideoSliders.dart';
import 'package:window_manager/window_manager.dart';
import '../../Widgets/youtube_web_playback.dart';
import 'Widgets/BodyIconesJogos.dart';
import 'Widgets/BodyIconesCinema.dart';
import '../Cinema/body_cinema.dart';
import 'Widgets/BodyIconesMusica.dart';
import 'Widgets/BodyIconesJogosGrid.dart';
import 'Widgets/BodyIconesJogosModerno.dart';
import 'Widgets/body_transversal.dart';
import 'Widgets/BodyIconesLoja.dart';
import 'Widgets/bodyIconesJogosRetro.dart';
import 'Widgets/CardInfWidget.dart';
import 'Widgets/ListVideosWidget.dart';
import 'Widgets/BodySlim.dart';
import '../../Interface/gta_vi/gta_vi_body.dart';
import 'Widgets/body_futurista.dart';
import '../../Widgets/launcher_window_controls.dart';
import '../../Interface/futuristic_artwork.dart';
import '../../Interface/modern_startup_intro.dart';

class SafeCurve extends Curve {
  final Curve _inner;
  const SafeCurve(this._inner);
  @override
  double transform(double t) => _inner.transform(t.clamp(0.0, 1.0));
}

class PrincipalPage extends StatefulWidget {
  const PrincipalPage({super.key, required this.title}) : _previa = null;
  const PrincipalPage.previa({super.key, required PrincipalCtrl controller})
      : title = '',
        _previa = controller;

  final String title;
  final PrincipalCtrl? _previa;

  @override
  State<PrincipalPage> createState() => _PrincipalPageState();
}

class _PrincipalPageState extends State<PrincipalPage> with WindowListener {

  late PrincipalCtrl ctrlOff;
  // Preserva a WebView quando o fundo de Jogos muda de posição na árvore.
  final GlobalKey _videoFundoKey = GlobalKey();
  bool naTela = false;
  bool _maximizeInicialAgendado = false;
  

  @override
  void onWindowFocus() => naTela= true;

  @override
  void onWindowBlur() => naTela = false;
  
  

  @override
  Widget build(BuildContext context) {
    final previa = widget._previa;
    if (previa != null) {
      return ListenableBuilder(
        listenable: previa,
        builder: (context, child) {
          ctrlOff = previa;
          return scaffold(previa);
        },
      );
    }
    return ChangeNotifierProvider(
      create: (context) => PrincipalCtrl(context), // Cria o controlador aqui
      // dispose: (context, ctrl) => ctrl.dispose(), // Remove o controlador quando sair
      child: Consumer<PrincipalCtrl>(
        builder: (context, ctrl, child) {
          // debugPrint("object =========================");
          ctrl.ctx = context;
          ctrlOff = ctrl;
          if(ctrl.telaIniciada && !ctrl.slimMode && !_maximizeInicialAgendado){
            _maximizeInicialAgendado = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              Future.delayed(const Duration(seconds: 1), () async {
                if(!mounted || ctrl.slimMode) return;
                await windowManager.maximize();
              });
            });
          }
          return ModernStartupIntro(
            enabled: true,
            onFinished: () {
              if (!mounted || !ctrl.telaIniciada) return;
              if (ctrl.compactNavigation) {
                ctrl.focarCategoriaSlim();
                return;
              }
              if (ctrl.selectedIndexAbaGuias == 1) {
                ctrl.restaurarFocoCinema();
                return;
              }
              ctrl.keyboradEscutaNode.requestFocus();
              if (ctrl.focusNodeIcones.isNotEmpty) {
                ctrl.focusNodeIcones[ctrl.selectedIndexIcone
                    .clamp(0, ctrl.focusNodeIcones.length - 1)].requestFocus();
              }
            },
            child: scaffold(ctrl),
          );
          
          
        },
      ),
    );
  }
  scaffold(PrincipalCtrl ctrl){   
    if (ctrl.interfaceChanging) {
      final selectedGame = ctrl.listIconsInicial.isEmpty
          ? null
          : ctrl.listIconsInicial[
              ctrl.selectedIndexIcone.clamp(0, ctrl.listIconsInicial.length - 1)];
      return Scaffold(
        backgroundColor: const Color(0xFF071C24),
        body: Stack(fit: StackFit.expand, children: [
          const ColoredBox(color: Color(0xFF071C24)),
          if (selectedGame != null && selectedGame.imgStr.isNotEmpty)
            Opacity(
              opacity: .36,
              child: FuturisticArtwork(
                  image: selectedGame.imgStr, fit: BoxFit.cover),
            ),
          const DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                Color(0xB3070B18),
                Color(0x88071C24),
                Color(0xD9070B18),
              ]))),
          Center(
            child: Image.asset('assets/IconeAppV1.png',
                width: 52,
                height: 52,
                errorBuilder: (_, __, ___) => const Icon(
                    Icons.sports_esports_rounded,
                    color: Color(0xFFA9EEE4),
                    size: 48)),
          ),
        ]),
      );
    }
    if (ctrl.gtaViMode) {
      return Scaffold(
        backgroundColor: const Color(0xFF160E23),
        body: !ctrl.telaIniciada || ctrl.load
            ? const LoadingIco(color: Color(0xFFFF8FBD))
            : GtaViBody(ctrl: ctrl),
      );
    }
    if (ctrl.futuristicMode) {
      return Scaffold(
        backgroundColor: const Color(0xFF090F20),
        body: !ctrl.telaIniciada || ctrl.load
            ? const LoadingIco(color: Color(0xFFC9B9FF))
            : BodyFuturista(ctrl: ctrl),
      );
    }
    if (ctrl.slimMode) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(children: [
          !ctrl.telaIniciada || ctrl.load
              ? const LoadingIco(color: Colors.pink)
              : BodySlim(ctrl: ctrl),
          if (!ctrl.emPrevia) const LauncherWindowControls(slim: true),
        ]),
      );
    }
    if (ctrl.emPrevia) {
      return Scaffold(backgroundColor: Colors.black, body: body(ctrl));
    }
    return Scaffold(
      backgroundColor: Colors.black,
      floatingActionButton: floatBtns(),
      body: Stack(children: [Focus(
            includeSemantics: false,
            focusNode: ctrl.keyboradEscutaNode,//ctrl.focoPrincipal,
            autofocus: false,
            onKeyEvent: (_, event) => ctrl.keyPress(event),
            child: escutaPadWid(ctrl)
          ), if (!ctrl.imersaoVideos) const LauncherWindowControls()]),
    );
  }
  escutaPadWid(PrincipalCtrl ctrl){
    return Selector<Paad, String>(
      selector: (context, paad) => paad.click, // Escuta apenas click
      builder: (context, valorAtual, child) {
        
        // Aguardando o próximo frame para chamar o showDialog   if(event == "HOME" && !home){
        if(!ctrl.home){
          final revision = ctrl.interfaceRevision;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || revision != ctrl.interfaceRevision ||
                ctrl.interfaceChanging || ctrl.compactNavigation) {
              return;
            }
            ctrl.escutaPad(valorAtual);// Isso pode chamar o showDialog
          });
        }if(!ctrl.telaIniciada) return Container();
        return ctrl.load ? const LoadingIco(color: Colors.pink,)
        : body(ctrl);
      },
    );
  }

  Widget body(PrincipalCtrl ctrl) {
    final gridJogos = ctrl.cardGamesGrid && ctrl.selectedIndexAbaGuias == 0;
    final desfocarFundo = gridJogos ||
        ctrl.focusScope == ctrl.focusScopeCinema ||
        ctrl.focusScope == ctrl.focusScopeMusica ||
        ctrl.focusScope == ctrl.focusScopeLoja;
    return Stack(
      children: [
        ExcludeFocus(
          excluding: ctrl.videoAtivo && !ctrl.cardGamesModerno,
          child: Stack(
            children: [
              backGroundAnimado(ctrl),
              if (!ctrl.transversalMode && !gridJogos) cabeca(ctrl),
              desfoqueTela(desfocarFundo),
              if (gridJogos) cabeca(ctrl),
              if (ctrl.telaIniciada) bodyPageView(ctrl),
              abaGuias(ctrl),
            ],
          ),
        ),
        escurecerTela(ctrl),
        FocusScope(
          node: ctrl.focusScopePlayerVideo,
          skipTraversal: !ctrl.videoAtivo,
          onFocusChange: ctrl.focoPlayerVideoMudou,
          child: IgnorePointer(
            ignoring: !ctrl.videoAtivo,
            child: AnimatedSwitcher(
              duration: const Duration(seconds: 1),
              switchInCurve: Curves.easeInOut,
              switchOutCurve: Curves.easeInOut,
              child: ctrl.videoAtivo
                  ? videoAtivo(ctrl)
                  : const SizedBox.shrink(),
            ),
          ),
        ),
        if (ctrl.podeMontarVideos)
          VideoSliders(child: ListVideosWidget(ctrl: ctrl)),
      ],
    );
  }
  cabeca(PrincipalCtrl ctrl){
    if(ctrl.listIconsInicial.isEmpty) return Container(); 
    return TituloGames(nome: ctrlOff.listIconsInicial[ctrlOff.selectedIndexIcone].nome,imerso: ctrlOff.imersao);
  }
  
  Widget escurecerTela(PrincipalCtrl ctrl) {
    final margem = ctrl.cardGamesModerno && !ctrl.imersaoVideos
        ? MediaQuery.sizeOf(context).height * BodyIconesJogosModerno.fracaoVideos
        : 0.0;
    return IgnorePointer(
      ignoring: !ctrl.videoAtivo,
      child: AnimatedOpacity(
        opacity: ctrl.videoAtivo ? 1.0 : 0.0,
        duration: const Duration(seconds: 1),
        curve: Curves.easeInOut,
        child: Transform.scale(
          scale: ctrl.cardGamesModerno ? 1 : ctrl.scaleAnimation.value,
          child: AnimatedContainer(
            duration: const Duration(seconds: 1),
            curve: Curves.easeInOut,
            margin: EdgeInsets.only(bottom: margem),
            width: double.infinity,
            height: double.infinity,
            decoration: BoxDecoration(
              color: ctrl.imersaoVideos
                  ? Colors.black
                  : Colors.black.withOpacity(0.9),
              borderRadius: BorderRadius.circular(50),
            ),
          ),
        ),
      ),
    );
  }

  desfoqueTela(bool ativo){
    return TweenAnimationBuilder<double>(
      duration: const  Duration(seconds: 1),
      tween: Tween(begin: 0, end: ativo ? 5 : 0),
      builder: (context, blur, child) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(color: Colors.black.withOpacity(0)),
        );
      },
    );
  }

  

  Widget abaGuias(PrincipalCtrl ctrl) {
    const esquerda = 36.0;
    const margem = 13.0;
    const larguraNormal = 54.0;
    const larguraSelecionada = 162.0;
    const tamanhoBloco = larguraNormal + margem * 2;
    final larguraAbas = tamanhoBloco * (ctrl.listAbaGuias.length - 1) +
        larguraSelecionada + margem * 2;
    final largura = (MediaQuery.sizeOf(context).width - esquerda)
        .clamp(0.0, larguraAbas);
    return Positioned(
      left: esquerda,
      top: -5,
      child: SizedBox(
        height: 88,
        width: largura,
        child: FocusScope(
          node: ctrl.focusScopeAbaGuias,
          child: SingleChildScrollView(
            controller: ctrl.scrolListAbaGuias,
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < ctrl.listAbaGuias.length; i++)
                  AnimatedContainer(
                    decoration: ctrl.selectedIndexAbaGuias == i
                        ? BoxDecoration(
                            borderRadius: BorderRadius.circular(40),
                            color: Colors.black87,
                          )
                        : const BoxDecoration(),
                    margin: const EdgeInsets.symmetric(horizontal: margem),
                    width: ctrl.selectedIndexAbaGuias == i
                        ? larguraSelecionada
                        : larguraNormal,
                    duration: const Duration(milliseconds: 150),
                    child: Focus(
                      focusNode: ctrl.focusNodeAbaGuias[i],
                      onFocusChange: (hasFocus) => ctrl.onFocusChangeAbaGuias(
                          hasFocus, i, tamanho: tamanhoBloco),
                      child: btnAba(ctrl.listAbaGuias[i],
                          ctrl.selectedIndexAbaGuias == i,
                          () => ctrl.selecionarAbaGuias(i)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  btnAba(String txt, bool foco, VoidCallback onPressed){
    const sombra = Shadow(color: Colors.black,blurRadius: 4);
    List<Shadow> sombras = [sombra,sombra,sombra];
    final stilo = TextStyle(color: Colors.white,shadows: sombras,fontSize: foco ? 25 : 15);
    return MaterialButton(
      elevation: 0,
      // color: Colors.transparent,
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      child: FittedBox(child: Text(txt,style: stilo,)),
    );
  }

  



  Widget videoAtivo(PrincipalCtrl ctrl) {
    final playback = ctrl.mediaPlayback;
    if (playback == null) return const SizedBox.shrink();
    final tela = MediaQuery.sizeOf(context);
    final telaCheia = ctrl.imersaoVideos;
    final altura = tela.height * 0.70;
    final volume = ctrl.indicadorVolumeVideo;
    const duracaoExpansao = Duration(seconds: 3);
    return Align(
      alignment: Alignment.center,
      child: GestureDetector(
        onTap: ctrl.focarPlayerVideo,
        child: AnimatedContainer(
          curve: Curves.easeInOut,
          duration: duracaoExpansao,
          margin: telaCheia
              ? const EdgeInsets.all(10)
              : const EdgeInsets.only(bottom: 80),
          height: telaCheia ? tela.height : altura,
          width: telaCheia ? tela.width * 0.935 : altura * 1.74,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(50),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              YoutubeWebVideo(
                key: ObjectKey(playback),
                playback: playback,
              ),
              if (ctrl.videoErro case final erro?)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(erro, textAlign: TextAlign.center),
                  ),
                ),
              if (ctrl.videoCarregando)
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.black.withOpacity(0.85),
                        Colors.black.withOpacity(0.95),
                      ],
                    ),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _LoadingCircular(),
                        const SizedBox(height: 30),
                        _LoadingTexto(),
                        const SizedBox(height: 15),
                        _LoadingPontos(),
                      ],
                    ),
                  ),
                ),
              if (ctrl.duracaoTotal > Duration.zero)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: AnimatedContainer(
                    duration: duracaoExpansao,
                    curve: Curves.easeInOut,
                    margin: EdgeInsets.only(bottom: telaCheia ? 5 : 40),
                    height: tela.height * 0.015,
                    child: BarraProgressoYT(
                      duracaoTotal: ctrl.duracaoTotal,
                      duracaoInicial: ctrl.duracaoAtual,
                    ),
                  ),
                ),
              Positioned(
                top: 24,
                right: 24,
                child: IgnorePointer(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    reverseDuration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    child: volume == null
                        ? const SizedBox.shrink()
                        : Semantics(
                            label: 'Volume',
                            value: '$volume%',
                            excludeSemantics: true,
                            child: Container(
                              width: 58,
                              height: 58,
                              padding: const EdgeInsets.all(8),
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(color: Colors.black38, blurRadius: 12),
                                ],
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '$volume',
                                  style: const TextStyle(
                                    color: Color(0xFF08743E),
                                    fontSize: 26,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  

  bodyPageView(PrincipalCtrl ctrl){
    double tamanhoBloco = 120;
    final jogosPage = ctrl.cardGamesGrid
        ? gridAnimado(ctrl, tamanhoBloco)
        : ctrl.transversalMode
            ? BodyTransversal(ctrl: ctrl)
        : !ctrl.cardGamesGrid && ctrl.cardGamesModerno
            ? BodyIconesJogosModerno(
                ctrl: ctrl,
                tamanhoBloco: tamanhoBloco,
              )
            : !ctrl.cardGamesGrid && ctrl.cardGamesRetro
                ? BodyIconesJogosRetro(
                    ctrl: ctrl,
                    tamanhoBloco: tamanhoBloco,
                  )
                : BodyIconesJogos(
                    ctrl: ctrl,
                    tamanhoBloco: tamanhoBloco,
                    cardAnimado: (ctrl, index, tamanho) => cardAnimado(ctrl, index, tamanho: tamanho),
                    cardAnimadoAdd: (ctrl, index) => cardAnimadoAdd(ctrl, index),
                  );
    if (ctrl.emPrevia) return jogosPage;
    return FocusTraversalGroup(
      // A troca do fundo e a remoção dos vídeos alteram os filhos da pilha.
      key: const ValueKey('abas-principais'),
      policy: ContainedFocusPolicy(),
      child: PageView(
        controller: ctrl.bodyCtrl,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          jogosPage,
          // Aba Cinema: o catálogo em mosaico (lib/Tela/Cinema) ou a grade
          // de canais de sempre. Quem escolhe é o interruptor "Cinema:
          // catálogo de filmes" das Configurações; as duas telas continuam
          // inteiras, nenhuma foi substituída.
          configSistema.cinemaCatalogo
              ? BodyCinema(ctrl: ctrl)
              : BodyIconesCinema(ctrl: ctrl, tamanhoBloco: tamanhoBloco),
          BodyIconesMusica(ctrl: ctrl, tamanhoBloco: tamanhoBloco),
          BodyIconesLoja(ctrl: ctrl, tamanhoBloco: tamanhoBloco),
        ],
      ),
    );
  }

  gridAnimado(PrincipalCtrl ctrl, double tamanhoBloco){
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: const SafeCurve(Curves.easeOutBack),
      switchOutCurve: const SafeCurve(Curves.easeIn),
      transitionBuilder: (child, animation) {
        // Detect child by key to decide zoom direction: cardInf should zoom in.
        final isCardInf = child.key == const ValueKey('cardInf');
        final begin = isCardInf ? 0.75 : 1.0; // cardInf: small -> 1.0 (zoom in); grid: normal -> shrink
        final end = isCardInf ? 1.0 : 0.9;
        final scaleAnim = Tween<double>(begin: begin, end: end)
            .animate(CurvedAnimation(parent: animation, curve: const SafeCurve(Curves.easeOut)));
        return FadeTransition(
          opacity: animation.drive(Tween(begin: 0.0, end: 1.0).chain(CurveTween(curve: const SafeCurve(Curves.linear)))),
          child: ScaleTransition(
            scale: scaleAnim,
            child: child,
          ),
        );
      },
      child: !ctrl.cardInf ? KeyedSubtree(key: const ValueKey('grid'), child: BodyIconesJogosGrid(ctrl: ctrl, tamanhoBloco: tamanhoBloco))
                          : KeyedSubtree(key: const ValueKey('cardInf'), child: CardInfWidget(ctrl: ctrl)),
    );
  }

  

  

  botaoTag(String str){
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: Colors.white54,
        borderRadius: BorderRadius.circular(5)
      ),
      child: MaterialButton(
        onPressed: (){

        },
        child: Text(str,style: const TextStyle(color: Colors.brown),),
      ),
    );
  }

  

  

  cardAnimado(PrincipalCtrl ctrl,int index,{double tamanho = 0}){
    return MouseRegion(
      onEnter: (event) {
        if(ctrl.mouseBloqueado) return;
        ctrl.mouseDentro(index,tamanho);
      },
      onExit: (value) {
        if(ctrl.mouseBloqueado) return;
        ctrl.mouseFora(index,tamanho);
      },
      child: CardGame(
        iconInitial: ctrl.listIconsInicial[index],
        focus: ctrl.selectedIndexIcone == index,
        imersao: ctrl.imersao,
      ),
    );
  }
  cardAnimadoAdd(PrincipalCtrl ctrl, int index){
    final ImageProvider<Object> imagem;
    if (ctrl.emPrevia) {
      imagem = const AssetImage('assets/BGICOdefault.png');
    } else {
      imagem = FileImage(File('${assetsPath}BGICOdefault.png'));
    }
    return AnimatedContainer(
      constraints: const BoxConstraints(
        minHeight: 175,
        minWidth: 175,
      ),
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: LinearGradient(
          colors: [
            Colors.pinkAccent.withOpacity(1.0),
            Colors.blue.withOpacity(1.0),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.pink,
            offset: const Offset(-2, 0),
            blurRadius: ctrl.selectedIndexIcone == index ? 30 : 10,
          ),
          BoxShadow(
            color: Colors.blue,
            offset: const Offset(2, 0),
            blurRadius: ctrl.selectedIndexIcone == index ? 30 : 10,
          ),
        ],
      ),
      child: MouseRegion(
        onEnter: (event) {
          // onHover(index, true);
        },
        onExit: (value) {
          // onHover(index, false);
        },
        child: AnimatedContainer(
          width: MediaQuery.of(context).size.width * 0.12 ,
          height: MediaQuery.of(context).size.width * 0.12,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            color: const Color(0xFF000515),
          ),
          duration: const Duration(milliseconds: 100),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: Container(
              decoration:  BoxDecoration(
                image: DecorationImage(
                  fit: BoxFit.cover,
                  image: imagem,
              ),),
              height: 200,
              width: 135,
              child: const FittedBox(child: Icon(Icons.add,color: Colors.white,))
              )
          ),
        ),
      ),
    );
  }

  floatBtns(){
    return const SizedBox.shrink();
    // return  Row(
    //   mainAxisAlignment: MainAxisAlignment.end,
    //   children: [
    //     Text("Desenvolvido por: @KionyJose",style: TextStyle(color: Colors.yellowAccent.withOpacity(0.2)),)
    //   ],
    // );
  }
  

  Widget backGroundAnimado(PrincipalCtrl ctrl) {
    final video = AnimatedOpacity(
      key: _videoFundoKey,
      opacity: ctrl.showBgVideo ? 1.0 : .01,
      duration: const Duration(seconds: 1),
      child: SizedBox.expand(
        child: ctrl.bgPlayback == null
            ? const SizedBox.expand()
            : YoutubeWebVideo(
                key: ObjectKey(ctrl.bgPlayback),
                playback: ctrl.bgPlayback!,
                fit: BoxFit.cover,
              ),
      ),
    );

    if (ctrl.interfacePrincipal &&
        ctrl.selectedIndexAbaGuias == 0 &&
        ctrl.listIconsInicial.isNotEmpty) {
      final indice = ctrl.selectedIndexIcone.clamp(
        0,
        ctrl.listIconsInicial.length - 1,
      );
      return _FundoPrincipal(
        indice: indice,
        caminho: ctrl.listIconsInicial[indice].imgStr,
        escala: ctrl.scaleAnimation,
        video: video,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Colors.black),
        AnimatedOpacity(
          opacity: ctrl.showNewImage ? 1.0 : 0.0,
          duration: ctrl.showNewImage
              ? const Duration(seconds: 1)
              : const Duration(milliseconds: 350),
          child: ScaleTransition(
            scale: ctrl.selectedIndexAbaGuias == 3
                ? const AlwaysStoppedAnimation(1.0)
                : ctrl.scaleAnimation,
            child: DecoratedBox(
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: _arquivoFundo(ctrl.imgFundoStr),
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
          ),
        ),
        video,
      ],
    );
  }
}

ImageProvider<Object> _arquivoFundo(String caminho) {
  if (caminho.isNotEmpty) {
    final arquivo = File(caminho);
    if (arquivo.existsSync()) return FileImage(arquivo);
  }
  final fundo = File('${assetsPath}BGdefault.jpeg');
  if (fundo.existsSync()) return FileImage(fundo);
  return const AssetImage('assets/BGdefault.jpeg');
}

class _FundoPrincipal extends StatefulWidget {
  const _FundoPrincipal({
    required this.indice,
    required this.caminho,
    required this.escala,
    required this.video,
  });

  final int indice;
  final String caminho;
  final Animation<double> escala;
  final Widget video;

  @override
  State<_FundoPrincipal> createState() => _FundoPrincipalState();
}

class _FundoPrincipalState extends State<_FundoPrincipal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _cobertura = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..addStatusListener(_aoMudarEstadoDaCobertura);
  late ImageProvider<Object> _imagemVisivel = _arquivoFundo(widget.caminho);
  Timer? _espera;

  @override
  void didUpdateWidget(covariant _FundoPrincipal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.indice != widget.indice) {
      _espera?.cancel();
      _espera = Timer(const Duration(milliseconds: 700), _revelarFundo);
      if (_cobertura.status != AnimationStatus.forward &&
          !_cobertura.isCompleted) {
        _cobertura.animateTo(
          1.0,
          duration: const Duration(milliseconds: 117),
          curve: Curves.easeInOutCubic,
        );
      }
    } else if (oldWidget.caminho != widget.caminho) {
      if (_espera == null) {
        _imagemVisivel = _arquivoFundo(widget.caminho);
      } else {
        _revelarFundo();
      }
    }
  }

  void _aoMudarEstadoDaCobertura(AnimationStatus estado) {
    if (estado == AnimationStatus.completed) _revelarFundo();
  }

  Future<void> _revelarFundo() async {
    final espera = _espera;
    if (espera == null || espera.isActive || !_cobertura.isCompleted) return;

    final caminho = widget.caminho;
    var imagem = _arquivoFundo(caminho);
    await precacheImage(imagem, context, onError: (erro, pilha) {
      imagem = _arquivoFundo('');
    });
    if (!mounted || _espera != espera || widget.caminho != caminho) return;

    // Troca a arte com a camada preta cobrindo todo o fundo.
    _espera = null;
    setState(() => _imagemVisivel = imagem);
    _cobertura.animateBack(0.0, curve: Curves.easeInOutCubic);
  }

  @override
  void dispose() {
    _espera?.cancel();
    _cobertura.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Colors.black),
        ScaleTransition(
          scale: widget.escala,
          child: Image(
            image: _imagemVisivel,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
            errorBuilder: (context, erro, pilha) =>
                const ColoredBox(color: Colors.black),
          ),
        ),
        widget.video,
        IgnorePointer(
          child: FadeTransition(
            opacity: _cobertura,
            child: const ColoredBox(color: Colors.black),
          ),
        ),
      ],
    );
  }
}

// Widgets de Loading Animado
class _LoadingCircular extends StatefulWidget {
  @override
  State<_LoadingCircular> createState() => _LoadingCircularState();
}

class _LoadingCircularState extends State<_LoadingCircular> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.scale(
          scale: 0.8 + (_controller.value * 0.3),
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: SweepGradient(
                colors: [
                  Colors.red,
                  Colors.red.withOpacity(0.1),
                ],
                stops: [_controller.value, _controller.value],
                transform: GradientRotation(_controller.value * 6.28),
              ),
            ),
            child: Center(
              child: Container(
                width: 90,
                height: 90,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.red,
                  size: 50,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LoadingTexto extends StatefulWidget {
  @override
  State<_LoadingTexto> createState() => _LoadingTextoState();
}

class _LoadingTextoState extends State<_LoadingTexto> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: 0.5 + (_controller.value * 0.5),
          child: const Text(
            'Carregando vídeo...',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w500,
              letterSpacing: 1.2,
            ),
          ),
        );
      },
    );
  }
}

class _LoadingPontos extends StatefulWidget {
  @override
  State<_LoadingPontos> createState() => _LoadingPontosState();
}

class _LoadingPontosState extends State<_LoadingPontos> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        int activeDot = (_controller.value * 3).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (index) {
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 5),
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: index <= activeDot 
                    ? Colors.red 
                    : Colors.white.withOpacity(0.3),
              ),
            );
          }),
        );
      },
    );
  }
}


