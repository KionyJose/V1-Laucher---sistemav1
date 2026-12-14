import 'package:flutter/material.dart';

class GtaViScene {
  const GtaViScene(this.name, this.background, {this.characters, this.car});
  final String name, background;
  final String? characters, car;

  static const values = [
    GtaViScene('Ocean Drive', 'assets/GtaVI/sunset-clean.png',
        characters: 'assets/GtaVI/couple.png', car: 'assets/GtaVI/car.png'),
    GtaViScene('Pelas ruas', 'assets/GtaVI/vice-skyline.jpg',
        characters: 'assets/GtaVI/combat-isolated.png',
        car: 'assets/GtaVI/car.png'),
    GtaViScene('Leonida Keys', 'assets/GtaVI/leonida-coast.jpg',
        characters: 'assets/GtaVI/yellow-bike.png'),
    GtaViScene('Grassrivers', 'assets/GtaVI/grassrivers.jpg',
        characters: 'assets/GtaVI/armed-traveler.png'),
    GtaViScene('Depois do pôr do sol', 'assets/GtaVI/club-background.jpg',
        characters: 'assets/GtaVI/boobie-layer.png'),
    GtaViScene('Vice City à noite', 'assets/GtaVI/vice-night.jpg',
        characters: 'assets/GtaVI/martini-woman.png'),
    GtaViScene('Dupla em ação', 'assets/GtaVI/vice-skyline.jpg',
        characters: 'assets/GtaVI/tactical-duo.png'),
  ];
}

/// Só as camadas de arte animam; foco, biblioteca e textos permanecem estáveis.
class GtaViBackdrop extends StatefulWidget {
  const GtaViBackdrop(
      {super.key,
      required this.scene,
      required this.motion,
      required this.enabled});
  final int scene;
  final ValueNotifier<Offset> motion;
  final bool enabled;

  @override
  State<GtaViBackdrop> createState() => _GtaViBackdropState();
}

class _GtaViBackdropState extends State<GtaViBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _parallax = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));
  late Offset _lastMotion;
  double _from = 0, _target = 0;

  double get _offset {
    final value = _parallax.value;
    if (value < .3) {
      final progress = Curves.easeOutCubic.transform(value / .3);
      return _from + (_target - _from) * progress;
    }
    final progress = Curves.easeInOutCubic.transform((value - .3) / .7);
    return _target * (1 - progress);
  }

  @override
  void initState() {
    super.initState();
    _lastMotion = widget.motion.value;
    widget.motion.addListener(_navigate);
  }

  void _navigate() {
    final motion = widget.motion.value;
    final delta = motion.dx - _lastMotion.dx;
    _lastMotion = motion;
    if (!widget.enabled ||
        delta == 0 ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    // Uma nova troca continua da posi??o atual, sem saltar para a origem.
    _from = _offset;
    _target = -delta.sign;
    _parallax.forward(from: 0);
  }

  void _sync() {
    if (!widget.enabled || MediaQuery.disableAnimationsOf(context)) {
      _parallax.stop();
      _parallax.value = 1;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(GtaViBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.motion != widget.motion) {
      oldWidget.motion.removeListener(_navigate);
      _lastMotion = widget.motion.value;
      widget.motion.addListener(_navigate);
    }
    _sync();
  }

  @override
  void dispose() {
    widget.motion.removeListener(_navigate);
    _parallax.dispose();
    super.dispose();
  }

  Widget _image(String asset,
          {BoxFit fit = BoxFit.cover,
          Alignment alignment = Alignment.center}) =>
      Image.asset(asset,
          fit: fit,
          alignment: alignment,
          gaplessPlayback: true,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, __, ___) => asset == 'assets/GtaVI/sunset-clean.png'
              ? Image.asset('assets/GtaVI/vice-night.jpg', fit: fit)
              : const SizedBox.shrink());

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
        child: ClipRect(
            child: LayoutBuilder(
      builder: (context, bounds) => AnimatedBuilder(
        animation: _parallax,
        builder: (_, __) {
          final offset = reduce ? 0.0 : _offset;
          return AnimatedSwitcher(
            duration: Duration(milliseconds: reduce ? 0 : 1300),
            child: SizedBox.expand(
                key: ValueKey(widget.scene),
                child: Stack(fit: StackFit.expand, children: [
                  const DecoratedBox(
                      decoration: BoxDecoration(
                          gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                        Color(0xFF373459),
                        Color(0xFF9A668D),
                        Color(0xFFD88C99),
                        Color(0xFF485178)
                      ],
                              stops: [
                        0,
                        .42,
                        .72,
                        1
                      ]))),
                  Transform.translate(
                      offset: Offset(offset * -6, 0),
                      child: Transform.scale(
                          scale: 1.07,
                          child: Opacity(
                              opacity: .30,
                              child: _image(GtaViScene
                                  .values[widget.scene].background)))),
                  const DecoratedBox(
                      decoration: BoxDecoration(
                          gradient: RadialGradient(
                              center: Alignment(.5, -.3),
                              radius: 1.1,
                              colors: [Color(0x35FFD1AD), Color(0x004A3259)]))),
                  if (GtaViScene.values[widget.scene].car case final String car)
                    Positioned(
                        left: bounds.maxWidth * .52,
                        right: -bounds.maxWidth * .03,
                        bottom: bounds.maxHeight * .12,
                        height: bounds.maxHeight * .35,
                        child: Transform.translate(
                            offset: Offset(offset * 10, 0),
                            child: _image(car,
                                fit: BoxFit.contain,
                                alignment: Alignment.bottomRight))),
                  if (GtaViScene.values[widget.scene].characters
                      case final String people)
                    Positioned(
                        right: -bounds.maxWidth * .015,
                        bottom: 0,
                        width: bounds.maxWidth * .52,
                        height: bounds.maxHeight * .83,
                        child: Transform.translate(
                            offset: Offset(offset * 20, 0),
                            child: _image(people,
                                fit: BoxFit.contain,
                                alignment: Alignment.bottomRight))),
                ])),
          );
        },
      ),
    )));
  }
}
