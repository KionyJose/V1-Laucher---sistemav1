import '../../Class/game_video_tags.dart';
// ignore_for_file: file_names, use_build_context_synchronously

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:v1_game/Bando%20de%20Dados/MediaCatalogo.dart';
import 'package:v1_game/Class/TickerProvider.dart';
import 'package:v1_game/Class/WebScrap.dart';
import 'package:v1_game/Controllers/JanelaCtrl.dart';
import 'package:v1_game/Controllers/MovimentoSistema.dart';
import 'package:v1_game/Controllers/NavWebCtrl.dart';
import 'package:v1_game/Controllers/SonsSistema.dart';
import 'package:v1_game/Global.dart';
import 'package:v1_game/Modelos/MediaCanal.dart';
import 'package:v1_game/Modelos/JogoBuscado.dart';
import 'package:v1_game/Modelos/NoticiaGame.dart';
import 'package:v1_game/Modelos/videoYT.dart';
import 'package:v1_game/Tela/games_busca.dart/games_busca_tela.dart';
import '../../Widgets/youtube_web_playback.dart';
import 'package:v1_game/Widgets/Pops/pop_config.dart';
import 'package:v1_game/Widgets/Pops/pop_mais.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../../Bando de Dados/db.dart';
import '../../Class/Paad.dart';
import '../../Modelos/IconeInicial.dart';
import '../SeletorImagens/SeletorImagens.dart';
import '../../Widgets/Pops/Pops.dart';
import '../../Interface/launcher_routes.dart';
import '../../Interface/game_launch_overlay.dart';
import '../../Interface/futuristic_game_feed.dart';
import '../../Downloads/downloads_tela.dart';
import '../../Downloads/installed_game_library.dart';
import '../Descobrir/descobrir_tela.dart';
import '../../Widgets/Pops/pop_interfaces.dart';
import 'package:loja_feature/loja_feature.dart';
import '../../Controllers/slim_mode_config_controller.dart';
import '../../Interface/launcher_menu.dart';

class PrincipalCtrl with ChangeNotifier{
  
  DB db = DB();  
  bool _disposed = false;
  final String? _estiloPrevia;
  bool get emPrevia => _estiloPrevia != null;
  bool get slimMode => emPrevia
      ? _estiloPrevia == 'slim'
      : SlimModeConfigController.active.value;

  /// Modos de apresentação — **campos**, não leituras diretas da configuração.
  ///
  /// Trocar de corpo precisa acontecer dentro da transição de
  /// [aplicarModoInterface], que desmonta o corpo antigo em um quadro e monta
  /// o novo no seguinte. Todos os corpos anexam o mesmo `focusScopeIcones`, e
  /// é essa separação em dois quadros que evita o conflito.
  ///
  /// Como getters de `configSistema.viewType`, estes dois furavam a transição:
  /// a tela de configurações grava o `viewType` **antes** de a interface ser
  /// aplicada, e qualquer reconstrução nesse intervalo — fechar o diálogo já
  /// basta — trocava o corpo fora da janela protegida. Era o caminho da tela
  /// preta ao sair de Principal para Transversal.
  bool futuristicMode = false;
  bool gtaViMode = false;
  bool transversalMode = false;
  bool compactNavigation = false;
  bool get interfacePrincipal =>
      !compactNavigation &&
      !transversalMode &&
      !cardGamesGrid &&
      !cardGamesModerno &&
      !cardGamesRetro;

  /// Recalcula todos os modos a partir da configuração atual.
  ///
  /// Único lugar que decide qual corpo aparece. Quem muda a apresentação
  /// chama isto de dentro da transição, nunca direto da tela.
  void _recalcularModos({bool? forcarGrid}) {
    final estilo = _estiloPrevia ?? configSistema.viewType;
    final grid = forcarGrid ?? (estilo == 'grid');
    cardGamesGrid = !slimMode && grid;
    // O Grid anula os demais: com o SELECT ele é forçado por cima de um
    // `viewType` que continua sendo "moderno" ou "retro", e dois modos
    // valendo ao mesmo tempo confundem quem lê esses campos.
    cardGamesModerno =
        !slimMode && !cardGamesGrid && estilo == 'moderno';
    cardGamesRetro =
        !slimMode && !cardGamesGrid && estilo == 'retro';
    futuristicMode = !slimMode && estilo == 'futurista';
    transversalMode =
        !slimMode && !cardGamesGrid && estilo == 'transversal';
    gtaViMode = !slimMode && !cardGamesGrid && estilo == 'gta_vi';
    compactNavigation = slimMode || futuristicMode || gtaViMode;
  }
  bool interfaceChanging = false;
  int interfaceRevision = 0;
  void _compactMoveSound() => futuristicMode
      ? SonsSistema.futuristicMove() : SonsSistema.slimMove();
  bool _slimOpening = false;
  Future<void> Function()? abrirDetalhesFuturista;
  VoidCallback? restaurarFocoGta;
  bool _slimMenuOpen = false;
  late BuildContext ctx;
  attTela() {
    if(_disposed) return;
    notifyListeners();
  }
  List<IconInicial> listIconsInicial = [];
  FocusNode keyboradEscutaNode = FocusNode();

  late List<FocusNode> focusNodeCardInf = [FocusNode(),FocusNode()];
  late List<FocusNode> focusNodeIcones; 
  late List<FocusNode> focusNodeMusica; 
  late List<FocusNode> focusNodeCinema; 
  late List<FocusNode> focusNodeLoja; 
  late List<FocusNode> focusNodeAbaGuias;  
  List<FocusNode> focusNodeVideos = [];
  List<FocusNode> focusNodeNoticias = [];
  
  static const paginaInicialVideos = 10000;
  int paginaSelecionadaVideos = paginaInicialVideos;
  final _paginasVideos = PageController(
    initialPage: paginaInicialVideos,
    viewportFraction: 0.20,
    keepPage: false,
  );
  final _paginasVideosAmpliadas = PageController(
    initialPage: paginaInicialVideos,
    viewportFraction: 0.27,
    keepPage: false,
  );
  PageController get paginasVideos => _paginasVideosAmpliadas.hasClients
      ? _paginasVideosAmpliadas
      : _paginasVideos;
  PageController controladorPaginasVideos({required bool ampliar}) =>
      ampliar ? _paginasVideosAmpliadas : _paginasVideos;
  
  // Callback para abrir notícia no Widget
  void Function(NoticiaGame)? abrirNoticiaCallback;

  /// Comandos do Pad da aba Cinema, enquanto a tela de catálogo está montada.
  /// Devolve `true` quando ela consumiu o evento; `false` devolve o comando
  /// ao fluxo antigo — é assim que a coluna de canais continua abrindo
  /// streaming e editando cartões sem código duplicado. Nulo com a tela
  /// antiga (`BodyIconesCinema`), que não precisa de desvio nenhum.
  bool Function(String evento)? cinemaPadHandler;
  VoidCallback? cinemaRestaurarFoco;

  void restaurarFocoCinema() {
    if (_disposed || !stateTela || interfaceChanging || selectedIndexAbaGuias != 1) return;
    focusScope = focusScopeCinema;
    final restaurar = cinemaRestaurarFoco;
    if (restaurar != null) {
      restaurar();
    } else if (focusNodeCinema.isNotEmpty) {
      focusNodeCinema[selectedIndexCinema.clamp(0, focusNodeCinema.length - 1)]
          .requestFocus();
    } else {
      focusScopeCinema.requestFocus();
    }
  }
  // Controle de popup de notícia — recebe eventos de gamepad enquanto aberto
  NoticiaGame? noticiaPopupAberta;
  VoidCallback? fecharNoticiaPopup;

  FocusScopeNode focusScope = FocusScopeNode();
  
  FocusScopeNode focusScopeMusica = FocusScopeNode();
  FocusScopeNode focusScopeCinema = FocusScopeNode();
  FocusScopeNode focusScopeLoja = FocusScopeNode();
  FocusScopeNode focusScopeAbaGuias = FocusScopeNode();
  FocusScopeNode focusScopeIcones = FocusScopeNode();
  FocusScopeNode focusScopeVideos = FocusScopeNode();
  final focusScopePlayerVideo = FocusScopeNode(debugLabel: 'Player de vídeo');
  FocusScopeNode? _escopoAntesDosVideos;
  FocusScopeNode focusScopeCardInf = FocusScopeNode();
  FocusScopeNode focusScopeNoticias = FocusScopeNode();
  

  ScrollController scrolListIcones = ScrollController();  
  ScrollController scrolListAbaGuias = ScrollController();
  int selectedIndexCardInfo = 0;
  int selectedIndexIcone = 0;
  int selectedIndexVideo = 0;
  int selectedIndexCinema = 0;
  int selectedIndexAbaGuias = 0;
  int _revisaoAba = 0;
  int selectedIndexMusica = 0;
  int selectedIndexLoja = 0;
  int selectedIndexNoticia = 0;
  int cinemaScrollTopRequest = 0;
  int musicaScrollTopRequest = 0;

  // final ValueNotifier<int> selectedIndexNotifier = ValueNotifier<int>(0);
  Timer? timerLoadVideos;
  Timer? timerFundoCard;
  Timer? timerImersao;

  bool cardInf = false;
  bool cardGamesGrid = false;
  bool cardGamesModerno = false;
  bool cardGamesRetro = false;
  bool imersao = false;
  bool imersaoVideos = false;
  bool gameIniciado = false;
  bool videoAtivo = false;
  bool videoCarregando = false;  
  bool stateTela = true;
  bool telaIniciada = false;
  bool videosCarregados = false;
  bool showNewImage = false;
  bool showBgVideo = false;
  int _fundoCardVersao = 0;
  String imgFundoStr = "";
  bool home = true;
  bool load = false;
  List<VideoYT> videosYT= [];
  List<NoticiaGame> noticias = []; 
  bool loadingNoticias = false;
  bool get mouseBloqueado => load || gameIniciado || !stateTela;
  

  PageController bodyCtrl = PageController();

  YoutubeWebPlayback? mediaPlayback;
  YoutubeWebPlayback? bgPlayback;
  String? videoErro;
  VideoYT? _videoEmReproducao;
  double _volumeVideo = 100;
  Timer? _ocultarIndicadorVolumeVideo;
  int? get indicadorVolumeVideo =>
      _ocultarIndicadorVolumeVideo == null ? null : _volumeVideo.round();
  DateTime? _ultimoAjusteVolumeVideo;
  VoidCallback? _removerRotaPadVideos;

  void _pararVideoPrincipal() {
    final playback = mediaPlayback;
    mediaPlayback = null;
    _videoEmReproducao = null;
    _ocultarIndicadorVolumeVideo?.cancel();
    _ocultarIndicadorVolumeVideo = null;
    playback?.removeListener(_videoPrincipalMudou);
    playback?.pause();
    playback?.dispose();
  }

  void _pararVideoFundo() {
    final playback = bgPlayback;
    bgPlayback = null;
    playback?.removeListener(_videoFundoMudou);
    playback?.dispose();
  }

  void _videoPrincipalMudou() {
    final playback = mediaPlayback;
    if (_disposed || playback == null) return;
    duracaoAtual = playback.position;
    duracaoTotal = playback.duration;
    videoCarregando = !playback.ready && playback.error == null;
    videoErro = playback.error;
    attTela();
  }

  Future<void> abrirVideoPrincipal(int indice) async {
    if (_disposed || mouseBloqueado || imersaoVideos ||
        indice < 0 || indice >= videosYT.length) {
      return;
    }
    _lembrarEscopoAntesDosVideos();
    selectedIndexVideo = indice;
    final video = videosYT[indice];
    if (identical(video, _videoEmReproducao) && mediaPlayback?.error == null) {
      focarPlayerVideo();
      return;
    }
    _pararVideoPrincipal();
    final playback = YoutubeWebPlayback(VideoId(video.url).value);
    _videoEmReproducao = video;
    mediaPlayback = playback;
    playback.setVolume(_volumeVideo);
    videoAtivo = true;
    videoCarregando = true;
    videoErro = null;
    duracaoTotal = Duration.zero;
    duracaoAtual = Duration.zero;
    playback.addListener(_videoPrincipalMudou);
    focarPlayerVideo();
    await playback.initialize();
  }

