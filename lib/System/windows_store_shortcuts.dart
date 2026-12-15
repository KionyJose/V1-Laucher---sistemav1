import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';
import 'package:win32/win32.dart' as win;

import 'windows_game_discovery.dart';

enum WindowsStore {
  epic('Epic Games', 'epic.png'),
  steam('Steam', 'steam.png'),
  xbox('Xbox', 'xbox.png');

  const WindowsStore(this.name, this.logo);

  final String name;
  final String logo;

  Future<void> open() async {
    if (!Platform.isWindows) {
      throw UnsupportedError('Os atalhos das lojas exigem o Windows.');
    }
    switch (this) {
      case WindowsStore.steam:
        final pastas = await readWindowsSteamDirectories();
        if (await _abrirExecutavel([
          for (final pasta in pastas) p.windows.join(pasta, 'steam.exe'),
          for (final pasta in _pastasDeProgramas)
            p.windows.join(pasta, 'Steam', 'steam.exe'),
        ])) {
          return;
        }
        await _abrirProtocolo('steam://store');
      case WindowsStore.epic:
        if (await _abrirExecutavel([
          for (final pasta in _pastasDeProgramas)
            for (final arquitetura in ['Win64', 'Win32'])
              p.windows.join(pasta, 'Epic Games', 'Launcher', 'Portal',
                  'Binaries', arquitetura, 'EpicGamesLauncher.exe'),
        ])) {
          return;
        }
        await _abrirProtocolo('com.epicgames.launcher://store');
      case WindowsStore.xbox:
        _ativarXbox();
    }
  }

  static Iterable<String> get _pastasDeProgramas => [
        Platform.environment['ProgramFiles(x86)'],
        Platform.environment['ProgramFiles'],
      ].whereType<String>().where((pasta) => pasta.isNotEmpty);

  static Future<bool> _abrirExecutavel(List<String> caminhos) async {
    for (final caminho in caminhos) {
      final arquivo = File(caminho);
      if (!await arquivo.exists()) continue;
      await Process.start(arquivo.path, const [],
          workingDirectory: arquivo.parent.path, mode: ProcessStartMode.detached);
      return true;
    }
    return false;
  }

  static Future<void> _abrirProtocolo(String endereco) async {
    if (!await launchUrl(Uri.parse(endereco),
        mode: LaunchMode.externalApplication)) {
      throw ProcessException(endereco, const [], 'Atalho indisponível');
    }
  }

  static void _ativarXbox() {
    final com = win.CoInitializeEx(nullptr, win.COINIT.COINIT_APARTMENTTHREADED);
    if (win.FAILED(com) && com != win.RPC_E_CHANGED_MODE) {
      throw win.WindowsException(com);
    }
    final appId =
        'Microsoft.GamingApp_8wekyb3d8bbwe!Microsoft.Xbox.App'.toNativeUtf16();
    final pid = calloc<Uint32>();
    win.ApplicationActivationManager? ativador;
    try {
      ativador = win.ApplicationActivationManager.createInstance();
      final resultado = ativador.activateApplication(appId, nullptr, 0, pid);
      if (win.FAILED(resultado)) throw win.WindowsException(resultado);
    } finally {
      if (ativador != null) {
        ativador.detach();
        ativador.release();
        calloc.free(ativador.ptr);
      }
      calloc.free(pid);
      calloc.free(appId);
      if (!win.FAILED(com)) win.CoUninitialize();
    }
  }
}
