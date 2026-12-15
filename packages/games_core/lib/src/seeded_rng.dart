/// Deterministic xorshift32 PRNG so both phones compute identical random
/// layouts, floor plans, and theme orders from the shared match seed.
class SeededRng {
  int _state;

  SeededRng(int seed) : _state = (seed == 0 ? 0x6D2B79F5 : seed) & 0x7FFFFFFF;

  int nextInt(int max) {
    if (max <= 1) return 0;
    var x = _state;
    x ^= (x << 13) & 0x7FFFFFFF;
    x ^= (x >> 17) & 0x7FFFFFFF;
    x ^= (x << 5) & 0x7FFFFFFF;
    _state = x == 0 ? 0x6D2B79F5 : x;
    return _state % max;
  }

  double nextDouble() => nextInt(1 << 24) / (1 << 24);

  bool nextBool() => nextInt(2) == 1;

  List<T> shuffled<T>(Iterable<T> items) {
    final list = List<T>.from(items);
    for (var i = list.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final tmp = list[i];
      list[i] = list[j];
      list[j] = tmp;
    }
    return list;
  }

  /// Stable 32-bit FNV-1a string hash that produces identical results across
  /// Dart VM, Flutter Android/iOS, and web runs (unlike String.hashCode).
  static int stableStringHash(String input) {
    var hash = 0x811c9dc5;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7FFFFFFF;
    }
    return hash;
  }
}
