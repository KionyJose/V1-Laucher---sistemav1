import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';

import 'launcher_pad_scope.dart';

/// Apresentação de abertura dos modos clássico, grade, moderno, retrô e transversal.
/// O controlador do launcher continua responsável por abrir o processo do jogo.
class GameLaunchOverlay {
  GameLaunchOverlay._(this._navigator);

  static const _assets = [
    'assets/GameLaunch/gamepad.json',
    'assets/GameLaunch/astronaut.json',
    'assets/GameLaunch/woman_and_dog.json',
  ];
  static final _random = math.Random();

  final NavigatorState _navigator;
  final _ready = ValueNotifier(false);
  final _minimumShown = Completer<void>();
  late final PageRoute<void> _route;
  late final Future<void> completed;

  static GameLaunchOverlay show(BuildContext context, {required String name}) {
    final overlay = GameLaunchOverlay._(Navigator.of(context));
    // Sorteia uma única vez por abertura, sem trocar ao reconstruir o widget.
    final asset = _assets[_random.nextInt(_assets.length)];
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    overlay._route = PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: false,
        barrierColor: Colors.transparent,
        transitionDuration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 900),
        reverseTransitionDuration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 550),
        pageBuilder: (_, animation, __) => _LaunchContent(
            name: name,
            asset: asset,
            ready: overlay._ready,
            transition: animation,
            onMinimumShown: () {
              if (!overlay._minimumShown.isCompleted) {
                overlay._minimumShown.complete();
              }
            }),
        transitionsBuilder: (_, __, ___, child) => child);
    overlay.completed = overlay._navigator.push<void>(overlay._route);
    return overlay;
  }

  void markStarted() => _ready.value = true;

  /// Conta a espera a partir do primeiro quadro disponível do Lottie.
  Future<void> waitBeforeGame() => _minimumShown.future;

  /// Fecha também em caso de falha, sem deixar a apresentação presa no launcher.
  Future<void> dispose() async {
    if (_route.isCurrent) {
      _navigator.pop();
    } else if (_route.isActive) {
      _navigator.removeRoute(_route);
    }
    await _route.completed;
    _ready.dispose();
  }
}

class _LaunchContent extends StatefulWidget {
  const _LaunchContent(
      {required this.name,
      required this.asset,
      required this.ready,
      required this.transition,
      required this.onMinimumShown});

  final String name, asset;
  final ValueNotifier<bool> ready;
  final Animation<double> transition;
  final VoidCallback onMinimumShown;

  @override
  State<_LaunchContent> createState() => _LaunchContentState();
}

class _LaunchContentState extends State<_LaunchContent> {
  Timer? _minimum;
  bool _introFinished = false, _closing = false;
  bool _minimumStarted = false;

  void _startMinimum() {
    if (_minimumStarted || !mounted) return;
    _minimumStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _minimum = Timer(const Duration(seconds: 2), () {
        if (!mounted) return;
        setState(() => _introFinished = true);
        widget.onMinimumShown();
      });
    });
  }

  void _close() {
    if (_closing || !_introFinished || !widget.ready.value) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _minimum?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
      valueListenable: widget.ready,
      builder: (_, ready, __) => PopScope<void>(
          canPop: ready && _introFinished,
          child: LauncherPadScope(
              menu: false,
              revealFocus: false,
              onCommand: (command) {
                if (command == '2' || command == '3') _close();
                return true;
              },
              child: Focus(
                  autofocus: true,
                  onKeyEvent: (_, event) {
                    if (event is! KeyDownEvent) return KeyEventResult.ignored;
                    if (event.logicalKey == LogicalKeyboardKey.enter ||
                        event.logicalKey == LogicalKeyboardKey.space ||
                        event.logicalKey == LogicalKeyboardKey.escape) {
                      _close();
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _close,
                      child: Material(
                          type: MaterialType.transparency,
                          child: Stack(fit: StackFit.expand, children: [
                            IgnorePointer(
                                child: AnimatedBuilder(
                                    animation: widget.transition,
                                    builder: (_, __) {
                                      final progress = Curves.easeOutCubic
                                          .transform(widget.transition.value);
                                      return ClipRect(
                                          child: BackdropFilter(
                                              filter: ui.ImageFilter.blur(
                                                  sigmaX: 20 * progress,
                                                  sigmaY: 20 * progress),
                                              child: ColoredBox(
                                                  color: Colors.black
                                                      .withValues(
                                                          alpha: .78 *
                                                              progress))));
                                    })),
                            SlideTransition(
                                position: Tween<Offset>(
                                        begin: const Offset(0, 1),
                                        end: Offset.zero)
                                    .animate(CurvedAnimation(
                                        parent: widget.transition,
                                        curve: Curves.easeOutQuint,
                                        reverseCurve: Curves.easeInCubic)),
                                child: SafeArea(
                                    child: LayoutBuilder(builder: (_, bounds) {
                                  final width =
                                      math.min(bounds.maxWidth * .75, 620.0);
                                  final height =
                                      math.min(bounds.maxHeight * .56, 430.0);
                                  return Center(
                                      child: Padding(
                                          padding: const EdgeInsets.all(20),
                                          child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                RepaintBoundary(
                                                    child: SizedBox(
                                                        width: width,
                                                        height: height,
                                                        child: Lottie.asset(
                                                            widget.asset,
                                                            backgroundLoading:
                                                                true,
                                                            repeat: true,
                                                            fit: BoxFit.contain,
                                                            onLoaded: (_) =>
                                                                _startMinimum(),
                                                            errorBuilder:
                                                                (_, __, ___) {
                                                              _startMinimum();
                                                              return const Center(
                                                                  child: CircularProgressIndicator(
                                                                      strokeWidth:
                                                                          2,
                                                                      color: Colors
                                                                          .white70));
                                                            }))),
                                                const SizedBox(height: 16),
                                                const Text(
                                                    'Entrando no game...',
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 18,
                                                        fontWeight:
                                                            FontWeight.w500)),
                                                const SizedBox(height: 10),
                                                Text(widget.name,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                        color: Colors.white60,
                                                        fontSize: 13)),
                                              ])));
                                }))),
                          ])))))));
}
