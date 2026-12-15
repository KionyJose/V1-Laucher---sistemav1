import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

import '../../Tela/Tela Principal/PrincipalCtrl.dart';
import '../../Controllers/video_audio_focus.dart';
import '../../Widgets/launcher_window_controls.dart';
import '../../System/game_discovery/game_artwork_service.dart';
import '../../System/game_discovery/installed_game_discovery.dart';
import '../launcher_pad_scope.dart';
import '../futuristic_artwork.dart';
import 'gta_vi_backdrop.dart';
import 'gta_vi_content.dart';
import 'gta_vi_widgets.dart';
import 'gta_vi_app_icon.dart';
import 'gta_vi_previews.dart';
import 'gta_vi_media_card.dart';
import 'gta_vi_launch.dart';
import 'gta_vi_audio.dart';

class GtaViBody extends StatefulWidget {
  const GtaViBody({super.key, required this.ctrl});
  final PrincipalCtrl ctrl;

  @override
  State<GtaViBody> createState() => _GtaViBodyState();
}

class _GtaViBodyState extends State<GtaViBody> with WindowListener {
  static const _tabs = [
    'Jogos',
    'Cinema',
    'Música',
    'Loja',
    'Vídeos',
    'Notícias'
  ];
  final _primaryAction = FocusNode();
  final _focusRoot = FocusScopeNode(debugLabel: 'GTA interface');
  final _gameBackground = ValueNotifier<String?>(null);
  final _random = Random();
  final _sceneQueue = <int>[];
  bool _routeWasCurrent = false, _restoreFocus = true;
  bool _focusScheduled = false;
  final _tabsScroll = ScrollController();
  final _tabKeys = List.generate(_tabs.length, (_) => GlobalKey());
  final _previews = GlobalKey<GtaViPreviewsState>();
  final _motion = ValueNotifier(Offset.zero);
  final _gamesScroll = ScrollController();
  final _discovery = InstalledGameDiscovery();
  late final _audio = GtaViAudio();
  Timer? _audioTimer;
  late final _artwork = GameArtworkService(_discovery);
  int _gameFocusRevision = 0;
  final _contentKeys = [
    GlobalKey<GtaViContentState>(),
    GlobalKey<GtaViContentState>()
  ];
  int _section = 0, _scene = 0;
  bool _busy = false, _foreground = true;
  PrincipalCtrl get ctrl => widget.ctrl;
  bool get _active =>
      !ctrl.emPrevia &&
      _foreground &&
      !_busy &&
      !ctrl.mouseBloqueado &&
      (ModalRoute.of(context)?.isCurrent ?? false);

