import 'package:flutter/foundation.dart';

/// Vídeos têm prioridade sobre a música ambiente de qualquer interface.
/// Cada player registra sua própria atividade: fechar um deles não libera
/// a música enquanto outro vídeo ainda estiver ativo.
class VideoAudioFocus {
  static final _players = <Object>{};
  static final _blocked = ValueNotifier(false);
  static ValueListenable<bool> get blocked => _blocked;
  static bool get hasVideo => _players.isNotEmpty;

  static void update(Object player, {required bool active}) {
    if (active) {
      _players.add(player);
    } else {
      _players.remove(player);
    }
    _blocked.value = _players.isNotEmpty;
  }
}
