import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import '../../Controllers/SonsSistema.dart';
import '../../Controllers/video_audio_focus.dart';
import '../../Global.dart';

/// Playlist exclusiva do tema: primeira faixa aleatória e streaming dos MP3s.
class GtaViAudio {
  static Future<void> _cleanup = Future<void>.value();
  final _engine = SoLoud.instance;
  final _tracks = [
    'assets/Sons/GtaVI/background_1.mp3',
    'assets/Sons/GtaVI/background_2.mp3',
    'assets/Sons/GtaVI/background_3.mp3',
  ]..shuffle(Random());
  final _sources = <String, AudioSource>{};
  SoundHandle? _handle;
  Future<void>? _loading;
  bool _disposed = false, _active = false, _playing = false;
  double _volume = -1;
  int _next = 0;

  void sync({required bool active}) {
    if (_disposed) return;
    _active = active && SonsSistema.gtaActive && !VideoAudioFocus.hasVideo;
    if (!_engine.isInitialized) {
      if (_active) _loadNext();
      return;
    }
    final handle = _handle;
    if (handle == null || !_engine.getIsValidVoiceHandle(handle)) {
      if (_active) _loadNext();
      return;
    }
    final volume = configSistema.volume.clamp(0.0, 1.0) *
        configSistema.volumeMusicaGta.clamp(0.0, 1.0);
    if (_playing != _active) {
      _engine.setPause(handle, !_active);
      if (_active) _engine.setVolume(handle, 0);
      _playing = _active;
      _volume = -1;
    }
    if (_active && volume != _volume) {
      _engine.fadeVolume(handle, volume, const Duration(milliseconds: 350));
      _volume = volume;
    }
  }

  void _loadNext() {
    if (_loading != null || _disposed) return;
    _loading = _openNext().whenComplete(() => _loading = null);
  }

  Future<void> _openNext() async {
    try {
      // Uma troca rápida de interface termina de liberar a sessão anterior
      // antes de reutilizar os mesmos assets no motor compartilhado.
      await _cleanup;
      if (_disposed) return;
      await SonsSistema.init();
      if (_disposed || !_engine.isInitialized) return;
      final path = _tracks[_next];
      _next = (_next + 1) % _tracks.length;
      // LoadMode.disk evita descomprimir as músicas inteiras na memória.
      final source =
          _sources[path] ??= await _engine.loadAsset(path, mode: LoadMode.disk);
      if (_disposed) return;
      final handle = await _engine.play(source, paused: true, volume: 0);
      _handle = handle;
      _playing = false;
      _volume = -1;
      if (!_disposed) sync(active: _active);
    } catch (error) {
      debugPrint('Música GTA indisponível: $error');
    }
  }

  Future<void> dispose() {
    _disposed = true;
    return _cleanup = _release(_cleanup);
  }

  Future<void> _release(Future<void> previous) async {
    await previous;
    await _loading;
    if (!_engine.isInitialized) return;
    final handle = _handle;
    if (handle != null && _engine.getIsValidVoiceHandle(handle)) {
      await _engine.stop(handle);
    }
    for (final source in _sources.values) {
      await _engine.disposeSource(source);
    }
    _sources.clear();
  }
}