  @override
  void initState() {
    super.initState();
    _section = 0;
    ctrl.selectedIndexAbaGuias = 0;
    _scene = _pickScene();
    if (ctrl.emPrevia) return;
    ctrl.restaurarFocoGta = _restoreFromLauncher;
    FocusManager.instance.addListener(_updateGameBackground);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusSection();
    });
    if (Platform.isWindows) windowManager.addListener(this);
    VideoAudioFocus.blocked.addListener(_syncAudio);
    _audioTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (mounted) {
        _syncAudio();
        _maintainFocus();
      }
    });
  }

  @override
  void dispose() {
    if (ctrl.restaurarFocoGta == _restoreFromLauncher) {
      ctrl.restaurarFocoGta = null;
    }
    FocusManager.instance.removeListener(_updateGameBackground);
    _focusRoot.dispose();
    _gameBackground.dispose();
    VideoAudioFocus.blocked.removeListener(_syncAudio);
    _audioTimer?.cancel();
    if (!ctrl.emPrevia) unawaited(_audio.dispose());
    if (Platform.isWindows) windowManager.removeListener(this);
    _primaryAction.dispose();
    _tabsScroll.dispose();
    _gamesScroll.dispose();
    if (!ctrl.emPrevia) _artwork.dispose();
    _discovery.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  void onWindowFocus() {
    if (mounted) setState(() => _foreground = true);
    _restoreFocus = true;
    if (mounted) _syncAudio();
  }

  @override
  void onWindowBlur() {
    if (mounted) setState(() => _foreground = false);
    if (mounted) _syncAudio();
  }

  void _syncAudio() => _audio.sync(
      active: _active && ctrl.stateTela && !ctrl.gameIniciado);

  int _pickScene() {
    if (_sceneQueue.isEmpty) {
      _sceneQueue.addAll(
          List.generate(GtaViScene.values.length, (i) => i)..shuffle(_random));
      if (_sceneQueue.length > 1 && _sceneQueue.last == _scene) {
        final first = _sceneQueue.first;
        _sceneQueue[0] = _sceneQueue.last;
        _sceneQueue[_sceneQueue.length - 1] = first;
      }
    }
    return _sceneQueue.removeLast();
  }

  void _nextScene() => setState(() => _scene = _pickScene());

  void _updateGameBackground() {
    if (!mounted) return;
    final libraryFocused =
        _focusRoot.hasFocus && ctrl.focusScopeIcones.hasFocus && !_busy;
    final games = ctrl.listIconsInicial;
    _gameBackground.value = libraryFocused && games.isNotEmpty
        ? games[ctrl.selectedIndexIcone.clamp(0, games.length - 1)].imgStr
        : null;
  }

  void _maintainFocus() {
    final current = ModalRoute.of(context)?.isCurrent ?? false;
    if (!current) {
      _routeWasCurrent = false;
      return;
    }
    if (!_active || !ctrl.stateTela || ctrl.gameIniciado) return;
    final primary = FocusManager.instance.primaryFocus;
    final hasTarget =
        _focusRoot.hasFocus && primary != null && primary is! FocusScopeNode;
    if (_routeWasCurrent && !_restoreFocus && hasTarget) return;
    if (_focusScheduled) return;
    _focusScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusScheduled = false;
      if (!mounted || !_active || !ctrl.stateTela) return;
      _routeWasCurrent = true;
      _restoreFocus = false;
      _focusSection();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  // A entrada e o retorno do launcher também passam pelo controlador comum.
  // No GTA, esse caminho deve apontar aos destaques, e não à biblioteca.
  void _restoreFromLauncher() {
    if (!mounted) return;
    _restoreFocus = true;
    _maintainFocus();
  }

  void _showSection(int section) {
    if (_busy || ctrl.mouseBloqueado || section == _section) return;
    final direction = (_section == _tabs.length - 1 && section == 0)
        ? 1.0
        : (_section == 0 && section == _tabs.length - 1)
            ? -1.0
            : (section - _section).sign.toDouble();
    ++_gameFocusRevision;
    _gameBackground.value = null;
    setState(() {
      _section = section;
      _scene = _pickScene();
    });
    ctrl.selectedIndexAbaGuias = section < 4 ? section : 0;
    final revision = _gameFocusRevision;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _section == section && revision == _gameFocusRevision) {
        final tabContext = _tabKeys[section].currentContext;
        if (tabContext != null) {
          unawaited(Scrollable.ensureVisible(tabContext,
              alignment: .5,
              duration: Duration(
                  milliseconds:
                      MediaQuery.disableAnimationsOf(context) ? 0 : 160)));
        }
        _focusSection();
        _motion.value += Offset(direction, 0);
      }
    });
  }

  void _collapse() => _showSection(0);

  Future<void> _openNewsSource(String url) async {
    await ctrl.sairDaTelaMedia(url, 'Lendo notícias de GTA VI.');
  }

  void _focusSection({bool results = false}) {
    if (_section == 0) {
      ++_gameFocusRevision;
      _gameBackground.value = null;
      _previews.currentState?.focusVideos();
      return;
    }
    if (_section >= 4) {
      _contentKeys[_section - 4]
          .currentState
          ?.focusEntry(preferResults: results);
      return;
    }
    final nodes = switch (_section) {
      1 => ctrl.focusNodeCinema,
      2 => ctrl.focusNodeMusica,
      3 => ctrl.focusNodeLoja,
      _ => ctrl.listIconsInicial.isEmpty ? <FocusNode>[] : ctrl.focusNodeIcones,
    };
    if (nodes.isNotEmpty) {
      if (_section == 0) {
        _focusGame(ctrl.selectedIndexIcone, enter: true);
      } else {
        nodes.first.requestFocus();
      }
    } else if (_section == 0) {
      _primaryAction.requestFocus();
    } else {
      _focusGame(ctrl.selectedIndexIcone, enter: true);
    }
  }

  bool _command(String command) {
    if (_busy || ctrl.mouseBloqueado) return true;
    command = switch (command) { 'L1' => 'LB', 'R1' => 'RB', _ => command };
    if (ctrl.focusScopeIcones.hasFocus &&
        (command == 'ESQUERDA' || command == 'DIREITA')) {
      _focusGame(ctrl.selectedIndexIcone + (command == 'DIREITA' ? 1 : -1));
      return true;
    }
    if (ctrl.focusScopeIcones.hasFocus && command == 'CIMA') {
      ++_gameFocusRevision;
      if (_section == 0) {
        _previews.currentState?.focusVideos();
      } else {
        _focusSection(results: true);
      }
      return true;
    }
    if (ctrl.focusScopeIcones.hasFocus && command == 'BAIXO') return true;
    if (_section == 0 && (_previews.currentState?.hasFocus ?? false)) {
      if (command == 'ESQUERDA' || command == 'DIREITA') {
        _previews.currentState!.focusHorizontal(command == 'DIREITA');
        return true;
      }
      if (command == 'BAIXO') {
        _focusGame(ctrl.selectedIndexIcone, enter: true);
        return true;
      }
      if (command == 'CIMA') {
        _primaryAction.requestFocus();
        return true;
      }
    }
    if (_section >= 4 &&
        (_contentKeys[_section - 4].currentState?.handleDirection(command) ??
            false)) {
      return true;
    }
    if (command == 'START') {
      unawaited(ctrl.btnMais());
      return true;
    }
    if (command == 'LB' || command == 'RB') {
      final next = (_section + (command == 'RB' ? 1 : -1)) % _tabs.length;
      _showSection(next);
      return true;
    }
    if (command == '3') {
      if (_section != 0) {
        _collapse();
      } else {
        _focusSection();
      }
      return true;
    }
    return false;
  }

  void _focusGame(int requested, {bool enter = false}) {
    if (_section >= 4 || ctrl.listIconsInicial.isEmpty) return;
    final index = requested.clamp(0, ctrl.listIconsInicial.length - 1);
    final revision = ++_gameFocusRevision;
    _selectGame(index);
    if (!_gamesScroll.hasClients) return;
    final position = _gamesScroll.position;
    final target = (index * 82.0 - position.viewportDimension / 2 + 36)
        .clamp(0.0, position.maxScrollExtent);
    unawaited(_gamesScroll
        .animateTo(target,
            duration: Duration(
                milliseconds:
                    MediaQuery.disableAnimationsOf(context) ? 0 : 180),
            curve: Curves.easeOutCubic)
        .then((_) {
      if (mounted &&
          _active &&
          (enter || ctrl.focusScopeIcones.hasFocus) &&
          revision == _gameFocusRevision &&
          _section < 4 &&
          index < ctrl.focusNodeIcones.length) {
        ctrl.focusNodeIcones[index].requestFocus();
      }
    }));
  }

  void _selectGame(int index) {
    if (_busy ||
        ctrl.mouseBloqueado ||
        index < 0 ||
        index >= ctrl.listIconsInicial.length) {
      return;
    }
    ctrl.selectedIndexIcone = index;
    ctrl.selectedIndexAbaGuias = 0;
    ctrl.imgFundoStr = ctrl.listIconsInicial[index].imgStr;
    ctrl.attTela();
    _updateGameBackground();
  }

  Future<void> _launch(int index) async {
    if (_busy || ctrl.mouseBloqueado || _section >= 4) return;
    _selectGame(index);
    if (index < 0 || index >= ctrl.listIconsInicial.length) return;
    final game = ctrl.listIconsInicial[index];
    setState(() => _busy = true);
    final ready = ValueNotifier(false);
    final animation = GlobalKey<GtaViLaunchState>();
    final navigator = Navigator.of(context);
    late final DialogRoute<void> route;
    bool returning = false;

    Future<void> returnToLauncher() async {
      if (returning || !route.isActive) return;
      returning = true;
      await animation.currentState?.leave();
      if (route.isCurrent) navigator.pop();
    }

    route = DialogRoute<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.transparent,
        builder: (dialogContext) => ValueListenableBuilder<bool>(
              valueListenable: ready,
              builder: (_, started, __) => PopScope<void>(
                  canPop: false,
                  onPopInvokedWithResult: (didPop, _) {
                    if (!didPop && started) unawaited(returnToLauncher());
                  },
                  child: LauncherPadScope(
                    menu: false,
                    onCommand: (command) {
                      if (started && (command == '2' || command == '3')) {
                        unawaited(returnToLauncher());
                      }
                      return true;
                    },
                    child: Dialog.fullscreen(
                        backgroundColor: Colors.transparent,
                        child: GtaViLaunch(
                            key: animation,
                            name: game.nome,
                            ready: ready,
                            onReturn: () => unawaited(returnToLauncher()),
                            background: GtaViBackdrop(
                                scene: _scene,
                                motion: _motion,
                                enabled: false))),
                  )),
            ));
    final completed = navigator.push(route);
    try {
      await ctrl.btnEntrar(apresentarInicializacao: () {
        ready.value = true;
        return completed;
      });
    } finally {
      if (route.isCurrent) await returnToLauncher();
      await route.completed;
      ready.dispose();
      if (mounted) {
        setState(() {
          _busy = false;
          _section = 0;
        });
        ctrl.selectedIndexAbaGuias = 0;
        _gameBackground.value = null;
        _restoreFocus = true;
        _maintainFocus();
      }
    }
  }

  Future<void> _openMedia(int index) async {
    if (_busy || ctrl.mouseBloqueado) return;
    ctrl.selectedIndexAbaGuias = _section;
    setState(() => _busy = true);
    try {
      switch (_section) {
        case 1:
          ctrl.selectedIndexCinema = index;
          await ctrl.movFilmes('2');
        case 2:
          ctrl.selectedIndexMusica = index;
          await ctrl.movMusica('2');
        case 3:
          ctrl.selectedIndexLoja = index;
          await ctrl.movLoja('2');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _header() => Padding(
        padding: EdgeInsets.fromLTRB(
            26,
            (MediaQuery.sizeOf(context).height * .0432 + 12).clamp(30.0, 60.0),
            26,
            8),
        child: ExcludeFocus(
            child: SizedBox(
                height: 48,
                child: LayoutBuilder(
                    builder: (_, bounds) => SingleChildScrollView(
                          controller: _tabsScroll,
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                              constraints:
                                  BoxConstraints(minWidth: bounds.maxWidth),
                              child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    for (var index = 0;
                                        index < _tabs.length;
                                        index++) ...[
                                      GtaViButton(
                                          key: _tabKeys[index],
                                          selected: _section == index,
                                          onPressed: () => _showSection(index),
                                          child: Text(_tabs[index],
                                              style: const TextStyle(
                                                  fontWeight:
                                                      FontWeight.w700))),
                                      const SizedBox(width: 8),
                                    ],
                                    GtaViButton(
                                        onPressed: () => ctrl.btnMais(),
                                        child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.tune_rounded,
                                                  size: 18),
                                              SizedBox(width: 8),
                                              Text('Menu'),
                                            ])),
                                  ])),
                        )))),
      );

  Widget _hero(double width) {
    final game = ctrl.listIconsInicial.isEmpty
        ? null
        : ctrl.listIconsInicial[
            ctrl.selectedIndexIcone.clamp(0, ctrl.listIconsInicial.length - 1)];
    return LayoutBuilder(
        builder: (context, bounds) =>
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                  child: Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                          width: (width * .48).clamp(280.0, 660.0),
                          child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Image.asset('assets/GtaVI/logo.png',
                                        height: width < 1000 ? 72 : 100),
                                    const SizedBox(height: 20),
                                    const Text('LEONIDA · DO SEU JEITO',
                                        style: TextStyle(
                                            color: Color(0xFFC5F4E0),
                                            fontSize: 10,
                                            letterSpacing: 3,
                                            fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 12),
                                    Text('O seu lado\ndo paraíso.',
                                        style: TextStyle(
                                            color: gtaCream,
                                            fontSize: width < 1000 ? 35 : 55,
                                            height: 1.02,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -1.8)),
                                    const SizedBox(height: 14),
                                    Text(
                                        game?.nome ??
                                            'Toda grande história começa com uma escolha.',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            color: Color(0xFFE7CFDF),
                                            fontSize: 17)),
                                    const SizedBox(height: 15),
                                    Wrap(spacing: 18, runSpacing: 8, children: [
                                      GtaViButton(
                                          focusNode: _primaryAction,
                                          onPressed: game == null
                                              ? () => ctrl.btnMais()
                                              : () => _launch(
                                                  ctrl.selectedIndexIcone),
                                          child: Text(game == null
                                              ? '+ Adicionar jogos'
                                              : 'A  Iniciar jogo')),
                                      GtaViButton(
                                          onPressed: _nextScene,
                                          child: Text(
                                              '${GtaViScene.values[_scene].name}  ↻',
                                              style: const TextStyle(
                                                  fontSize: 11))),
                                    ]),
                                  ]))))),
              SizedBox(
                  height: (bounds.maxHeight * .25).clamp(125.0, 155.0),
                  width: (width * .77).clamp(300.0, 1120.0),
                  child: GtaViPreviews(
                      key: _previews,
                      active: _active,
                      loadFeed: !ctrl.emPrevia,
                      onVideos: () => _showSection(4),
                      onNews: () => _showSection(5),
                      onOpenSource: _openNewsSource)),
              const SizedBox(height: 6),
            ]));
  }

  Widget _media() {
    final names = switch (_section) {
      1 => ctrl.listCinema.map((item) => item.nome).toList(),
      2 => ctrl.listMusica.map((item) => item.nome).toList(),
      _ => ctrl.listLojas.map((item) => item.nome).toList(),
    };
    final images = switch (_section) {
      1 => ctrl.listCinema.map((item) => item.imgLocal).toList(),
      2 => ctrl.listMusica.map((item) => item.imgLocal).toList(),
      _ => ctrl.listLojas.map((item) => item.logo).toList(),
    };
    final nodes = switch (_section) {
      1 => ctrl.focusNodeCinema,
      2 => ctrl.focusNodeMusica,
      _ => ctrl.focusNodeLoja,
    };
    return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [Color(0x8857426E), Color(0x3338325C)]),
            borderRadius: BorderRadius.circular(24)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_tabs[_section],
              style: const TextStyle(
                  color: gtaCream, fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Expanded(
              child: names.isEmpty
                  ? const Center(
                      child: Text('Nenhum item disponível.',
                          style: TextStyle(color: gtaCream)))
                  : FocusScope(
                      node: switch (_section) {
                        1 => ctrl.focusScopeCinema,
                        2 => ctrl.focusScopeMusica,
                        _ => ctrl.focusScopeLoja,
                      },
                      child: GridView.builder(
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 230,
                                  mainAxisExtent: 188,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12),
                          itemCount: names.length,
                          itemBuilder: (_, index) => GtaViMediaCard(
                              name: names[index],
                              image: images[index],
                              fit: _section == 3
                                  ? BoxFit.scaleDown
                                  : BoxFit.cover,
                              focusNode:
                                  index < nodes.length ? nodes[index] : null,
                              onPressed: () => _openMedia(index))))),
        ]));
  }

  Widget _library(double height) => Container(
      height: height,
      padding: const EdgeInsets.fromLTRB(36, 8, 36, 6),
      decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x003E304D), Color(0x70533A61)])),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('MEU PC',
              style: TextStyle(
                  color: Color(0xFFC1EDDB),
                  fontSize: 9,
                  letterSpacing: 2.5,
                  fontWeight: FontWeight.w700)),
          const SizedBox(width: 18),
          Expanded(
              child: Text(
                  ctrl.listIconsInicial.isEmpty
                      ? 'Sua biblioteca'
                      : ctrl
                          .listIconsInicial[ctrl.selectedIndexIcone
                              .clamp(0, ctrl.listIconsInicial.length - 1)]
                          .nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: gtaCream, fontSize: 12))),
          const Text('L1/R1 · Q/E  ABAS    A  ABRIR    B  VOLTAR',
              style: TextStyle(
                  color: Color(0xFFDFC6DB), fontSize: 9, letterSpacing: .8)),
        ]),
        const SizedBox(height: 5),
        Expanded(
            child: ctrl.listIconsInicial.isEmpty
                ? GtaViButton(
                    onPressed: () => ctrl.btnMais(),
                    child: const Text('+ Adicionar jogos'))
                : FocusScope(
                    node: ctrl.focusScopeIcones,
                    child: ListView.separated(
                        controller: _gamesScroll,
                        scrollDirection: Axis.horizontal,
                        itemCount: ctrl.listIconsInicial.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (_, index) {
                          final game = ctrl.listIconsInicial[index];
                          return SizedBox(
                              key: ValueKey('${game.local}:$index'),
                              width: 72,
                              child: Tooltip(
                                  message: game.nome,
                                  child: GtaViButton(
                                      focusNode: ctrl.focusNodeIcones[index],
                                      bare: true,
                                      onFocusChange: (focused) {
                                        if (focused) _selectGame(index);
                                      },
                                      selected:
                                          index == ctrl.selectedIndexIcone,
                                      padding: const EdgeInsets.all(8),
                                      onPressed: () => _launch(index),
                                      child: AnimatedScale(
                                          scale:
                                              index == ctrl.selectedIndexIcone
                                                  ? 1.12
                                                  : 1,
                                          duration: Duration(
                                              milliseconds: MediaQuery
                                                      .disableAnimationsOf(
                                                          context)
                                                  ? 0
                                                  : 200),
                                          child: ctrl.emPrevia
                                              ? SizedBox.square(
                                                  dimension: 36,
                                                  child: FuturisticArtwork(
                                                      image: game.imgStr))
                                              : GtaViAppIcon(
                                                  key: ValueKey(game.local),
                                                  game: game,
                                                  artwork: _artwork,
                                                  size: 36)))));
                        }))),
      ]));

  Widget _backdrop() => RepaintBoundary(
      child: ValueListenableBuilder<String?>(
          valueListenable: _gameBackground,
          builder: (_, image, __) => Stack(fit: StackFit.expand, children: [
                ValueListenableBuilder<Offset>(
                    valueListenable: _motion,
                    builder: (_, __, ___) => GtaViBackdrop(
                        scene: _scene,
                        motion: _motion,
                        enabled: _active && image == null)),
                IgnorePointer(
                    child: AnimatedSwitcher(
                        duration: Duration(
                            milliseconds:
                                MediaQuery.disableAnimationsOf(context)
                                    ? 0
                                    : 650),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeOutCubic,
                        child: image == null || image.isEmpty
                            ? const SizedBox.expand(key: ValueKey('gta-scene'))
                            : SizedBox.expand(
                                key: ValueKey(image),
                                child: FuturisticArtwork(image: image)))),
              ])));

  @override
  Widget build(BuildContext context) => FocusScope(
      node: _focusRoot,
      child: LauncherPadScope(
          enabled: !ctrl.emPrevia && !ctrl.mouseBloqueado && !_busy,
          revealFocus: !ctrl.emPrevia,
          onCommand: _command,
          child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: (_, event) {
                final command = event.logicalKey == LogicalKeyboardKey.keyQ
                    ? 'LB'
                    : event.logicalKey == LogicalKeyboardKey.keyE
                        ? 'RB'
                        : null;
                if (command == null) return KeyEventResult.ignored;
                if (event is KeyDownEvent) _command(command);
                return KeyEventResult.handled;
              },
              child: Stack(fit: StackFit.expand, children: [
                _backdrop(),
                const IgnorePointer(
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                            gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [
                      Color(0x9A312B52),
                      Color(0x284D315B),
                      Color(0x003F3155)
                    ],
                                stops: [
                      0,
                      .5,
                      1
                    ])))),
                LayoutBuilder(
                    builder: (context, bounds) => Column(children: [
                          _header(),
                          Expanded(
                              child: Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(36, 4, 36, 12),
                                  child: TweenAnimationBuilder<double>(
                                      key: ValueKey(_section),
                                      tween: Tween(begin: 0, end: 1),
                                      duration: Duration(
                                          milliseconds:
                                              MediaQuery.disableAnimationsOf(
                                                      context)
                                                  ? 0
                                                  : 340),
                                      builder: (_, opacity, child) => Opacity(
                                          opacity: opacity, child: child),
                                      child: SizedBox.expand(
                                          child: _section == 0
                                              ? _hero(bounds.maxWidth)
                                              : _section < 4
                                                  ? _media()
                                                  : GtaViContent(
                                                      key: _contentKeys[
                                                          _section - 4],
                                                      news: _section == 5,
                                                      active: _active,
                                                      onClose: _collapse,
                                                      onOpenSource:
                                                          (url) async {
                                                        await ctrl.sairDaTelaMedia(
                                                            url,
                                                            'Lendo notícias de GTA VI.');
                                                      }))))),
                          ExcludeFocus(
                              excluding: _section >= 4,
                              child: ExcludeSemantics(
                                  excluding: _section >= 4,
                                  child: IgnorePointer(
                                      ignoring: _section >= 4,
                                      child: Opacity(
                                          opacity: _section >= 4 ? .35 : 1,
                                          child: _library(100))))),
                        ])),
                if (!ctrl.emPrevia)
                  const LauncherWindowControls(transparent: true),
              ]))));
}
