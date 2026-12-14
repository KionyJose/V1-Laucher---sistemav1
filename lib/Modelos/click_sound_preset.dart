/// Catálogo de efeitos curtos disponíveis para movimento e confirmação.
class ClickSoundOption {
  const ClickSoundOption(this.asset, this.label);
  final String asset, label;

  static const options = [
    ClickSoundOption('Sons/SomMovimento.mp3', 'Padrão · Movimento'),
    ClickSoundOption(
        'Sons/SomMovimentoBaixo.mp3', 'Padrão · Movimento alternativo'),
    ClickSoundOption('Sons/SomClick.mp3', 'Padrão · Clique'),
    ClickSoundOption('somClickRetro.MP3', 'Retro · Navegação'),
    ClickSoundOption('Sons/Slim/move_8bit.wav', 'Slim · Movimento 8-bit'),
    ClickSoundOption('Sons/Slim/open_8bit.wav', 'Slim · Clique 8-bit'),
    ClickSoundOption(
        'Sons/Futurista/click_move_futurista.wav', 'Futurista · Movimento'),
    ClickSoundOption(
        'Sons/Futurista/click_enter_futurista.wav', 'Futurista · Clique'),
    ClickSoundOption(
        'Sons/Futurista/move.wav', 'Futurista · Movimento alternativo'),
    ClickSoundOption(
        'Sons/Futurista/open.wav', 'Futurista · Clique alternativo'),
    ClickSoundOption('Sons/GtaVI/move.wav', 'GTA VI · Movimento'),
    ClickSoundOption('Sons/GtaVI/enter.wav', 'GTA VI · Clique'),
    ClickSoundOption('Sons/Transversal/wind_slap_left.wav',
        'Transversal · Movimento à esquerda'),
    ClickSoundOption('Sons/Transversal/wind_slap_right.wav',
        'Transversal · Movimento à direita'),
    ClickSoundOption('Sons/SomCheat.mp3', 'Sistema · Efeito especial'),
    ClickSoundOption('Sons/SomCheat2.mp3', 'Sistema · Aviso'),
  ];

  static String validAsset(String? asset, String fallback) =>
      options.any((sound) => sound.asset == asset) ? asset! : fallback;

  static String labelFor(String asset) => options
      .firstWhere((sound) => sound.asset == asset, orElse: () => options.first)
      .label;
}

class ClickSoundPreset {
  const ClickSoundPreset({
    required this.useInterface,
    required this.movement,
    required this.click,
  });

  final bool useInterface;
  final String movement, click;
}
