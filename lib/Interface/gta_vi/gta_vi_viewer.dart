import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../Modelos/NoticiaGame.dart';
import '../../Modelos/videoYT.dart';
import '../../Widgets/youtube_web_playback.dart';
import '../../Controllers/SonsSistema.dart';
import '../../Tela/Cinema/cinema_trailer.dart';
import '../launcher_pad_scope.dart';
import 'gta_vi_widgets.dart';

/// O mesmo visor editorial para os destaques e as abas da interface GTA.
Future<void> showGtaViViewer(BuildContext context,
    {VideoYT? video,
    NoticiaGame? news,
    required Future<void> Function(String) onOpenSource}) {
  assert((video == null) != (news == null));
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context, rootNavigator: true).push<void>(
      PageRouteBuilder<void>(
          opaque: false,
          barrierDismissible: false,
          barrierColor: const Color(0xB8171222),
          transitionDuration:
              reduceMotion ? Duration.zero : const Duration(seconds: 2),
          reverseTransitionDuration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 280),
          pageBuilder: (_, __, ___) => SafeArea(
              child: _GtaViViewer(
                  video: video, news: news, onOpenSource: onOpenSource)),
          transitionsBuilder: (_, animation, __, child) => SlideTransition(
              position: Tween<Offset>(begin: const Offset(0, .18), end: Offset.zero)
                  .animate(CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutQuint,
                      reverseCurve: Curves.easeInCubic)),
              child: FadeTransition(
                  opacity: CurvedAnimation(
                      parent: animation,
                      curve: const Interval(0, .32, curve: Curves.easeOut),
                      reverseCurve: Curves.easeIn),
                  child: child))));
}

class _GtaViViewer extends StatefulWidget {
  const _GtaViViewer({this.video, this.news, required this.onOpenSource});
  final VideoYT? video;
  final NoticiaGame? news;
  final Future<void> Function(String) onOpenSource;

  @override
  State<_GtaViViewer> createState() => _GtaViViewerState();
}

class _GtaViViewerState extends State<_GtaViViewer> {
  YoutubeWebPlayback? _player;
  final _volume = VolumeTrailerCine();
  final _scroll = ScrollController();
  bool _fullscreen = false;
  bool _controlsVisible = true;
  bool _scrubbing = false;
  Timer? _controlsTimer;

  void _showControls() {
    if (_player == null) return;
    _controlsTimer?.cancel();
    if (!_controlsVisible) setState(() => _controlsVisible = true);
    _controlsTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted && !_scrubbing) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  Widget _hud(Widget child) => IgnorePointer(
      ignoring: !_controlsVisible,
      child: ExcludeFocus(
          excluding: !_controlsVisible,
          child: AnimatedOpacity(
              opacity: _controlsVisible ? 1 : 0,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              child: child)));

  @override
  void initState() {
    super.initState();
    if (widget.video != null) {
      _player = YoutubeWebPlayback(widget.video!.videoID);
      _volume.addListener(_syncVolume);
      _syncVolume();
      unawaited(_player!.initialize());
      _showControls();
    }
  }

