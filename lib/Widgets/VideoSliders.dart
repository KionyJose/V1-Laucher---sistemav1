// ignore_for_file: file_names

import 'package:flutter/material.dart';

class VideoSliders extends StatefulWidget {
  const VideoSliders({required this.child, this.visible = true, super.key});

  final Widget child;
  final bool visible;

  @override
  State<VideoSliders> createState() => _VideoSlidersState();
}

class _VideoSlidersState extends State<VideoSliders>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  late final _slide = _controller
      .drive(CurveTween(curve: Curves.easeOut))
      .drive(Tween(begin: const Offset(0, 1), end: Offset.zero));

  @override
  void initState() {
    super.initState();
    if (widget.visible) _controller.forward();
  }

  @override
  void didUpdateWidget(VideoSliders oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible == oldWidget.visible) return;
    widget.visible ? _controller.forward() : _controller.reverse();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.bottomCenter,
        child: SlideTransition(
          position: _slide,
          child: FadeTransition(
            opacity: _controller,
            child:
                IgnorePointer(ignoring: !widget.visible, child: widget.child),
          ),
        ),
      );
}
