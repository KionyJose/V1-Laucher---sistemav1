import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Traduz os eventos Raw Input do runner para os comandos do launcher.
class RawInputGamepad {
  static const _channel = MethodChannel('gamepad_guide_button');
  static final _dualSenseCount = ValueNotifier<int>(0);
  static bool _registrado = false;

  static ValueListenable<int> get dualSenseCount => _dualSenseCount;
  static VoidCallback? onXboxGuidePressed;
  static void Function(String comando)? onDualSensePressed;
  static void Function(int x, int y, bool reset)? onDualSenseLeftStick;

  static const _launcherButtons = {
    'X': '1',
    'A': '2',
    'B': '3',
    'Y': '4',
    'UP': 'CIMA',
    'DOWN': 'BAIXO',
    'LEFT': 'ESQUERDA',
    'RIGHT': 'DIREITA',
  };

  static Future<void> inicializar() async {
    if (_registrado) return;

    // A enumeração de controles conectados pode chegar durante o registro.
    _channel.setMethodCallHandler(_handleMethodCall);
    try {
      _registrado =
          await _channel.invokeMethod<bool>('registerRawInput') ?? false;
      if (!_registrado) debugPrint('[GAMEPAD] Falha ao registrar Raw Input');
    } on PlatformException catch (error) {
      debugPrint('[GAMEPAD] Falha ao registrar Raw Input: ${error.message}');
    } on MissingPluginException catch (error) {
      debugPrint('[GAMEPAD] Canal Raw Input indisponível: ${error.message}');
    }
  }

  static Future<void> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onDualSenseConnectionChanged':
        _dualSenseCount.value = call.arguments as int;
        break;
      case 'onDualSenseButton':
        final args = call.arguments as Map;
        if (args['pressed'] == true && args['canceled'] != true) {
          final button = args['button'] as String;
          onDualSensePressed?.call(_launcherButtons[button] ?? button);
        }
        break;
      case 'onDualSenseAnalog':
        final args = call.arguments as Map;
        if (args['stick'] == 'L') {
          // HID usa Y positivo para baixo. O launcher padroniza Y positivo para cima.
          onDualSenseLeftStick?.call(
            args['rawX'] as int,
            -(args['rawY'] as int),
            args['reset'] == true,
          );
        }
        break;
      case 'onGuideButtonPressed':
        final args = call.arguments as Map?;
        if (args?['controller'] == 'Xbox' && args?['byte'] == 12) {
          onXboxGuidePressed?.call();
        }
        break;
    }
  }
}