  @override
  void dispose() {
    _volume.removeListener(_syncVolume);
    _volume.dispose();
    _controlsTimer?.cancel();
    _player?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _expand() {
    _showControls();
    setState(() => _fullscreen = !_fullscreen);
  }

  void _syncVolume() => _player?.setVolume(_volume.value);

  void _back() {
    if (_fullscreen) {
      _expand();
    } else {
      Navigator.of(context).pop();
    }
  }

  void _seek(int seconds) {
    _showControls();
    final player = _player;
    if (player == null || !player.ready) return;
    var target = player.position + Duration(seconds: seconds);
    if (target.isNegative) target = Duration.zero;
    if (player.duration > Duration.zero && target > player.duration) {
      target = player.duration;
    }
    player.seek(target);
  }

  bool _command(String command) {
    _showControls();
    final volumeStep = VolumeTrailerCine.passoDoGatilho(command);
    if (_player != null && volumeStep != null) {
      _volume.ajustar(volumeStep);
      return true;
    }
    switch (command) {
      case '2':
        if (_player != null) {
          _player!.playOrPause();
          return true;
        }
        break;
      case '3':
      case 'START':
        _back();
        return true;
      case 'R3':
        if (_player != null) _expand();
        return true;
      case 'R1':
      case 'RB':
        _seek(10);
        return true;
      case 'L1':
      case 'LB':
        _seek(-10);
        return true;
      case 'CIMA':
      case 'BAIXO':
        if (_player == null && _scroll.hasClients) {
          final position = _scroll.position;
          unawaited(_scroll.animateTo(
              (position.pixels + (command == 'BAIXO' ? 180 : -180))
                  .clamp(0.0, position.maxScrollExtent),
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic));
          return true;
        }
    }
    return false;
  }

  String _time(Duration value) {
    final seconds = value.inSeconds;
    final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
    return '$minutes:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  Widget _video() {
    final player = _player!;
    return Stack(fit: StackFit.expand, children: [
      RepaintBoundary(
          child: ColoredBox(
              color: const Color(0xFF100F18),
              child: Center(
                  child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: ListenableBuilder(
                          listenable: player,
                          child: YoutubeWebVideo(playback: player),
                          builder: (_, surface) =>
                              Stack(fit: StackFit.expand, children: [
                                surface!,
                                if (!player.started && player.error == null)
                                  const IgnorePointer(
                                      child: Center(
                                          child: SizedBox(
                                              width: 24,
                                              height: 24,
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: gtaPink)))),
                                if (player.error != null)
                                  ColoredBox(
                                      color: const Color(0xFF21192E),
                                      child: Center(
                                          child: Padding(
                                              padding: const EdgeInsets.all(24),
                                              child: Text(player.error!,
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                      color: gtaCream))))),
                              ])))))),
      Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _hud(DecoratedBox(
              decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00141120), Color(0xEB21192E)])),
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 36, 22, 12),
                  child: ListenableBuilder(
                      listenable: player,
                      builder: (_, __) =>
                          Column(mainAxisSize: MainAxisSize.min, children: [
                            Row(children: [
                              Text(_time(player.position),
                                  style: const TextStyle(
                                      color: gtaCream, fontSize: 11)),
                              Expanded(
                                  child: SliderTheme(
                                      data: SliderTheme.of(context).copyWith(
                                          trackHeight: 2,
                                          thumbShape:
                                              const RoundSliderThumbShape(
                                                  enabledThumbRadius: 4),
                                          overlayShape:
                                              const RoundSliderOverlayShape(
                                                  overlayRadius: 12)),
                                      child: Slider(
                                          activeColor:
                                              gtaPink.withValues(alpha: .8),
                                          inactiveColor:
                                              gtaCream.withValues(alpha: .15),
                                          max: math
                                              .max(
                                                  1,
                                                  player
                                                      .duration.inMilliseconds)
                                              .toDouble(),
                                          value: player.position.inMilliseconds
                                              .clamp(
                                                  0,
                                                  math.max(
                                                      1,
                                                      player.duration
                                                          .inMilliseconds))
                                              .toDouble(),
                                          onChangeStart: (_) {
                                            _scrubbing = true;
                                            _showControls();
                                          },
                                          onChangeEnd: (_) {
                                            _scrubbing = false;
                                            _showControls();
                                          },
                                          onChanged: player.ready
                                              ? (value) {
                                                  _showControls();
                                                  player.seek(Duration(
                                                      milliseconds:
                                                          value.round()));
                                                }
                                              : null))),
                              Text(_time(player.duration),
                                  style: const TextStyle(
                                      color: gtaCream, fontSize: 11)),
                            ]),
                            Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 14,
                                children: [
                                  _control('L1  -10 s', Icons.replay_10_rounded,
                                      () => _seek(-10)),
                                  _control(
                                      player.playing
                                          ? 'A  Pausar'
                                          : 'A  Reproduzir',
                                      player.playing
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      player.playOrPause),
                                  _control(
                                      'R1  +10 s',
                                      Icons.forward_10_rounded,
                                      () => _seek(10)),
                                  _control(
                                      _fullscreen
                                          ? 'R3  Recolher'
                                          : 'R3  Tela cheia',
                                      _fullscreen
                                          ? Icons.fullscreen_exit_rounded
                                          : Icons.fullscreen_rounded,
                                      _expand),
                                  SizedBox(
                                      width: 200,
                                      child: ListenableBuilder(
                                          listenable: _volume,
                                          builder: (_, __) => Row(children: [
                                                const Tooltip(
                                                    message:
                                                        'L2/LT diminui · R2/RT aumenta',
                                                    child: Icon(
                                                        Icons.volume_up_rounded,
                                                        size: 18,
                                                        color: gtaCream)),
                                                Expanded(
                                                    child: Slider(
                                                        value: _volume.value,
                                                        max: 100,
                                                        activeColor: gtaPink,
                                                        onChanged: (value) {
                                                          _showControls();
                                                          _volume.value = value;
                                                        })),
                                                Text(
                                                    '${_volume.value.round()}%',
                                                    style: const TextStyle(
                                                        color: gtaCream,
                                                        fontSize: 11)),
                                              ]))),
                                ]),
                          ])))))),
    ]);
  }

  Widget _control(String label, IconData icon, VoidCallback action) =>
      TextButton.icon(
          style: TextButton.styleFrom(
              foregroundColor: gtaCream.withValues(alpha: .85),
              textStyle:
                  const TextStyle(fontSize: 11, fontWeight: FontWeight.w400)),
          onPressed: () {
            SonsSistema.gtaOpen();
            _showControls();
            action();
          },
          icon: Icon(icon, size: 18),
          label: Text(label));

  Widget _article() {
    final news = widget.news!;
    final uri = Uri.tryParse(news.url);
    return SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(28, 8, 28, 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(news.titulo,
              style: const TextStyle(
                  color: gtaCream, fontSize: 28, fontWeight: FontWeight.w800)),
          const SizedBox(height: 20),
          if (news.imgUrl.isNotEmpty) ...[
            Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 260),
                    child: Image.network(news.imgUrl,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) =>
                            const SizedBox.shrink()))),
            const SizedBox(height: 20),
          ],
          Text('${news.veiculo}  ·  ${news.dataStr}',
              style: const TextStyle(color: gtaPink, fontSize: 12)),
          const SizedBox(height: 14),
          SelectableText(
              news.descricao.isEmpty
                  ? 'Continue essa história na fonte original.'
                  : news.descricao,
              style:
                  const TextStyle(color: gtaCream, fontSize: 17, height: 1.7)),
          const SizedBox(height: 24),
          if (uri != null &&
              (uri.scheme == 'https' || uri.scheme == 'http') &&
              uri.host.isNotEmpty)
            GtaViButton(
                onPressed: () => widget.onOpenSource(news.url),
                child: const Text('A  Abrir matéria completa  ↗')),
        ]));
  }

  Widget _header() => Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 20, 24),
      child: Row(children: [
        Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
              Text(widget.video == null ? 'LEONIDA WIRE' : 'VICE FEED',
                  style: TextStyle(
                      color: gtaPink.withValues(alpha: .8),
                      fontSize: 9,
                      letterSpacing: 3)),
              const SizedBox(height: 7),
              Text(widget.video?.titulo ?? widget.news!.titulo,
                  maxLines: _fullscreen ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: gtaCream,
                      fontSize: 16,
                      height: 1.3,
                      fontWeight: FontWeight.w500)),
            ])),
        const SizedBox(width: 16),
        TextButton.icon(
            onPressed: () {
              SonsSistema.gtaOpen();
              _back();
            },
            style: TextButton.styleFrom(
                foregroundColor: gtaCream.withValues(alpha: .7)),
            icon: const Icon(Icons.close_rounded, size: 17),
            label: Text(_fullscreen ? 'B  Recolher' : 'B  Voltar',
                style: const TextStyle(fontSize: 11))),
      ]));

  @override
  Widget build(BuildContext context) => PopScope<void>(
      canPop: !_fullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _fullscreen) _expand();
      },
      child: LauncherPadScope(
          menu: false,
          revealFocus: false,
          onCommand: _command,
          child: MouseRegion(
              onHover: (_) => _showControls(),
              child: Listener(
                  onPointerDown: (_) => _showControls(),
                  child: Focus(
                      autofocus: true,
                      onKeyEvent: (_, event) {
                        final key = event.logicalKey;
                        final command = key == LogicalKeyboardKey.escape
                            ? '3'
                            : _player != null &&
                                    (key == LogicalKeyboardKey.space ||
                                        key == LogicalKeyboardKey.enter)
                                ? '2'
                                : key == LogicalKeyboardKey.keyF
                                    ? 'R3'
                                    : key == LogicalKeyboardKey.keyQ
                                        ? 'L1'
                                        : key == LogicalKeyboardKey.keyE
                                            ? 'R1'
                                            : null;
                        if (command == null) return KeyEventResult.ignored;
                        if (event is KeyDownEvent) _command(command);
                        return KeyEventResult.handled;
                      },
                      child: Dialog(
                          backgroundColor: Colors.transparent,
                          insetAnimationDuration:
                              MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 450),
                          insetAnimationCurve: Curves.easeOutCubic,
                          insetPadding: EdgeInsets.all(_fullscreen ? 0 : 28),
                          child: LayoutBuilder(builder: (_, bounds) {
                            return AnimatedContainer(
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                        ? Duration.zero
                                        : const Duration(milliseconds: 450),
                                curve: Curves.easeOutCubic,
                                width: _fullscreen ? bounds.maxWidth : 1120,
                                height: _fullscreen ? bounds.maxHeight : 800,
                                child: ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                        _fullscreen ? 0 : 24),
                                    child: DecoratedBox(
                                        decoration: BoxDecoration(
                                            border: Border.all(
                                                color: gtaPink.withValues(
                                                    alpha: .45)),
                                            gradient: const LinearGradient(
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                                colors: [
                                                  Color(0xFF493259),
                                                  Color(0xFF201D34)
                                                ])),
                                        child: _player == null
                                            ? Column(children: [
                                                _header(),
                                                Expanded(child: _article())
                                              ])
                                            : Stack(
                                                fit: StackFit.expand,
                                                children: [
                                                    _video(),
                                                    Positioned(
                                                        left: 0,
                                                        right: 0,
                                                        top: 0,
                                                        child: _hud(DecoratedBox(
                                                            decoration: const BoxDecoration(
                                                                gradient: LinearGradient(
                                                                    begin: Alignment
                                                                        .topCenter,
                                                                    end: Alignment.bottomCenter,
                                                                    colors: [
                                                                  Color(
                                                                      0xDA21192E),
                                                                  Color(
                                                                      0x0021192E)
                                                                ])),
                                                            child: _header()))),
                                                  ]))));
                          })))))));
}