  void _videoFundoMudou() {
    final playback = bgPlayback;
    if (_disposed || playback == null) return;
    final visible = playback.started && playback.error == null;
    // O primeiro aviso monta a WebView; depois só redesenha ao mudar a imagem.
    if (showBgVideo != visible || !playback.started) {
      showBgVideo = visible;
      showNewImage = !visible;
      attTela();
    }
  }
  List<String> tagVideo = List.of(GameVideoTags.values);
  
  List<String> listAbaGuias= ["Games","Cinema","Musica","Loja"];
  static const List<LojaGame> _todasLojas = [
    LojaGame(nome: 'Descobrir', subtitulo: 'Grade de jogos dentro do launcher', url: 'https://store.steampowered.com', descobrir: true, cor: Color(0xFF6D3BC7), icone: Icons.explore_rounded, logo: 'assets/Lojas/descobrir.png'),
    LojaGame(nome: 'Loja Interna', subtitulo: 'Catálogo, trailers e downloads no launcher', url: '', interna: true, cor: Color(0xFF8B7CFF), icone: Icons.storefront_rounded, logo: 'assets/Lojas/interna.png'),
    LojaGame(nome: 'GOG', subtitulo: 'Clássicos e DRM-free', url: 'https://www.gog.com', cor: Color(0xFF6D42C7), icone: Icons.extension_rounded, logo: 'assets/Lojas/gog.png'),
    LojaGame(nome: 'Steam', subtitulo: 'Abre no navegador', url: 'https://store.steampowered.com', cor: Color(0xFF1B5C8F), icone: Icons.sports_esports_rounded, logo: 'assets/Lojas/steam.png'),
    LojaGame(nome: 'Epic', subtitulo: 'Jogos grátis e lançamentos', url: 'https://store.epicgames.com/pt-BR', cor: Color(0xFF2A2A2A), icone: Icons.bolt_rounded, logo: 'assets/Lojas/epic.png'),
    LojaGame(nome: 'Microsoft', subtitulo: 'Xbox, Game Pass e PC', url: 'https://www.xbox.com/pt-br/games', cor: Color(0xFF107C10), icone: Icons.grid_view_rounded, logo: 'assets/Lojas/microsoft.png'),
    LojaGame(nome: 'EA', subtitulo: 'EA app e franquias esportivas', url: 'https://www.ea.com/games', cor: Color(0xFFFF3B30), icone: Icons.blur_circular_rounded, logo: 'assets/Lojas/ea.png'),
    LojaGame(nome: 'Ubisoft', subtitulo: 'Ubisoft Store e Connect', url: 'https://store.ubisoft.com', cor: Color(0xFF0078D7), icone: Icons.radar_rounded, logo: 'assets/Lojas/ubisoft.png'),
    LojaGame(nome: 'Blizzard', subtitulo: 'Battle.net e jogos Blizzard', url: 'https://shop.battle.net', cor: Color(0xFF00AEEF), icone: Icons.ac_unit_rounded, logo: 'assets/Lojas/blizzard.png'),
    LojaGame(nome: 'itch.io', subtitulo: 'Indies, game jams e pague quanto quiser', url: 'https://itch.io', cor: Color(0xFFFA5C5C), icone: Icons.favorite_rounded, logo: 'assets/Lojas/itchio.png'),
    LojaGame(nome: 'Mods', subtitulo: 'Mods, patches e conteúdo da comunidade', url: 'https://www.moddb.com', cor: Color(0xFF7A4F22), icone: Icons.construction_rounded, logo: 'assets/Lojas/moddb.png'),
  ];

  /// Sem a loja interna disponível nesta build, o card nem aparece — não
  /// adianta mostrar um atalho pra uma tela que só vai recusar abrir.
  List<LojaGame> listLojas = lojaInternaDisponivel
      ? _todasLojas
      : _todasLojas.where((loja) => !loja.interna).toList();
  static String cine = "Cine";
  static String musc = "Musc";
  static String loja = "Loja";
  static String gridItem = "GridItem";
  
  List<MediaCanal> listCinema = [];
  List<MediaCanal> listMusica = [];
  List<List<VideoYT>> videosIndexYT = [];
  Duration duracaoTotal = Duration.zero;
  Duration duracaoAtual = Duration.zero;
  
  late AnimationController ctrlAnimeBgFundo;
  late Animation<double> scaleAnimation;
  // late Notificacao notf;

  PrincipalCtrl(this.ctx) : _estiloPrevia = null {
    // Antes de qualquer construção: sem isto o primeiro quadro desenharia o
    // corpo errado e a troca viria depois, fora da transição.
    _recalcularModos();
    InstalledGameLibrary.changes.addListener(_onInstalledGamesChanged);
    SlimModeConfigController.active.addListener(aplicarModoInterface);
    _removerRotaPadVideos = ctx.read<Paad?>()?.interfaceRouter.attach(
      (event) => _comandoVideos(MovimentoSistema.normalizaEntrada(event)),
      acceptsCommand: () =>
          !_disposed && !mouseBloqueado && !interfaceChanging &&
          noticiaPopupAberta == null && _controleVideosAtivo &&
          (ModalRoute.of(ctx)?.isCurrent ?? true),
    );
    iniciaTela();
  }

  PrincipalCtrl.previa(this.ctx, String estilo, List<IconInicial> jogos)
      : _estiloPrevia = estilo {
    _recalcularModos();
    listIconsInicial = List.generate(jogos.length, (indice) {
      final jogo = jogos[indice];
      final capa = jogo.imgStr;
      return IconInicial([
        'lugar: $indice',
        'nome: ${jogo.nome}',
        'local: ',
        'img: ${capa.isNotEmpty && File(capa).existsSync() ? capa : ''}',
        'imgAux: ',
      ]);
    });
    focusNodeIcones = List.generate(
        jogos.isEmpty ? 1 : jogos.length, (_) => FocusNode());
    focusNodeAbaGuias = List.generate(listAbaGuias.length, (_) => FocusNode());
    focusNodeCinema = [];
    focusNodeMusica = [];
    focusNodeLoja = List.generate(listLojas.length, (_) => FocusNode());
    focusScope.dispose();
    focusScope = focusScopeIcones;
    imgFundoStr = listIconsInicial.isEmpty ? '' : listIconsInicial.first.imgStr;
    telaIniciada = true;
    showNewImage = true;
    stateTela = true;
    home = false;
    load = false;
    animaFundo();
  }

  void selecionarJogoPrevia(int indice) {
    if (_disposed || !emPrevia || listIconsInicial.isEmpty) return;
    final selecionado = indice.clamp(0, listIconsInicial.length - 1);
    if (selecionado == selectedIndexIcone) return;
    selectedIndexIcone = selecionado;
    imgFundoStr = listIconsInicial[selecionado].imgStr;
    if (scrolListIcones.hasClients) {
      final position = scrolListIcones.position;
      final offset = selecionado * (interfacePrincipal ? 120.0 : 94.0);
      unawaited(scrolListIcones.animateTo(
        offset.clamp(0.0, position.maxScrollExtent),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      ));
    }
    attTela();
  }

