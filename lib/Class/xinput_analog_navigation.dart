import 'dart:async';
import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

import 'analog_navigation.dart';

/// Lê os dois eixos e o retorno ao centro na mesma amostra XInput.
class XInputAnalogNavigation {
  XInputAnalogNavigation(this.onDirection);

  final void Function(AnalogNavigationDirection) onDirection;
  final _navigationBySlot = <int, AnalogNavigation>{};
  Timer? _timer;
  Pointer<XINPUT_STATE>? _state;

  void updateSlots(List<int> connectedSlots) {
    _navigationBySlot.removeWhere((slot, _) => !connectedSlots.contains(slot));
    for (final slot in connectedSlots) {
      _navigationBySlot.putIfAbsent(slot, AnalogNavigation.new);
    }

    if (_navigationBySlot.isEmpty) {
      _timer?.cancel();
      _timer = null;
      return;
    }

    final state = _state ??= calloc<XINPUT_STATE>();
    _timer ??= Timer.periodic(
      const Duration(milliseconds: 16),
      (_) => _readSticks(state),
    );
  }

  void _readSticks(Pointer<XINPUT_STATE> state) {
    for (final entry in _navigationBySlot.entries) {
      if (XInputGetState(entry.key, state) != 0) {
        entry.value.update(0, 0);
        continue;
      }
      final gamepad = state.ref.Gamepad;
      final direction = entry.value.update(gamepad.sThumbLX, gamepad.sThumbLY);
      if (direction != null) onDirection(direction);
    }
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    _navigationBySlot.clear();
    final state = _state;
    if (state != null) calloc.free(state);
    _state = null;
  }
}
