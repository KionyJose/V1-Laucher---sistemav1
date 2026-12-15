enum AnalogNavigationDirection { up, down, left, right }

/// Converte uma amostra do analógico esquerdo em um passo de navegação.
/// X positivo aponta à direita e Y positivo aponta para cima.
class AnalogNavigation {
  static const _activationRadius = 24000;
  static const _releaseRadius = 10000;
  static const _diagonalMarginDivisor = 12;

  bool _armed = true;
  bool _preferVertical = true;

  AnalogNavigationDirection? update(int x, int y) {
    final radiusSquared = x * x + y * y;
    if (radiusSquared <= _releaseRadius * _releaseRadius) {
      _armed = true;
      return null;
    }
    if (!_armed || radiusSquared < _activationRadius * _activationRadius) {
      return null;
    }

    final horizontal = x.abs();
    final vertical = y.abs();
    final strongest = horizontal > vertical ? horizontal : vertical;
    final nearDiagonal =
        (horizontal - vertical).abs() * _diagonalMarginDivisor <= strongest;
    final useVertical = nearDiagonal ? _preferVertical : vertical > horizontal;
    _preferVertical = useVertical;
    _armed = false;

    if (useVertical) {
      return y > 0
          ? AnalogNavigationDirection.up
          : AnalogNavigationDirection.down;
    }
    return x > 0
        ? AnalogNavigationDirection.right
        : AnalogNavigationDirection.left;
  }
}