  void aplicarModoInterface() {
    if (_disposed) return;
    final revision = ++interfaceRevision;
    interfaceChanging = true;
    FocusManager.instance.primaryFocus?.unfocus();
    limparClickPad();
    _recalcularModos();
    if (!telaIniciada) {
      interfaceChanging = false;
      attTela();
      return;
    }
    cardInf = false;
    imersao = false;
    imersaoVideos = false;
    videoAtivo = false;
    _escopoAntesDosVideos = null;
    showBgVideo = false;
    ++_fundoCardVersao;
    attTela();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed || revision != interfaceRevision) return;
      // First unmount the old focus tree, then attach the new presentation.
      interfaceChanging = false;
      attTela();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_disposed || !stateTela || revision != interfaceRevision) return;
        if (!compactNavigation && bodyCtrl.hasClients && bodyCtrl.positions.length == 1) {
          bodyCtrl.jumpToPage(selectedIndexAbaGuias);
        }
        focarCategoriaSlim();
      });
    });

    timerImersao?.cancel();
    timerLoadVideos?.cancel();
    timerFundoCard?.cancel();
    _pararVideoPrincipal();
    _pararVideoFundo();
    SonsSistema.clickRetroAtivo = false;
    if (compactNavigation) {
      ctrlAnimeBgFundo.stop();
    } else {
      ctrlAnimeBgFundo.repeat(reverse: true);
      if (listIconsInicial.isNotEmpty && !transversalMode) carregaVideosDoGame();
    }
  }

  List<FocusNode> get slimItemNodes => switch (selectedIndexAbaGuias) {
    1 => focusNodeCinema,
    2 => focusNodeMusica,
    3 => focusNodeLoja,
    _ => listIconsInicial.isEmpty ? <FocusNode>[] : focusNodeIcones,
  };

  int get slimItemIndex => switch (selectedIndexAbaGuias) {
    1 => selectedIndexCinema,
    2 => selectedIndexMusica,
    3 => selectedIndexLoja,
    _ => selectedIndexIcone,
  };

  FocusScopeNode get slimItemScope => switch (selectedIndexAbaGuias) {
    1 => focusScopeCinema,
    2 => focusScopeMusica,
    3 => focusScopeLoja,
    _ => focusScopeIcones,
  };

  void selecionarItemSlim(int index) {
    if (_disposed || !compactNavigation || mouseBloqueado ||
        index < 0 || index >= slimItemNodes.length) {
      return;
    }
    if (slimItemIndex == index && focusScope == slimItemScope &&
        slimItemNodes[index].hasFocus) {
      return;
    }
    final mudouItem = slimItemIndex != index;
    switch (selectedIndexAbaGuias) {
      case 1: selectedIndexCinema = index;
      case 2: selectedIndexMusica = index;
      case 3: selectedIndexLoja = index;
      default:
        selectedIndexIcone = index;
        imgFundoStr = listIconsInicial[index].imgStr;
    }
    focusScope = slimItemScope;
    if (mudouItem) _compactMoveSound();
    slimItemNodes[index].requestFocus();
    attTela();
  }

  void focarCategoriaSlim({bool barra = false, bool playSound = false}) {
    if (_disposed || !telaIniciada || interfaceChanging) return;
    if (gtaViMode) {
      restaurarFocoGta?.call();
      return;
    }
    if (!barra && selectedIndexAbaGuias == 1 &&
        cinemaRestaurarFoco != null) {
      restaurarFocoCinema();
      attTela();
      return;
    }
    final destino = barra || slimItemNodes.isEmpty ? focusScopeAbaGuias : slimItemScope;
    if (playSound && focusScope != destino) _compactMoveSound();
    if (barra || slimItemNodes.isEmpty) {
      focusScope = focusScopeAbaGuias;
      focusNodeAbaGuias[selectedIndexAbaGuias].requestFocus();
    } else {
      focusScope = slimItemScope;
      slimItemNodes[slimItemIndex.clamp(0, slimItemNodes.length - 1)].requestFocus();
    }
    attTela();
  }

  void selecionarCategoriaSlim(int index, {bool barra = false}) {
    if (_disposed || mouseBloqueado || !compactNavigation) return;
    final destino = index.clamp(0, listAbaGuias.length - 1);
    if (destino != selectedIndexAbaGuias) _compactMoveSound();
    selectedIndexAbaGuias = destino;
    attTela();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed && compactNavigation) {
        focarCategoriaSlim(barra: barra);
      }
    });
  }

  bool comandoSlim(String input) {
    final event = MovimentoSistema.normalizaEntrada(input);
    if (_disposed || !telaIniciada || !stateTela || _slimOpening ||
        _slimMenuOpen || event.isEmpty) {
      return true;
    }
    final barra = focusScopeAbaGuias.hasFocus;
    if (futuristicMode && selectedIndexAbaGuias == 1 && !barra &&
        (event == 'LB' || event == 'RB') &&
        (cinemaPadHandler?.call(event) ?? false)) {
      return true;
    }
    if (futuristicMode && selectedIndexAbaGuias == 1 &&
        configSistema.cinemaCatalogo && !barra &&
        event != 'LB' && event != 'RB') {
      if (event == '3') {
        if (cinemaPadHandler?.call(event) ?? false) return true;
        focarCategoriaSlim(barra: true, playSound: true);
      } else {
        movFilmes(event);
      }
      return true;
    }
    final gradeJogos = futuristicMode &&
        cardGamesGrid &&
        selectedIndexAbaGuias == 0 &&
        !barra;
    switch (event) {
      case 'START': futuristicMode ? btnMais() : abrirMenuSlim();
      case 'LB': selecionarCategoriaSlim(selectedIndexAbaGuias - 1);
      case 'RB': selecionarCategoriaSlim(selectedIndexAbaGuias + 1);
      case 'CIMA':
        if (gradeJogos && slimItemIndex >= 5) {
          selecionarItemSlim(slimItemIndex - 5);
        } else {
          focarCategoriaSlim(barra: true, playSound: true);
        }
      case '3': focarCategoriaSlim(barra: true, playSound: true);
      case 'BAIXO':
        if (gradeJogos) {
          final destino = slimItemIndex + 5;
          if (destino < slimItemNodes.length) selecionarItemSlim(destino);
        } else if (futuristicMode && !barra && selectedIndexAbaGuias == 0) {
          abrirItemSlim();
        } else {
          focarCategoriaSlim(playSound: true);
        }
      case 'ESQUERDA':
      case 'DIREITA':
        final delta = event == 'DIREITA' ? 1 : -1;
        if (barra) {
          selecionarCategoriaSlim(selectedIndexAbaGuias + delta, barra: true);
        } else if (gradeJogos && slimItemNodes.isNotEmpty) {
          final primeiraColuna = (slimItemIndex ~/ 5) * 5;
          final ultimaColuna =
              (primeiraColuna + 4).clamp(0, slimItemNodes.length - 1);
          selecionarItemSlim(
              (slimItemIndex + delta).clamp(primeiraColuna, ultimaColuna));
        } else if (slimItemNodes.isNotEmpty) {
          selecionarItemSlim((slimItemIndex + delta).clamp(0, slimItemNodes.length - 1));
        }
      case 'SELECT':
        if (futuristicMode && selectedIndexAbaGuias == 0) {
          trocaViewIcones();
        }
      case '2':
        if (barra) {
          focarCategoriaSlim(playSound: true);
        } else {
          abrirItemSlim();
        }
    }
    return true;
  }

  Future<void> abrirMenuSlim() async {
    if (_disposed || !ctx.mounted || _slimMenuOpen || mouseBloqueado) return;
    _slimMenuOpen = true;
    stateTela = false;
    try {
      await mostrarMenuLauncher(ctx);
    } finally {
      _slimMenuOpen = false;
      if (!_disposed) {
        stateTela = true;
        limparClickPad();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_disposed) focarCategoriaSlim();
        });
        attTela();
      }
    }
  }

  Future<void> abrirItemSlim() async {
    if (_disposed || !compactNavigation || mouseBloqueado || _slimOpening ||
        slimItemNodes.isEmpty) {
      return;
    }
    _slimOpening = true;
    futuristicMode ? SonsSistema.futuristicOpen() : SonsSistema.slimOpen();
    try {
      switch (selectedIndexAbaGuias) {
        case 1: await movFilmes('2');
        case 2: await movMusica('2');
        case 3: await movLoja('2');
        default:
          if (futuristicMode && abrirDetalhesFuturista != null) {
            await abrirDetalhesFuturista!();
          } else {
            await btnEntrar();
          }
      }
    } catch (error) {
      debugPrint('Não foi possível abrir o item no Slim: $error');
    } finally {
      _slimOpening = false;
      if (!_disposed) {
        stateTela = true;
        limparClickPad();
        focarCategoriaSlim();
        attTela();
      }
    }
  }

  bool _reloadingInstalledGames = false;
  void _onInstalledGamesChanged() {
    if (_disposed || !telaIniciada || !stateTela || _reloadingInstalledGames) return;
    _reloadInstalledGames();
  }

  Future<void> _reloadInstalledGames() async {
    _reloadingInstalledGames = true;
    final revision = InstalledGameLibrary.revision;
    final restoreGameFocus = focusScopeIcones.hasFocus;
    try {
      selectedIndexIcone = 0;
      await iniciaLitIcones();
      if (!_disposed) {
        if (restoreGameFocus && stateTela) focusNodeIcones.first.requestFocus();
        attTela();
      }
    } catch (error) {
      debugPrint('Não foi possível atualizar a biblioteca de jogos: $error');
    } finally {
      _reloadingInstalledGames = false;
      if (revision != InstalledGameLibrary.revision) _onInstalledGamesChanged();
    }
  }

  String _prettifyName(String raw) {
    if (raw.isEmpty) return raw;
    // replace underscores/hyphens with space
    var s = raw.replaceAll(RegExp(r'[_\-]+'), ' ');
    // insert space before capital letters that follow a lowercase/digit (CamelCase -> Camel Case)
    s = s.replaceAllMapped(RegExp(r'(?<=[a-z0-9])([A-Z])'), (m) => ' ${m[1]}');
    // collapse multiple spaces and trim
    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    // capitalize each word
    s = s.split(' ').map((w) {
      if (w.isEmpty) return w;
      return w.length == 1 ? w.toUpperCase() : (w[0].toUpperCase() + w.substring(1));
    }).join(' ');
    return s;
  }

  bool get exibirVideos => podeMontarVideos && !imersaoVideos;

  bool get podeMontarVideos {
    return 
    !compactNavigation &&
    configSistema.videosTelaPrincipal &&
    videosYT.isNotEmpty &&
    telaIniciada &&
    videosCarregados &&
    selectedIndexAbaGuias == 0 &&
    !cardGamesGrid &&
    !cardGamesModerno &&
    !cardGamesRetro &&
    !transversalMode;
  }

  urlImgFilme(int i ){
    String str = listCinema[i].imgLocal;
    return str;
  }

  iniciaTela() async {
    if(_disposed) return;
    _pararVideoPrincipal();
    videoAtivo = false;
    imersaoVideos = false;
    _escopoAntesDosVideos = null;
    _recalcularModos();
    selectedIndexIcone = 0;
    selectedIndexVideo = 0;
    selectedIndexCinema = 0;
    selectedIndexAbaGuias = 0;
    selectedIndexMusica = 0;
    selectedIndexLoja = 0;
    
    focusNodeAbaGuias = List.generate(listAbaGuias.length, (index) => FocusNode());
    focusNodeAbaGuias[0].requestFocus();
    focusScopeIcones.requestFocus();
    focusScope = focusScopeIcones;
    selectedIndexIcone = 0;
    animaFundo();
    listCinema = await MediaCatalogo.catalogoCine();
    listMusica = await MediaCatalogo.catalogoMusc();
    focusNodeCinema = List.generate(listCinema.length, (index) => FocusNode());
    focusNodeMusica = List.generate(listMusica.length, (index) => FocusNode());
    focusNodeLoja = List.generate(listLojas.length, (index) => FocusNode());

    await iniciaLitIcones();
    if(_disposed) return;

    telaIniciada = true;
    showNewImage = true;
    stateTela = true;
    if (!gtaViMode) {
      keyboradEscutaNode.requestFocus();
      focusNodeIcones[0].requestFocus();
    }
    home = false;
    load = false;
    attTela();   

    // JanelaCtrl.restoreWindow("v1_game");
  }

  iniciaLitIcones()async{
    final icons = await db.leituraDeDados();
    if (_disposed) return;
    listIconsInicial = icons;
    _prepareFuturisticGameFeed();
    if(listIconsInicial.isNotEmpty){
      try {
        for (final f in focusNodeIcones) {
          f.dispose();
        }
      } catch (_) {}
      focusNodeIcones = List.generate(listIconsInicial.length, (index) => FocusNode());
      videosIndexYT = List.generate(listIconsInicial.length, (index) => []);
      selectedIndexIcone = selectedIndexIcone.clamp(0, listIconsInicial.length - 1);
      imgFundoStr = listIconsInicial.first.imgStr;
      videosYT = [];
      if (!transversalMode) {
        pesquisaVideosYT(listIconsInicial[selectedIndexIcone].nome, selectedIndexIcone);
      }
    }
    if(listIconsInicial.isEmpty) {
      try {
        for (final f in focusNodeIcones) {
          f.dispose();
        }
      } catch (_) {}
      selectedIndexIcone = 0;
      focusNodeIcones = [FocusNode()];
    }
  }

  void _prepareFuturisticGameFeed() {
    if (!futuristicMode) return;
    final games = listIconsInicial;
    final selected = games.isEmpty
        ? null
        : games[selectedIndexIcone.clamp(0, games.length - 1)].nome;
    unawaited(FuturisticGameFeed.prepareLibrary(
        games.map((game) => game.nome), priorityName: selected));
  }

  @override
  dispose(){
    _disposed = true;
    InstalledGameLibrary.changes.removeListener(_onInstalledGamesChanged);
    SlimModeConfigController.active.removeListener(aplicarModoInterface);
    timerImersao?.cancel();
    _removerRotaPadVideos?.call();
    _paginasVideos.dispose();
    _paginasVideosAmpliadas.dispose();
    timerLoadVideos?.cancel();
    timerFundoCard?.cancel();
    try { _pararVideoPrincipal(); } catch (_) {}
    try { _pararVideoFundo(); } catch (_) {}
    try { ctrlAnimeBgFundo.dispose(); } catch (_) {}
    try { scrolListIcones.dispose(); } catch (_) {}
    try { scrolListAbaGuias.dispose(); } catch (_) {}
    try { bodyCtrl.dispose(); } catch (_) {}
    for (final node in {
      focusScopeIcones,
      focusScopeAbaGuias,
      focusScopeCinema,
      focusScopeMusica,
      focusScopeLoja,
      focusScopeVideos,
      focusScopePlayerVideo,
      focusScopeCardInf,
      focusScopeNoticias,
      focusScope,
    }) {
      node.dispose();
    }
    keyboradEscutaNode.dispose();
    for (final node in focusNodeCardInf) {
      node.dispose();
    }
    for (var f in focusNodeIcones) { try { f.dispose(); } catch (_) {} }
    for (var f in focusNodeCinema) { try { f.dispose(); } catch (_) {} }
    for (var f in focusNodeMusica) { try { f.dispose(); } catch (_) {} }
    for (var f in focusNodeLoja) { try { f.dispose(); } catch (_) {} }
    for (var f in focusNodeAbaGuias) { try { f.dispose(); } catch (_) {} }
    for (var f in focusNodeVideos) { try { f.dispose(); } catch (_) {} }
    debugPrint("SAIU PAGE CTRL");
    super.dispose();
  }

  pesquisaVideosYT(String nomeGame, int index) async {
    if(_disposed || compactNavigation || nomeGame.isEmpty)return;
    try{
      if (index < 0 || index >= videosIndexYT.length ||
          index >= listIconsInicial.length) {
        return;
      }
      final jogo = listIconsInicial[index];
      final cache = videosIndexYT;
      if (cache[index].isEmpty) {
        String aux = tagVideo[Random().nextInt(tagVideo.length)];
        final videos = await WebScrap.buscaVideosYT("$nomeGame $aux",nomeGame);
        if (_disposed || compactNavigation || index >= videosIndexYT.length ||
            index >= listIconsInicial.length || !identical(cache, videosIndexYT) ||
            !identical(listIconsInicial[index], jogo) || jogo.nome != nomeGame) {
          return;
        }
        cache[index] = videos;
      }
      if (selectedIndexIcone != index || selectedIndexAbaGuias != 0 ||
          videoAtivo || focusScopeVideos.hasFocus) {
        return;
      }
      selectedIndexVideo = 0;
      paginaSelecionadaVideos = paginaInicialVideos;
      videosYT = List.of(cache[index]);
      for (final node in focusNodeVideos) {
        node.dispose();
      }
      focusNodeVideos = List.generate(videosYT.length, (index) => FocusNode());
      videosCarregados = true;
      attTela();
    }catch(e){
      debugPrint(e.toString());
    }  
  }

  mouseDentro(int index,double tamanho){
    if(_disposed) return;
    if(mouseBloqueado) return;
    if (interfacePrincipal && selectedIndexAbaGuias == 0) {
      onFocusChangeIcones(true, index, tamanho: tamanho);
      return;
    }
    selectedIndexIcone = index;
    try {
          if (scrolListIcones.hasClients) {
            scrolListIcones.animateTo(
              index * tamanho, // Multiplica pelo tamanho do item
              duration: const Duration(milliseconds: 700),
              curve: Curves.decelerate,
            );
          }
        } catch (_) {}
  }

  mouseFora(int index, double tamanho) {
    if(mouseBloqueado) return;
    // Método vazio - usado por MouseRegion em cardAnimado
  }

  onFocusChangeGrid(int index, String tipo ){
    if(tipo == cine) selectedIndexCinema = index;    
    if(tipo == musc) selectedIndexMusica = index;
    if(tipo == loja) selectedIndexLoja = index;
    attTela();
    
  }

  void onFocusChangeAbaGuias(bool hasFocus, int index, {double tamanho = 0}) {
    if (!hasFocus || _disposed || interfaceChanging || compactNavigation) {
      return;
    }
    unawaited(_selecionarAbaGuias(index));
    if (!scrolListAbaGuias.hasClients) return;
    final posicao = scrolListAbaGuias.position;
    if (!posicao.hasContentDimensions) return;
    final alvo = (index * tamanho)
        .clamp(posicao.minScrollExtent, posicao.maxScrollExtent);
    if (alvo == posicao.pixels) return;
    unawaited(posicao.animateTo(alvo,
        duration: const Duration(milliseconds: 700), curve: Curves.decelerate));
  }

  Future<void> _selecionarAbaGuias(int index) async {
    if (index == selectedIndexAbaGuias) return;
    final revisaoAba = ++_revisaoAba;
    final revisaoInterface = interfaceRevision;
    selectedIndexAbaGuias = index;
    if (index == 1) focusScope = focusScopeCinema;
    attTela();

    if (!bodyCtrl.hasClients) return;
    await bodyCtrl.animateToPage(index,
        duration: const Duration(milliseconds: 500), curve: Curves.decelerate);

    // O PageView monta a aba de destino durante a animação.
    if (index == 1 &&
        revisaoAba == _revisaoAba &&
        revisaoInterface == interfaceRevision &&
        focusScopeCinema.context != null) {
      restaurarFocoCinema();
    }
  }

  imersaoRestart() async {
    if(imersao){
      imersao = false;
      attTela();
      await Future.delayed(const Duration(milliseconds: 10));
    }
    timerImersao?.cancel();
    timerImersao = Timer(const Duration(seconds: 10), () {
      imersao = true;
      attTela();
    });    
  }

  carregaVideosDoGame(){
    if (compactNavigation || _disposed) return;
    selectedIndexVideo = 0;
    videosYT = [];
    videosCarregados = false;
    timerLoadVideos?.cancel();
    timerLoadVideos = Timer(const Duration(milliseconds: 350), () {
      if(_disposed) return;
      if(selectedIndexAbaGuias != 0)return;
      showNewImage = true;        
      if(listIconsInicial.isNotEmpty){
        imgFundoStr = listIconsInicial[selectedIndexIcone].imgStr;
        pesquisaVideosYT(listIconsInicial[selectedIndexIcone].nome,selectedIndexIcone);
      }
    });
  }

  void agendarFundoCard(int index) {
    if(index < 0 || index >= listIconsInicial.length) return;
    if(!cardGamesRetro) {
      aplicarFundoImagem(index);
      return;
    }

    final versao = ++_fundoCardVersao;
    timerFundoCard?.cancel();
    timerLoadVideos?.cancel();
    showNewImage = false;
    showBgVideo = false;
    selectedIndexVideo = 0;
    videosYT = [];
    videosCarregados = false;
    try { _pararVideoFundo(); } catch (_) {}
    attTela();

    timerFundoCard = Timer(const Duration(milliseconds: 1500), () async {
      if(_disposed) return;
      if(versao != _fundoCardVersao || selectedIndexIcone != index || selectedIndexAbaGuias != 0) return;

      final item = listIconsInicial[index];
      var videoAberto = false;

      if(item.nome.isNotEmpty) {
        YoutubeExplode? yt;
        try {
          yt = YoutubeExplode();
          final pesquisa = await yt.search.search('${item.nome} gameplay');
          final resultado = pesquisa.first;
          if(!_disposed && !slimMode && versao == _fundoCardVersao && selectedIndexIcone == index && selectedIndexAbaGuias == 0) {
            final playback = YoutubeWebPlayback(resultado.id.value, loop: true);
            _pararVideoFundo();
            bgPlayback = playback;
            playback.setVolume(0);
            if (!stateTela || gameIniciado) playback.pause();
            imgFundoStr = item.imgStr;
            showNewImage = true;
            playback.addListener(_videoFundoMudou);
            videoAberto = true;
            attTela();
            await playback.initialize();
            if (_disposed || versao != _fundoCardVersao ||
                !identical(bgPlayback, playback)) {
              return;
            }
            pesquisaVideosYT(item.nome, index);
          }
        } catch (e) {
          debugPrint('Fundo video indisponivel: $e');
        } finally {
          yt?.close();
        }
      }

      if(videoAberto || versao != _fundoCardVersao || selectedIndexIcone != index || selectedIndexAbaGuias != 0) return;

      imgFundoStr = item.imgStr;
      showBgVideo = false;
      showNewImage = true;
      attTela();

      if(versao == _fundoCardVersao && selectedIndexIcone == index && selectedIndexAbaGuias == 0) {
        pesquisaVideosYT(item.nome, index);
      }
    });
  }

  void aplicarFundoImagem(int index) {
    if(index < 0 || index >= listIconsInicial.length) return;
    timerFundoCard?.cancel();
    showBgVideo = false;
    showNewImage = true;
    imgFundoStr = listIconsInicial[index].imgStr;
    try { _pararVideoFundo(); } catch (_) {}
    attTela();
  }


  onFocusChangeIcones(bool hasFocus, int index,{ double tamanho = 0}) async{
    if(_disposed || interfaceChanging || compactNavigation) return;
    final revision = interfaceRevision;
    if (!hasFocus) return;
    if (transversalMode) {
      if (selectedIndexIcone != index) {
        selectedIndexIcone = index;
        focusScope = focusScopeIcones;
        attTela();
      }
      return;
    }
    if (cardGamesGrid) {
      if (selectedIndexAbaGuias != 0 ||
          index < 0 ||
          index >= listIconsInicial.length) {
        return;
      }
      if (selectedIndexIcone == index &&
          imgFundoStr == listIconsInicial[index].imgStr &&
          showNewImage &&
          !showBgVideo) {
        return;
      }
      selectedIndexIcone = index;
      timerLoadVideos?.cancel();
      _fundoCardVersao++;
      aplicarFundoImagem(index);
      return;
    }
    if (selectedIndexIcone == index) return;
    try{    
      await imersaoRestart();
      if(_disposed || interfaceChanging || compactNavigation || revision != interfaceRevision) return;
      showNewImage = false;
      selectedIndexIcone = index;
      
      try {
        if (scrolListIcones.hasClients) {
          scrolListIcones.animateTo(
            index * tamanho, // Multiplica pelo tamanho do item
            duration: const Duration(milliseconds: 700),
            curve: Curves.decelerate,
          );
        }
      } catch (_) {}
      
      attTela();

      if (interfacePrincipal) {
        aplicarFundoImagem(index);
        carregaVideosDoGame();
      } else {
        selectedIndexVideo = 0;
        videosYT = [];
        videosCarregados = false;
        timerLoadVideos?.cancel();
        timerLoadVideos = Timer(const Duration(milliseconds: 350), () {
          if(selectedIndexAbaGuias != 0)return;
          showNewImage = true;        
          if(listIconsInicial.isNotEmpty){
            imgFundoStr = listIconsInicial[index].imgStr;
            pesquisaVideosYT(listIconsInicial[selectedIndexIcone].nome,index);
          }
        });
      }
    }catch(e){
      debugPrint(e.toString());
    }
  }
  
  onFocusChangeCardInf(bool hasFocus, int index) async{
    if (!hasFocus || selectedIndexCardInfo == index) return;
    try{    
      selectedIndexCardInfo = index;
      attTela();
    }catch(e){
      debugPrint(e.toString());
    }
  }

  void abrirCardInfDoJogoAtual() {
    if (listIconsInicial.isEmpty) return;
    cardInf = true;
    selectedIndexCardInfo = 0;
    focusScopeCardInf.requestFocus();
    focusScope = focusScopeCardInf;
    focusNodeCardInf[0].requestFocus();
    carregaVideosDoGame();
    attTela();
  }

  Future<void> adicionarMediaCard(String tipo) async {
    try {
      stateTela = false;
      final novo = await Pops.popNovoMediaCard(ctx, tipo);
      if (novo != null) {
        if (tipo == cine) {
          listCinema.insert(0, novo);
          await MediaCatalogo.salvarCatalogo('cinema', listCinema);
          for (final f in focusNodeCinema) {
            try { f.dispose(); } catch (_) {}
          }
          focusNodeCinema =
              List.generate(listCinema.length, (index) => FocusNode());
          selectedIndexCinema = 0;
          focusNodeCinema[selectedIndexCinema].requestFocus();
          focusScopeCinema.requestFocus();
          focusScope = focusScopeCinema;
        } else {
          listMusica.insert(0, novo);
          await MediaCatalogo.salvarCatalogo('musica', listMusica);
          for (final f in focusNodeMusica) {
            try { f.dispose(); } catch (_) {}
          }
          focusNodeMusica =
              List.generate(listMusica.length, (index) => FocusNode());
          selectedIndexMusica = 0;
          focusNodeMusica[selectedIndexMusica].requestFocus();
          focusScopeMusica.requestFocus();
          focusScope = focusScopeMusica;
        }
      }
    } catch (e) {
      debugPrint('ERRO adicionarMediaCard $e');
    } finally {
      stateTela = true;
      attTela();
    }
  }

  Future<void> editarMediaCard(String tipo, int index) async {
    try {
      stateTela = false;
      final lista = tipo == cine ? listCinema : listMusica;
      if (index < 0 || index >= lista.length) return;
      final editado = await Pops.popNovoMediaCard(ctx, tipo, inicial: lista[index]);
      if (editado == null) return;

      lista[index] = editado;
      await MediaCatalogo.salvarCatalogo(tipo == cine ? 'cinema' : 'musica', lista);
      if (tipo == cine) {
        selectedIndexCinema = index.clamp(0, listCinema.length - 1);
        focusNodeCinema[selectedIndexCinema].requestFocus();
        focusScopeCinema.requestFocus();
        focusScope = focusScopeCinema;
      } else {
        selectedIndexMusica = index.clamp(0, listMusica.length - 1);
        focusNodeMusica[selectedIndexMusica].requestFocus();
        focusScopeMusica.requestFocus();
        focusScope = focusScopeMusica;
      }
    } catch (e) {
      debugPrint('ERRO editarMediaCard $e');
    } finally {
      stateTela = true;
      attTela();
    }
  }

  Future<void> removerMediaCard(String tipo, int index) async {
    try {
      stateTela = false;
      final lista = tipo == cine ? listCinema : listMusica;
      if (index < 0 || index >= lista.length) return;
      final nome = lista[index].nome;
      final ok = await Pops().msgSN(ctx, 'Remover "$nome"?');
      try {
        final paad = Provider.of<Paad>(ctx, listen: false);
        paad.click = "";
        paad.delay = true;
        paad.attTela();
        Timer(const Duration(milliseconds: 350), () { if(!_disposed) paad.delay = false; });
      } catch (_) {}
      if (ok != 'Sim') return;

      lista.removeAt(index);
      await MediaCatalogo.salvarCatalogo(tipo == cine ? 'cinema' : 'musica', lista);
      if (tipo == cine) {
        for (final f in focusNodeCinema) {
          try { f.dispose(); } catch (_) {}
        }
        focusNodeCinema = List.generate(listCinema.length, (_) => FocusNode());
        selectedIndexCinema = listCinema.isEmpty
            ? 0
            : index.clamp(0, listCinema.length - 1);
        focusScopeCinema.requestFocus();
        focusScope = focusScopeCinema;
        if (focusNodeCinema.isNotEmpty) {
          focusNodeCinema[selectedIndexCinema].requestFocus();
        }
      } else {
        for (final f in focusNodeMusica) {
          try { f.dispose(); } catch (_) {}
        }
        focusNodeMusica = List.generate(listMusica.length, (_) => FocusNode());
        selectedIndexMusica = listMusica.isEmpty
            ? 0
            : index.clamp(0, listMusica.length - 1);
        focusScopeMusica.requestFocus();
        focusScope = focusScopeMusica;
        if (focusNodeMusica.isNotEmpty) {
          focusNodeMusica[selectedIndexMusica].requestFocus();
        }
      }
      try {
        final paad = Provider.of<Paad>(ctx, listen: false);
        paad.click = "";
        paad.attTela();
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 200));
    } catch (e) {
      debugPrint('ERRO removerMediaCard $e');
    } finally {
      stateTela = true;
      attTela();
    }
  }

  Future<void> opcoesMediaCard(String tipo) async {
    final index = tipo == cine ? selectedIndexCinema : selectedIndexMusica;
    final lista = tipo == cine ? listCinema : listMusica;
    if (index < 0 || index >= lista.length) return;
    stateTela = false;
    try {
      final paad = Provider.of<Paad>(ctx, listen: false);
      paad.click = "";
      await paad.ativaMouse(usarEstado: true, estado: true);
      paad.attTela();
    } catch (_) {}
    final opcao = await Pops.popOpcoesMediaCard(ctx);
    stateTela = true;
    if (opcao == 'adicionar') {
      await adicionarMediaCard(tipo);
    } else if (opcao == 'editar') {
      await editarMediaCard(tipo, index);
    } else if (opcao == 'remover') {
      try {
        await Provider.of<Paad>(ctx, listen: false).ativaMouse(usarEstado: true, estado: false);
      } catch (_) {}
      await removerMediaCard(tipo, index);
    } else {
      if (tipo == cine && focusNodeCinema.isNotEmpty) {
        focusNodeCinema[selectedIndexCinema].requestFocus();
        focusScopeCinema.requestFocus();
        focusScope = focusScopeCinema;
      }
      if (tipo == musc && focusNodeMusica.isNotEmpty) {
        focusNodeMusica[selectedIndexMusica].requestFocus();
        focusScopeMusica.requestFocus();
        focusScope = focusScopeMusica;
      }
      attTela();
    }
  }

  Future<void> moverMediaUsadaParaTopo(String tipo, int index) async {
    try {
      if (tipo == cine) {
        if (index <= 0 || index >= listCinema.length) return;
        final item = listCinema.removeAt(index);
        listCinema.insert(0, item);
        await MediaCatalogo.salvarCatalogo('cinema', listCinema);
        selectedIndexCinema = 0;
        cinemaScrollTopRequest++;
        focusNodeCinema[0].requestFocus();
      } else {
        if (index <= 0 || index >= listMusica.length) return;
        final item = listMusica.removeAt(index);
        listMusica.insert(0, item);
        await MediaCatalogo.salvarCatalogo('musica', listMusica);
        selectedIndexMusica = 0;
        musicaScrollTopRequest++;
        focusNodeMusica[0].requestFocus();
      }
      attTela();
    } catch (e) {
      debugPrint('ERRO moverMediaUsadaParaTopo $e');
    }
  }

  animaFundo(){
    ctrlAnimeBgFundo = AnimationController(
      duration: const Duration(seconds: 20),
      vsync:  MyTickerProvider(),
    );

    scaleAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(ctrlAnimeBgFundo);
    if (!compactNavigation && !emPrevia) {
      ctrlAnimeBgFundo.repeat(reverse: true);
    }
  }

  /// Quanto tempo a animação de abertura fica na tela antes de o jogo subir.
  static const esperaAntesDoJogo = Duration(seconds: 1);

  /// Janela em que um clique atrasado da mesma rajada ainda é ignorado.
  static const resfriamentoDoClique = Duration(milliseconds: 600);

  /// Fecha a porta de entrada do jogo de forma síncrona.
  ///
  /// `db.openFile` leva segundos — ele consulta `Win32_Process` pelo
  /// PowerShell duas vezes e ainda espera 700 ms por dentro. Enquanto a ordem
  /// antiga abria o jogo *antes* de marcar `gameIniciado`/`stateTela`, todo
  /// esse intervalo ficava sem guarda: `mouseBloqueado` continuava falso e
  /// cada clique extra abria outra cópia do jogo. No Transversal era pior,
  /// porque lá o toque do cartão chama `btnEntrar` direto.
  bool _entrandoNoJogo = false;

  bool get entrandoNoJogo => _entrandoNoJogo;

  btnEntrar({Future<void> Function()? apresentarInicializacao,
    bool reportErrors = false}) async {
    if (_entrandoNoJogo) return;
    if (!stateTela) return;
    if (listIconsInicial.isEmpty) return btnMais();

    // Daqui até o `finally` nenhum outro clique entra.
    _entrandoNoJogo = true;
    gameIniciado = true;
    stateTela = false;
    final jogo = listIconsInicial[selectedIndexIcone];
    Future<void>? folhaDeCarga;
    GameLaunchOverlay? animacaoDeEntrada;

    try {
      if (transversalMode) {
        SonsSistema.click();
      }

      // 1. A animação entra primeiro, antes de qualquer trabalho pesado.
      //    Ela NÃO se fecha sozinha: quem volta para o launcher é o jogador,
      //    apertando A ou B na própria folha. Fechá-la junto com a abertura
      //    do jogo tirava essa decisão dele.
      if (apresentarInicializacao == null) {
        if (!slimMode && !gtaViMode && !futuristicMode) {
          animacaoDeEntrada = GameLaunchOverlay.show(ctx, name: jogo.nome);
          folhaDeCarga = animacaoDeEntrada.completed;
        } else {
          folhaDeCarga = Pops().carregandoGames(ctx, 'Entrando no game...');
        }
      }
      final abriuAnimacao = DateTime.now();

      await Provider.of<Paad>(ctx, listen: false).ativaMouse(usarEstado: true, estado: false);
      videosIndexYT = List.generate(listIconsInicial.length, (index) => []);
      Provider.of<JanelaCtrl>(ctx, listen: false).telaPresaReverse(usarEstado: true, estado: false);
      await moverIcoPosicaoInicial(jogo);
      selectedIndexIcone = 0;
      cardGamesGrid && cardInf ? focusNodeCardInf[selectedIndexCardInfo].requestFocus() : focusNodeIcones[selectedIndexIcone].requestFocus();
      attTela();

      // 2. O novo load permanece visível por dois segundos a partir do Lottie
      //    carregado. Os modos com apresentação própria mantêm seu intervalo.
      if (animacaoDeEntrada != null) {
        await animacaoDeEntrada.waitBeforeGame();
      } else {
        final restante =
            esperaAntesDoJogo - DateTime.now().difference(abriuAnimacao);
        if (restante > Duration.zero) await Future.delayed(restante);
      }

      // 3. Só então o jogo sobe.
      await db.openGameFile(jogo.local, throwOnError: reportErrors,
          arguments: jogo.arguments, workingDirectory: jogo.workingDirectory);
      animacaoDeEntrada?.markStarted();

      // 4. E aqui a espera é do jogador: a folha (ou a tela futurista) só sai
      //    quando ele mandar sair. O launcher fica parado atrás do jogo até
      //    lá — é esse o ponto de retorno, e ele não é automático.
      if (apresentarInicializacao != null) {
        await apresentarInicializacao();
      } else if (folhaDeCarga != null) {
        await folhaDeCarga;
      }

      // 5. Só depois da ação dele o launcher volta a si.
      await _liberarSistema();
    } catch (e) {
      debugPrint(e.toString());
      // Uma falha não pode deixar a tela presa sem mouse nem eventos.
      await _liberarSistema();
      if (reportErrors) rethrow;
    } finally {
      await animacaoDeEntrada?.dispose();
      _entrandoNoJogo = false;
    }
  }

  /// Devolve mouse, janela e foco ao launcher e reabre os eventos da tela.
  ///
  /// Roda **uma vez por abertura**, depois que o jogador fecha a folha. A
  /// versão anterior chamava isto duas vezes, sendo a segunda 600 ms depois de
  /// tudo pronto: nessa janela ela reescrevia `focusScope`, `cardInf` e
  /// `stateTela` por cima de uma troca de interface em andamento, e era isso
  /// que atrapalhava a troca de modo do aplicativo.
  Future<void> _liberarSistema() async {
    if (_disposed) return;
    gameIniciado = false;
    try {
      Provider.of<JanelaCtrl>(ctx, listen: false)
          .telaPresaReverse(estado: true, usarEstado: true);
      await Provider.of<Paad>(ctx, listen: false)
          .ativaMouse(usarEstado: true, estado: false);
    } catch (error) {
      debugPrint('Não foi possível restaurar a janela: $error');
    }
    // Durante uma troca de modo quem manda no foco é `aplicarModoInterface`:
    // mexer aqui desmonta a árvore que ela acabou de montar.
    if (!interfaceChanging) {
      cardInf = false;
      if (gtaViMode) {
        restaurarFocoGta?.call();
      } else {
        focusScopeIcones.requestFocus();
        focusScope = focusScopeIcones;
        if (focusNodeIcones.isNotEmpty) {
          selectedIndexIcone =
              selectedIndexIcone.clamp(0, focusNodeIcones.length - 1);
          focusNodeIcones[selectedIndexIcone].requestFocus();
        }
      }
    }
    // Reativar os eventos por último evita que um clique atrasado da mesma
    // rajada seja aceito antes de a tela estar inteira.
    await Future.delayed(resfriamentoDoClique);
    if (_disposed) return;
    stateTela = true;
    attTela();
  }

  Future<void> btnFecharJogoAberto() async {
    try {
      final fechado = await db.closeOpenedFile();
      gameIniciado = false;
      stateTela = true;
      Provider.of<JanelaCtrl>(ctx, listen: false)
          .telaPresaReverse(estado: true, usarEstado: true);
      Provider.of<Paad>(ctx, listen: false)
          .ativaMouse(usarEstado: true, estado: false);
      focusScopeCardInf.requestFocus();
      focusScope = focusScopeCardInf;
      selectedIndexCardInfo = 1;
      focusNodeCardInf[1].requestFocus();
      debugPrint(fechado
          ? 'Jogo fechado pelo botao FECHAR.'
          : 'Nao foi possivel fechar o jogo pelo PID salvo.');
      attTela();
    } catch (e) {
      debugPrint('ERRO btnFecharJogoAberto $e');
    }
  }

  moverIcoPosicaoInicial(IconInicial ico )async {
    selectedIndexIcone = 0;
    listIconsInicial.remove(ico);
    listIconsInicial.insert(0, ico);
    await db.attDados(listIconsInicial);
      try {
        if (scrolListIcones.hasClients) {
          scrolListIcones.animateTo(0,duration: const Duration(milliseconds: 700),curve: Curves.fastEaseInToSlowEaseOut,);
        }
      } catch (_) {}
  }

  bool _excluindoCard = false;

  Future<void> excluirCardSelecionado() async {
    if (_excluindoCard || _disposed || !ctx.mounted) return;
    if (listIconsInicial.isEmpty) {
      stateTela = true;
      attTela();
      return;
    }
    _excluindoCard = true;
    stateTela = false;
    final card = listIconsInicial[
        selectedIndexIcone.clamp(0, listIconsInicial.length - 1)];
    try {
      limparClickPad(delayMs: 0);
      final result = await Pops().msgSN(ctx, 'Excluir "${card.nome}" da biblioteca?');
      if (_disposed || !ctx.mounted || result != 'Sim') return;
      final index = listIconsInicial.indexOf(card);
      if (index < 0) return;
      final updated = List<IconInicial>.of(listIconsInicial)..removeAt(index);
      await db.attDados(updated);
      if (_disposed || !ctx.mounted) return;
      listIconsInicial = updated;
      _prepareFuturisticGameFeed();
      final removedFocus = focusNodeIcones.removeAt(index);
      if (videosIndexYT.length > index) videosIndexYT.removeAt(index);
      selectedIndexIcone = updated.isEmpty ? 0 : index.clamp(0, updated.length - 1);
      cardInf = false;
      selectedIndexCardInfo = 0;
      _fundoCardVersao++;
      videosYT = [];
      if (updated.isEmpty) focusNodeIcones = [FocusNode()];
      attTela();
      WidgetsBinding.instance.addPostFrameCallback((_) => removedFocus.dispose());
    } catch (error) {
      debugPrint('Não foi possível excluir o card: $error');
      if (!_disposed && ctx.mounted) {
        ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
            SnackBar(content: Text('Não foi possível excluir o card: $error')));
      }
    } finally {
      _excluindoCard = false;
      if (!_disposed && ctx.mounted) {
        limparClickPad();
        stateTela = true;
        attTela();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_disposed || !ctx.mounted) return;
          if (listIconsInicial.isEmpty) {
            focusScope = focusScopeAbaGuias;
            focusNodeAbaGuias[selectedIndexAbaGuias].requestFocus();
          } else {
            selectedIndexIcone = selectedIndexIcone.clamp(0, listIconsInicial.length - 1);
            focusScope = focusScopeIcones;
            focusNodeIcones[selectedIndexIcone].requestFocus();
          }
        });
      }
    }
  }

  btnMais() {
    if (_disposed || !ctx.mounted || !stateTela || interfaceChanging) return;
    if (slimMode) {
      abrirMenuSlim();
      return;
    }
    final categoriaEstavaEmFoco = focusScopeAbaGuias.hasFocus;
    final focoAnterior = FocusManager.instance.primaryFocus;
    final escopoAnterior = focusScope;
    try{
    stateTela = false;
    WidgetsBinding.instance.addPostFrameCallback((_) async  {
      if (_disposed || !ctx.mounted) return;
      String retorno = await PopMais.mais(ctx, futuristic: futuristicMode);
      if (_disposed || !ctx.mounted) return;
      debugPrint(retorno);
      if(retorno.isEmpty){ 
        _retomarFocoAposMenuMais(
            categoriaEstavaEmFoco: categoriaEstavaEmFoco);
        return;
      }

      switch (retorno) {
        case 'Downloads': {
          await abrirTelaInterna(const DownloadsTela());
          return;
        }

        case 'Suspender': {
          final confirmacao =
              await Pops().msgSN(ctx, 'Deseja suspender o computador?');
          if (_disposed || !ctx.mounted) return;

          _retomarFocoAposMenuMais(
              categoriaEstavaEmFoco: categoriaEstavaEmFoco);
          if (confirmacao != 'Sim') return;

          await Future.delayed(const Duration(milliseconds: 300));
          try {
            await _suspenderComputador();
          } catch (error) {
            if (!_disposed && ctx.mounted) {
              ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(SnackBar(
                  content: Text('Não foi possível suspender o computador: $error')));
            }
          }
          return;
        }
        
        case "Caminho do game" || "Caminho de Imagem" || "Add": {
          debugPrint("Entrei navPasta");
          final nome = await Pops().navPasta(
              ctx, "", retorno, listIconsInicial, selectedIndexIcone,
              futuristic: futuristicMode);
          if(retorno=="Add" && nome != null && nome != ""){
            await iniciaLitIcones();
            selectedIndexIcone = 0;
            limparClickPad();
            await Future.delayed(const Duration(milliseconds: 250));
            await salvaImgDownload();
          }else{
            debugPrint("Sai navPasta");
        Timer(const Duration(milliseconds: 500), () => iniciaTela());
          }
          debugPrint("Sai navPasta");
        }
        case "Imagem da Download": {
          await salvaImgDownload();
        }
        case "Excluir Card": {
          await excluirCardSelecionado();
          return;
        }
        case "Cfg":{
          final modoAnterior = configSistema.viewType;
          final slimAnterior = slimMode;
          final cinemaAnterior = configSistema.cinemaCatalogo;
          final videosAnteriores = configSistema.videosTelaPrincipal;
          final retorno = await PopConfig.config(ctx);
          if (_disposed || !ctx.mounted) return;

          stateTela = true;
          if (retorno == 'salvar' &&
              (modoAnterior != configSistema.viewType ||
                  slimAnterior != slimMode ||
                  cinemaAnterior != configSistema.cinemaCatalogo ||
                  videosAnteriores != configSistema.videosTelaPrincipal)) {
            aplicarModoInterface();
          } else {
            limparClickPad(delayMs: 220);
            attTela();
            final revisao = interfaceRevision;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (_disposed || !ctx.mounted || !stateTela ||
                  interfaceChanging || revisao != interfaceRevision ||
                  ModalRoute.of(ctx)?.isCurrent == false) {
                return;
              }
              if (focoAnterior != null && focoAnterior.context != null &&
                  focoAnterior.canRequestFocus) {
                focusScope = escopoAnterior;
                focoAnterior.requestFocus();
              } else {
                focarCategoriaSlim(barra: categoriaEstavaEmFoco);
              }
            });
            WidgetsBinding.instance.ensureVisualUpdate();
          }
          return;
        }
        case "Interfaces":{
          // Mesmo caminho do Cfg: o pop grava a configuração e quem aplica a
          // interface é o controlador, dentro da transição protegida.
          final retorno = await PopInterfaces.abrir(
            ctx,
            jogos: listIconsInicial.take(10).toList(),
          );
          stateTela = true;
          if (retorno == "salvar") aplicarModoInterface();
          limparClickPad();
        }
        case "busca":{
          final retorno = await GamesBuscaTela.abrir(ctx);
          if(retorno == null || retorno == "cancelar"){            
            if (futuristicMode) {
              _retomarFocoAposMenuMais(
                  categoriaEstavaEmFoco: categoriaEstavaEmFoco);
              return;
            }
            // Restaura o foco após cancelar
            focusNodeIcones[selectedIndexIcone].requestFocus();
            focusScopeIcones.requestFocus();
            focusScope = focusScopeIcones;
            Timer(const Duration(milliseconds: 500), () => stateTela = true);
            attTela();
            return;
          }
          // suporte a retorno antigo (string com caminho) ou novo modelo `JogoBuscado`
          String caminhoExe;
          String nome;
          if (retorno is String) {
            caminhoExe = retorno;
            nome = retorno.split('\\').last.split('.').first;
            nome = _prettifyName(nome);
          } else {
            // assume JogoBuscado-like
            try {
              caminhoExe = retorno.exePath ?? '';
              nome = retorno.name ?? caminhoExe.split('\\').last.split('.').first;
              nome = _prettifyName(nome);
            } catch (_) {
              // fallback
              caminhoExe = '';
              nome = 'Jogo';
            }
          }

          debugPrint(nome);
          debugPrint(caminhoExe);

          List<String> campos = [];
          campos.add("item-${listIconsInicial.length}");        
          campos.add("lugar: ${listIconsInicial.length}");        
          campos.add("nome: $nome");        
          campos.add("local: $caminhoExe");        
          campos.add("img: ");        
          campos.add("imgAux: caminho/.png");
          if (retorno is JogoBuscado) {
            if (retorno.arguments.isNotEmpty) campos.add('argumentos: ${jsonEncode(retorno.arguments)}');
            if (retorno.workingDirectory?.isNotEmpty == true) {
              campos.add('diretorioTrabalho: ${retorno.workingDirectory}');
            }
          }
          IconInicial ico = IconInicial(campos);

          listIconsInicial.insert(0,ico);
          await db.attDados(listIconsInicial);

          await iniciaLitIcones();
          selectedIndexIcone = 0;
          limparClickPad();
          await Future.delayed(const Duration(milliseconds: 250));
          await salvaImgDownload();

          debugPrint("Sai navPasta");


          
          // if(retorno == "salvar"){
          //   configSistema.save();
          //   Timer(const Duration(milliseconds: 500), () => iniciaTela());
          // }
        }
        default:{
          Timer(const Duration(milliseconds: 500), () => iniciaTela());
        }
      }      

    });
    // Abas estáticas podem não ter outro frame agendado. O post-frame do Mais
    // precisa de um frame explícito para abrir também sem animação em curso.
    WidgetsBinding.instance.ensureVisualUpdate();
    debugPrint("Finalizei btnMais");
    }catch(e){
      debugPrint("ERO BTNMAIS === $e");
      // Pops().msgSimples(ctx,"ERRO = 1$e");
    }
  }

  void _retomarFocoAposMenuMais({required bool categoriaEstavaEmFoco}) {
    stateTela = true;
    limparClickPad(delayMs: 220);
    attTela();
    if (!futuristicMode) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed || !ctx.mounted || !stateTela || !futuristicMode) return;
      focarCategoriaSlim(barra: categoriaEstavaEmFoco);
    });
  }

  Future<void> _suspenderComputador() async {
    if (!Platform.isWindows) {
      throw UnsupportedError('A suspensão está disponível somente no Windows.');
    }

    const script = r'''
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
public static class WindowsPower {
  [DllImport("powrprof.dll", SetLastError = true)]
  [return: MarshalAs(UnmanagedType.U1)]
  public static extern bool SetSuspendState(
    [MarshalAs(UnmanagedType.U1)] bool hibernate,
    [MarshalAs(UnmanagedType.U1)] bool forceCritical,
    [MarshalAs(UnmanagedType.U1)] bool disableWakeEvent);
}
'@
if (-not [WindowsPower]::SetSuspendState($false, $false, $false)) { exit 1 }
''';
    final result = await Process.run('powershell.exe', [
      '-NoLogo',
      '-NoProfile',
      '-NonInteractive',
      '-WindowStyle',
      'Hidden',
      '-Command',
      script,
    ]);
    if (result.exitCode != 0) {
      throw StateError('O Windows não aceitou a solicitação.');
    }
  }

  void limparClickPad({int delayMs = 450}) {
    try {
      final paad = Provider.of<Paad>(ctx, listen: false);
      paad.click = "";
      paad.delay = true;
      paad.attTela();
      Timer(Duration(milliseconds: delayMs), () { if(!_disposed) paad.delay = false; });
    } catch (_) {}
  }
  
  Future<void> salvaImgDownload() async {
    if (_disposed || !ctx.mounted || listIconsInicial.isEmpty) return;

    final originalIndex = selectedIndexIcone.clamp(0, listIconsInicial.length - 1);
    final game = listIconsInicial[originalIndex];
    final previousFocus = FocusManager.instance.primaryFocus;
    final previousScope = focusScope;
    final categoryWasFocused = focusScopeAbaGuias.hasFocus;
    stateTela = false;
    attTela();

    try {
      final result = await Pops.popTela(ctx, SeletorImagens(nome: game.nome));
      if (_disposed || !ctx.mounted || result is! String || result.isEmpty) return;

      final novoCaminho = await WebScrap.downloadImage(result, game.nome);
      if (_disposed || !ctx.mounted) return;
      if (novoCaminho.startsWith('Erro::')) {
        ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
          SnackBar(content: Text(novoCaminho.replaceFirst('Erro:: ', ''))),
        );
        return;
      }

      var gameIndex = listIconsInicial.indexWhere((item) => identical(item, game));
      if (gameIndex < 0) {
        gameIndex = listIconsInicial.indexWhere(
          (item) => item.nome == game.nome && item.local == game.local,
        );
      }
      if (gameIndex < 0) return;

      selectedIndexIcone = gameIndex;
      listIconsInicial[gameIndex].imgStr = novoCaminho;
      imgFundoStr = novoCaminho;
      await db.attDados(listIconsInicial);
    } catch (error) {
      if (!_disposed && ctx.mounted) {
        ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
          SnackBar(content: Text('N\u00e3o foi poss\u00edvel atualizar a capa: $error')),
        );
      }
      debugPrint('Erro ao selecionar a imagem do jogo: $error');
    } finally {
      if (!_disposed && ctx.mounted) {
        stateTela = true;
        limparClickPad(delayMs: 220);
        attTela();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_disposed || !ctx.mounted) return;
          if (previousFocus?.context != null) {
            previousFocus!.requestFocus();
            focusScope = previousScope;
          } else if (futuristicMode) {
            focarCategoriaSlim(barra: categoryWasFocused);
          } else if (focusNodeIcones.isNotEmpty) {
            focusScope = focusScopeIcones;
            focusScopeIcones.requestFocus();
            focusNodeIcones[selectedIndexIcone.clamp(0, focusNodeIcones.length - 1)].requestFocus();
          }
          attTela();
        });
      }
    }
  }

  escutaPad(String event) async {    
    try{
      event = MovimentoSistema.normalizaEntrada(event);
      if(!stateTela || event == "") return;
      if (compactNavigation) {
        comandoSlim(event);
        Provider.of<Paad>(ctx, listen: false).click = '';
        return;
      }
      if (_controleVideosAtivo && noticiaPopupAberta == null) {
        _comandoVideos(event);
        final pad = ctx.read<Paad?>();
        if (pad != null && pad.click == event) {
          pad.click = '';
          pad.attTela();
        }
        return;
      }
      if (event == 'START') {
        btnMais();
        return;
      }
      SonsSistema.clickRetroAtivo =
          selectedIndexAbaGuias == 0 && cardGamesRetro && !cardGamesGrid;

      // Intercept: popup de notícia aberto — roteamento A=2 e B=3 para popup
      if (noticiaPopupAberta != null) {
        if (event == "3") {
          fecharNoticiaPopup?.call(); // fecha o pop, foco volta automaticamente
          noticiaPopupAberta = null;
          fecharNoticiaPopup = null;
        } else if (event == "2") {
          final url = noticiaPopupAberta!.url;
          final cb = fecharNoticiaPopup;
          noticiaPopupAberta = null;
          fecharNoticiaPopup = null;
          cb?.call();
          if (url.isNotEmpty) unawaited(sairDaTelaMedia(url, 'Lendo notícia.'));
        }
        return;
      }



      if( event == "4"){
        // JogosExistentes je = JogosExistentes();
        // List<JogoEncontrado> jogosE = await je.buscarJogosInstalados();

        // List<String> itens = [];

        // for( var jogo in jogosE ) {
        //   itens.add(jogo.nome);
        // }
        // await mostrarPopLista(
        //   context: ctx,
        //   titulo: "Comandos Salvos",
        //   itens: itens,
        //   onItemSelecionado: (item) {
        //     // TecladoCtrl.enviarComandoSequencia(item);
        //   },
        // );
      }

      if((event == "RB"||event=="LB") && focusScope != focusScopeVideos){
        // Na aba de cinema, LB/RB podem estar servindo de avanço e retrocesso
        // do trailer em tela cheia. A tela diz se consumiu; se não consumiu,
        // segue sendo troca de aba como em todo o resto do launcher.
        if(!(selectedIndexAbaGuias == 1 &&
            (cinemaPadHandler?.call(event) ?? false))){
          movAbaGuias(event);
        }}
      else if(focusScope == focusScopeIcones && selectedIndexAbaGuias == 0){
        movIcones(event);}
      else if(focusScope == focusScopeCardInf && selectedIndexAbaGuias == 0){
        movCardInf(event);}
      else if(focusScope == focusScopeNoticias && selectedIndexAbaGuias == 0){
        movNoticias(event);}
      else if(focusScope == focusScopeCinema && selectedIndexAbaGuias == 1){
        movFilmes(event);}
      else if(focusScope == focusScopeMusica && selectedIndexAbaGuias == 2){
        movMusica(event);}
      else if(focusScope == focusScopeLoja && selectedIndexAbaGuias == 3){
        movLoja(event);}      
    }catch(erro){
      debugPrint("ERRO ESCUTA PAD CLICK$erro");
    }
    if(event == "HOME" ){
      home = true;
      Provider.of<Paad>(ctx, listen: false).click = "";
      debugPrint("Tela resetada");
      iniciaTela();
      Provider.of<Paad>(ctx, listen: false).attTela();
    }    
    Provider.of<Paad>(ctx, listen: false).click = "";
    Provider.of<Paad>(ctx, listen: false).attTela();
  }


  bool get _controleVideosAtivo => selectedIndexAbaGuias == 0 &&
      (focusScope == focusScopeVideos ||
          (videoAtivo && focusScope == focusScopePlayerVideo));

  void _lembrarEscopoAntesDosVideos() {
    if (focusScope != focusScopeVideos && focusScope != focusScopePlayerVideo) {
      _escopoAntesDosVideos = focusScope;
    }
  }

  void focarNavegadorVideos() {
    _lembrarEscopoAntesDosVideos();
    imersaoVideos = false;
    focusScope = focusScopeVideos;
    if (cardGamesModerno && focusNodeVideos.isNotEmpty) {
      focusNodeVideos[selectedIndexVideo.clamp(0, focusNodeVideos.length - 1)]
          .requestFocus();
    } else {
      focusScopeVideos.requestFocus();
    }
    attTela();
  }

  void focarPlayerVideo() {
    if (!videoAtivo || mouseBloqueado) return;
    focusScope = focusScopePlayerVideo;
    focusScopePlayerVideo.requestFocus();
    attTela();
  }

  int _indiceDaPaginaVideo(int pagina) =>
      (pagina - paginaInicialVideos) % videosYT.length;

  void paginaVideosMudou(int pagina) {
    if (_disposed || videosYT.isEmpty || pagina == paginaSelecionadaVideos) {
      return;
    }
    paginaSelecionadaVideos = pagina;
    selectedIndexVideo = _indiceDaPaginaVideo(pagina);
    attTela();
  }

  void _fixarPaginaVideos() {
    if (paginasVideos.positions.length != 1 || videosYT.length < 2) return;
    final pagina = paginasVideos.page?.round();
    if (pagina == null) return;
    paginasVideos.jumpToPage(pagina);
    paginaVideosMudou(pagina);
  }

  void focoNavegadorVideosMudou(bool temFoco) {
    if (_disposed) return;
    if (temFoco) {
      _lembrarEscopoAntesDosVideos();
      focusScope = focusScopeVideos;
      _fixarPaginaVideos();
    } else if (!videoAtivo && focusScope == focusScopeVideos) {
      final anterior = _escopoAntesDosVideos;
      focusScope = anterior?.context != null ? anterior! : focusScopeIcones;
      _escopoAntesDosVideos = null;
    }
    attTela();
  }

  void focoPlayerVideoMudou(bool temFoco) {
    if (_disposed) return;
    if (temFoco) focusScope = focusScopePlayerVideo;
    attTela();
  }

  void mudarPaginaVideos(int direcao) {
    if (videosYT.length < 2 || paginasVideos.positions.length != 1) return;
    final pagina = paginasVideos.page?.round();
    if (pagina == null || pagina + direcao < 0) return;
    unawaited(paginasVideos.animateToPage(
      pagina + direcao,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    ));
  }

  void _sairDoNavegadorVideos() {
    _pararVideoPrincipal();
    videoAtivo = false;
    imersaoVideos = false;
    final anterior = _escopoAntesDosVideos;
    _escopoAntesDosVideos = null;
    focusScope = anterior?.context != null ? anterior! : focusScopeIcones;
    final destino = focusScope;
    attTela();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed && focusScope == destino) destino.requestFocus();
    });
  }

  void _comandoVideos(String event) {
    if (event.isEmpty || mouseBloqueado || interfaceChanging ||
        ModalRoute.of(ctx)?.isCurrent == false) {
      return;
    }
    if (focusScope == focusScopePlayerVideo) {
      _comandoPlayerVideo(event);
      return;
    }
    switch (event) {
      case 'ESQUERDA':
      case 'DIREITA':
        if (cardGamesModerno) {
          MovimentoSistema.direcaoListView(focusScopeVideos, event);
        } else {
          SonsSistema.directionAtual();
          mudarPaginaVideos(event == 'ESQUERDA' ? -1 : 1);
        }
      case 'CIMA':
        videoAtivo ? focarPlayerVideo() : _sairDoNavegadorVideos();
      case '3':
        _sairDoNavegadorVideos();
      case '2':
        SonsSistema.click();
        _fixarPaginaVideos();
        unawaited(abrirVideoPrincipal(selectedIndexVideo));
    }
  }

  void _comandoPlayerVideo(String event) {
    final playback = mediaPlayback;
    if (playback == null) return;
    switch (event) {
      case '2':
      case 'START':
        playback.wantsPlay ? playback.pause() : playback.play();
      case '3':
      case 'BAIXO':
        focarNavegadorVideos();
      case 'CIMA':
      case 'R3':
        imersaoVideos = !imersaoVideos;
        attTela();
      case 'LB':
      case 'RB':
        if (playback.duration > Duration.zero) {
          playback.seek(playback.position +
              Duration(seconds: event == 'LB' ? -10 : 10));
        }
      default:
        if (!MovimentoSistema.ehGatilho(event)) return;
        final partes = event.split('-');
        final pressao = partes.length == 1 ? 255.0 : double.tryParse(partes[1]);
        if (pressao == null || !pressao.isFinite || pressao < 30) return;
        final agora = DateTime.now();
        final ultimo = _ultimoAjusteVolumeVideo;
        if (ultimo != null &&
            agora.difference(ultimo) < const Duration(milliseconds: 150)) {
          return;
        }
        final novoVolume = (_volumeVideo + (partes.first == 'RT' ? 5 : -5))
            .clamp(0.0, 100.0);
        if (novoVolume == _volumeVideo) return;
        _ultimoAjusteVolumeVideo = agora;
        _volumeVideo = novoVolume;
        playback.setVolume(_volumeVideo);
        _ocultarIndicadorVolumeVideo?.cancel();
        _ocultarIndicadorVolumeVideo = Timer(
          const Duration(milliseconds: 1400),
          () {
            _ocultarIndicadorVolumeVideo = null;
            attTela();
          },
        );
        attTela();
    }
  }

  sairDaTelaMedia(String url, String texto)async {
      final escopoAnterior = focusScope;
      final focoAnterior = FocusManager.instance.primaryFocus;
      try {
      gameIniciado = true;
      stateTela = false; // Desativa eventos durante o processo
      // Liberar Tela do sistema
      Provider.of<JanelaCtrl>(ctx, listen: false).telaPresaReverse(usarEstado: true, estado: false);
      // Ativar Mouse
      await Provider.of<Paad>(ctx, listen: false).ativaMouse(usarEstado: true,  estado: true);
      await NavWebCtrl.openLink(url);
      await Pops().carregandoGames(ctx, texto);
      
      JanelaCtrl.restoreWindow();
      await Future.delayed(const Duration(milliseconds: 350));
      await JanelaCtrl.garantirFocoSeNaFrente();
      await Provider.of<Paad>(ctx, listen: false).ativaMouse(usarEstado: true,  estado: false);
      // Trava na tela novamente
      Provider.of<JanelaCtrl>(ctx, listen: false).telaPresaReverse(usarEstado: true, estado: true);
      
      // Delay antes de reativar eventos para evitar cliques duplos
      await Future.delayed(const Duration(milliseconds: 300));
      } finally {
        if (!_disposed && ctx.mounted) {
          gameIniciado = false;
          stateTela = true;
          limparClickPad();
          focusScope = escopoAnterior;
          attTela();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_disposed || !ctx.mounted || !stateTela || interfaceChanging) return;
            if (selectedIndexAbaGuias == 1) {
              restaurarFocoCinema();
            } else if (focoAnterior != null && focoAnterior.context != null &&
                focoAnterior.canRequestFocus) {
              focoAnterior.requestFocus();
            } else {
              escopoAnterior.requestFocus();
            }
          });
        }
      }
  }

  void movAbaGuias(String event) {
    if (event != 'LB' && event != 'RB') return;
    final passo = event == 'LB' ? -1 : 1;
    selecionarAbaGuias(
        (selectedIndexAbaGuias + passo).clamp(0, listAbaGuias.length - 1));
  }

  void selecionarAbaGuias(int destino) {
    if (_disposed || emPrevia || mouseBloqueado || interfaceChanging || videoAtivo ||
        destino == selectedIndexAbaGuias) {
      return;
    }
    focusNodeAbaGuias[destino].requestFocus();
    if(destino == 0){
      focusScope = cardGamesGrid && cardInf ? focusScopeCardInf : focusScopeIcones;
      cardGamesGrid && cardInf ? focusNodeCardInf[selectedIndexCardInfo].requestFocus() : focusNodeIcones[selectedIndexIcone].requestFocus();
    }
    if(destino == 2){
      focusScope = focusScopeMusica;
      if(focusNodeMusica.isNotEmpty) focusNodeMusica[selectedIndexMusica].requestFocus();
    }
    if(destino == 3){
      focusScope = focusScopeLoja;
      if(focusNodeLoja.isNotEmpty) focusNodeLoja[selectedIndexLoja].requestFocus();
    }
    unawaited(_selecionarAbaGuias(destino));
  }

  movCardGrid(String event) async {    
    if(gameIniciado) {
      if(event == "3") Navigator.pop(ctx);
      return;
    }
    if (cardInf) return movCardInf(event);

    MovimentoSistema.direcaoListView(focusScope, event);
    if (event == "START") {
      btnMais();
    }else if (event == "2"){
      if(!cardInf){
        abrirCardInfDoJogoAtual();
      }
    }else if (event == 'SELECT'){
      trocaViewIcones();
    }
  
  }
  
  movMusica(String event) async {
    if (!compactNavigation) MovimentoSistema.direcaoListView(focusScope, event);
    if(gameIniciado) {
      if(event == "3") Navigator.pop(ctx);
      return;
    }
    if (event == "START") {
      await adicionarMediaCard(musc);
      return;
    }
    if (event == "SELECT"){
      await opcoesMediaCard(musc);
      return;
    }
    if (event == "2"){
      final indexUsado = selectedIndexMusica;
      final url = listMusica[indexUsado].url;
      await moverMediaUsadaParaTopo(musc, indexUsado);
      await sairDaTelaMedia(url, "Festa Ativa!");
      // Garantir que o foco volte para o escopo correto após abrir o arquivo
      focusNodeMusica[selectedIndexMusica].requestFocus();
      focusScopeMusica.requestFocus();
      focusScope = focusScopeMusica;
    }
  }

  movFilmes(String event) async {
    // A tela de catálogo anda sozinha pelo mosaico; só o que ela não consome
    // segue para a navegação por foco e para os cartões de canal.
    if (cinemaPadHandler?.call(event) ?? false) return;
    if (!compactNavigation) MovimentoSistema.direcaoListView(focusScope, event);
    if(gameIniciado) {
      if(event == "3") Navigator.pop(ctx);
      return;
    }
    if (event == "START") {
      await adicionarMediaCard(cine);
      return;
    }
    if (event == "SELECT"){
      await opcoesMediaCard(cine);
      return;
    }
    if (event == "2"){
      final indexUsado = selectedIndexCinema;
      final url = listCinema[indexUsado].url;
      await moverMediaUsadaParaTopo(cine, indexUsado);
      await sairDaTelaMedia(url, "Comendo pipoca.");
      // Garantir que o foco volte para o escopo correto após abrir o arquivo
      restaurarFocoCinema();
    }
  }

  movLoja(String event) async {
    if (!compactNavigation) MovimentoSistema.direcaoListView(focusScope, event);
    if(gameIniciado) {
      if(event == "3") Navigator.pop(ctx);
      return;
    }
    if (event == "2"){
      final lojaAtual = listLojas[selectedIndexLoja];
      if (lojaAtual.descobrir) {
        await abrirTelaInterna(const DescobrirTela());
      } else if (lojaAtual.interna) {
        await abrirTelaInterna(
            LauncherNavigationSounds(child: buildLojaScreen()));
      } else {
        await sairDaTelaMedia(lojaAtual.url, "Abrindo ${lojaAtual.nome}.");
      }
      focusScopeLoja.requestFocus();
      focusScope = focusScopeLoja;
      if(focusNodeLoja.isNotEmpty) focusNodeLoja[selectedIndexLoja].requestFocus();
    }
  }

  Future<void> abrirTelaInterna(Widget tela) async {
    final libraryRevision = InstalledGameLibrary.revision;
    final oldScope = focusScope;
    final oldFocus = FocusManager.instance.primaryFocus;
    final previousVideo = mediaPlayback;
    final resumeVideo = previousVideo?.wantsPlay ?? false;
    final previousBackground = bgPlayback;
    final resumeBackground = previousBackground?.wantsPlay ?? false;
    stateTela = false;
    Provider.of<Paad>(ctx, listen: false).click = '';
    mediaPlayback?.pause();
    bgPlayback?.pause();
    attTela();
    try {
      await abrirTelaLauncher<void>(ctx, tela);
    } finally {
      if (!_disposed) {
        if (libraryRevision != InstalledGameLibrary.revision) {
          selectedIndexIcone = 0;
          await iniciaLitIcones();
        }
        if (!_disposed) {
          stateTela = true;
          focusScope = oldScope;
          if (oldFocus?.context != null) {
            oldFocus?.requestFocus();
          } else {
            focusNodeIcones.first.requestFocus();
          }
          if (resumeVideo && identical(previousVideo, mediaPlayback)) mediaPlayback?.play();
          if (resumeBackground && identical(previousBackground, bgPlayback)) bgPlayback?.play();
          limparClickPad();
          attTela();
        }
      }
    }
  }

  movNoticias(String event){
    try{
      MovimentoSistema.direcaoListView(focusScopeNoticias, event);
      if(event == "CIMA"){
        // Sobe para o strip de ícones
        focusScopeIcones.requestFocus();
        focusScope = focusScopeIcones;
        focusNodeIcones[selectedIndexIcone].requestFocus();
        attTela();
      }
      if(event == "BAIXO"){
        // No modo moderno vai direto se há vídeos; senão usa gate completo
        final podeIr = cardGamesModerno
            ? videosYT.isNotEmpty && focusNodeVideos.isNotEmpty
            : exibirVideos;
        if(podeIr){
          focarNavegadorVideos();
        }
      }
      if(event == "3"){
        // Volta para ícones (botão B/Backspace)
        focusScopeIcones.requestFocus();
        focusScope = focusScopeIcones;
        focusNodeIcones[selectedIndexIcone].requestFocus();
        attTela();
      }
      if(event == "2"){
        // Abre a notícia selecionada
        if(abrirNoticiaCallback != null && noticias.isNotEmpty){
          abrirNoticiaCallback!(noticias[selectedIndexNoticia]);
        }
      }
    }catch(e){
      debugPrint("ERRO movNoticias $e");
    }
  }

  movCardInf(String event) async {
    try{
      String result = MovimentoSistema.direcaoListView(focusScope, event);
      if(gameIniciado) {
        if(event == "3") Navigator.pop(ctx);
        return;
      }
      if(result == MovimentoSistema.horizontal || result == MovimentoSistema.vertical  ){
        if(event=="BAIXO"){
          // No modo moderno, BAIXO vai para as notícias
          if(cardGamesModerno){
            focusScopeNoticias.requestFocus();
            focusScope = focusScopeNoticias;
            if (focusNodeNoticias.isNotEmpty) focusNodeNoticias[selectedIndexNoticia.clamp(0, focusNodeNoticias.length - 1)].requestFocus();
            attTela();
          } else {
            debugPrint("Lista VIDEOS :${videosYT.length}");
            if(exibirVideos){
              focarNavegadorVideos();
            }
          }
        }
      }else if(event == "3"){
        cardInf = false;
        focusScopeIcones.requestFocus();
        focusScope = focusScopeIcones;
        focusNodeIcones[selectedIndexIcone].requestFocus();
        attTela();
      }else if (event == "2" && selectedIndexCardInfo == 1){
        await btnFecharJogoAberto();
      }else if (event == "2" && selectedIndexCardInfo == 0){
        btnEntrar();
      }else if (event == "START"){
        btnMais();
      }
    }catch(e){
      debugPrint("ERRO CLICK PAD CARD INF $e");
    }
  
  }

  movIcones(String event){
     try{
      if(gameIniciado) {
        if(event == "3") Navigator.pop(ctx);
        return;
      }
      if (transversalMode) {
        if (event == 'ESQUERDA' || event == 'DIREITA') {
          if (listIconsInicial.isEmpty) return;
          final direction = event == 'DIREITA' ? 1 : -1;
          final nextIndex = listIconsInicial.length >= 4
              ? (selectedIndexIcone + direction + listIconsInicial.length) %
                  listIconsInicial.length
              : (selectedIndexIcone + direction)
                  .clamp(0, listIconsInicial.length - 1)
                  .toInt();
          if (nextIndex != selectedIndexIcone) {
            selectedIndexIcone = nextIndex;
            focusScope = focusScopeIcones;
            focusScopeIcones.requestFocus();
            SonsSistema.directionAtual();
            attTela();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!_disposed &&
                  transversalMode &&
                  selectedIndexAbaGuias == 0 &&
                  nextIndex < focusNodeIcones.length) {
                focusNodeIcones[nextIndex].requestFocus();
              }
            });
          }
        } else if (event == 'SELECT') {
          trocaViewIcones();
        } else if (event == '2') {
          btnEntrar();
        }
        return;
      }
      if(cardGamesGrid) return movCardGrid(event);

      // No modo moderno, CIMA vai para o card glass (inferior direito)
      if(event == "CIMA" && cardGamesModerno){
        focusScopeCardInf.requestFocus();
        focusScope = focusScopeCardInf;
        focusNodeCardInf[selectedIndexCardInfo].requestFocus();
        attTela();
        return;
      }

      // No modo moderno, BAIXO vai para as notícias
      if(event == "BAIXO" && cardGamesModerno){
        focusScopeNoticias.requestFocus();
        focusScope = focusScopeNoticias;
        if (focusNodeNoticias.isNotEmpty) focusNodeNoticias[selectedIndexNoticia.clamp(0, focusNodeNoticias.length - 1)].requestFocus();
        attTela();
        return;
      }

      String result = MovimentoSistema.direcaoListView(focusScope, event);

      if(result == MovimentoSistema.horizontal || result == MovimentoSistema.vertical  ){
        // desativado temporariamente
        //verificar se a opçao de ver videos esta ativa e se tem videos para mostrar
        if(event=="BAIXO" && exibirVideos){
          focarNavegadorVideos();
        }
      }
      
      if (event == 'SELECT')trocaViewIcones();
      if (event == "START")btnMais();      
      if (event == "2"){
        if(cardGamesModerno){
          abrirCardInfDoJogoAtual();
        } else {
          btnEntrar();
        }
      }
      // if(event == "4")mostrarBottomSheet();
      
    }catch(e){
      debugPrint(e.toString());
      // Pops().msgSimples(ctx,"ERRO = 1$e");
    }
  }

  trocaViewIcones() async {
    if (slimMode || interfaceChanging) return;
    // SELECT alterna entre o Grid e o modo salvo nas configurações. Trocar o
    // corpo direto, com um `attTela()` só, montava a apresentação nova no
    // mesmo quadro em que a antiga saía — o mesmo conflito da troca pelas
    // configurações. Passa pela transição, como todas as outras trocas.
    _trocarApresentacao(() => _recalcularModos(forcarGrid: !cardGamesGrid));
  }

  /// Troca a apresentação em dois quadros: desmonta a antiga, monta a nova.
  ///
  /// Nenhum corpo pode entrar no mesmo quadro em que outro sai: todos anexam
  /// o mesmo `focusScopeIcones`, e `PrincipalPage` desenha a tela de
  /// passagem enquanto `interfaceChanging` estiver ligado. É o mesmo desenho
  /// de [aplicarModoInterface], com as mesmas guardas de revisão.
  void _trocarApresentacao(void Function() aplicar) {
    if (_disposed) return;
    final revision = ++interfaceRevision;
    interfaceChanging = true;
    FocusManager.instance.primaryFocus?.unfocus();
    limparClickPad();
    aplicar();
    cardInf = false;
    attTela();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Desmonta a árvore antiga primeiro; só então monta a nova.
      if (_disposed || revision != interfaceRevision) return;
      interfaceChanging = false;
      attTela();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_disposed || !stateTela || revision != interfaceRevision) return;
        focarCategoriaSlim();
      });
    });
  }
  

  

  
  KeyEventResult keyPress(KeyEvent key) {
    if (key is! KeyDownEvent && key is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_controleVideosAtivo) {
      final event = switch (key.logicalKey) {
        LogicalKeyboardKey.arrowUp => 'CIMA',
        LogicalKeyboardKey.arrowDown => 'BAIXO',
        LogicalKeyboardKey.arrowLeft => 'ESQUERDA',
        LogicalKeyboardKey.arrowRight => 'DIREITA',
        LogicalKeyboardKey.numpadEnter || LogicalKeyboardKey.space => '2',
        _ => MovimentoSistema.convertKeyBoard(key.logicalKey.keyLabel),
      };
      if (event.isNotEmpty) {
        if (!mouseBloqueado && noticiaPopupAberta == null &&
            (key is! KeyRepeatEvent || event == 'ESQUERDA' ||
                event == 'DIREITA' || event == 'LB' || event == 'RB')) {
          _comandoVideos(event);
        }
        return KeyEventResult.handled;
      }
    }
    final abrirMais = key.character == '+' ||
        key.logicalKey == LogicalKeyboardKey.numpadAdd ||
        (key.logicalKey == LogicalKeyboardKey.equal &&
            HardwareKeyboard.instance.isShiftPressed);
    if (abrirMais) {
      if (key is KeyDownEvent && stateTela && telaIniciada &&
          noticiaPopupAberta == null) {
        btnMais();
      }
      return KeyEventResult.handled;
    }
    final event = MovimentoSistema.convertKeyBoard(key.logicalKey.keyLabel);
    escutaPad(event);
    return KeyEventResult.ignored;
  }

  





}

class LojaGame {
  final bool interna;
  final String nome;
  final String subtitulo;
  final String url;
  final Color cor;

  /// Desenho usado enquanto a loja não tem logo, e sempre que o PNG faltar ou
  /// não puder ser lido. Nenhum bloco fica vazio por causa de um arquivo.
  final IconData icone;

  /// Caminho do PNG da logo em `assets/Lojas/`. Vazio mantém o ícone.
  final String logo;

  /// Abre o carrossel Descobrir dentro do launcher, em vez do navegador.
  final bool descobrir;

  const LojaGame({
    this.interna = false,
    required this.nome,
    required this.subtitulo,
    required this.url,
    required this.cor,
    required this.icone,
    this.logo = '',
    this.descobrir = false,
  });
}
