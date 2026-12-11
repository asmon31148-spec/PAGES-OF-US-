/// Transliterates Devanagari (Hindi) lyrics into readable Romanized English (Hinglish)
/// so users who cannot read Hindi script can sing along effortlessly.
class LyricTransliterator {
  static final RegExp _devanagariRegex = RegExp(r'[\u0900-\u097F]');

  static bool hasDevanagari(String text) => _devanagariRegex.hasMatch(text);

  static const Map<int, String> _independentVowels = {
    0x0905: 'a',
    0x0906: 'aa',
    0x0907: 'i',
    0x0908: 'ee',
    0x0909: 'u',
    0x090A: 'oo',
    0x090B: 'ri',
    0x090F: 'e',
    0x0910: 'ai',
    0x0913: 'o',
    0x0914: 'au',
    0x090D: 'e',
    0x0911: 'o',
  };

  static const Map<int, String> _matras = {
    0x093E: 'a',
    0x093F: 'i',
    0x0940: 'ee',
    0x0941: 'u',
    0x0942: 'oo',
    0x0943: 'ri',
    0x0947: 'e',
    0x0948: 'ai',
    0x094B: 'o',
    0x094C: 'au',
    0x0945: 'e',
    0x0949: 'o',
  };

  static const Map<int, String> _consonants = {
    0x0915: 'k',
    0x0916: 'kh',
    0x0917: 'g',
    0x0918: 'gh',
    0x0919: 'ng',
    0x091A: 'ch',
    0x091B: 'chh',
    0x091C: 'j',
    0x091D: 'jh',
    0x091E: 'ny',
    0x091F: 't',
    0x0920: 'th',
    0x0921: 'd',
    0x0922: 'dh',
    0x0923: 'n',
    0x0924: 't',
    0x0925: 'th',
    0x0926: 'd',
    0x0927: 'dh',
    0x0928: 'n',
    0x092A: 'p',
    0x092B: 'ph',
    0x092C: 'b',
    0x092D: 'bh',
    0x092E: 'm',
    0x092F: 'y',
    0x0930: 'r',
    0x0932: 'l',
    0x0935: 'v',
    0x0936: 'sh',
    0x0937: 'sh',
    0x0938: 's',
    0x0939: 'h',
    // Nukta forms
    0x0958: 'q',
    0x0959: 'kh',
    0x095A: 'gh',
    0x095B: 'z',
    0x095C: 'r',
    0x095D: 'rh',
    0x095E: 'f',
    0x095F: 'y',
  };

  static const int _virama = 0x094D;
  static const int _nukta = 0x093C;
  static const int _anusvara = 0x0902;
  static const int _chandrabindu = 0x0901;
  static const int _visarga = 0x0903;

  static String _applyNukta(String base) {
    switch (base) {
      case 'k':
        return 'q';
      case 'j':
        return 'z';
      case 'ph':
        return 'f';
      case 'd':
        return 'r';
      case 'dh':
        return 'rh';
      default:
        return base;
    }
  }

  /// Returns Romanized English for Devanagari text, or null if text has no Devanagari.
  static String? toRomanEnglish(String text) {
    if (!hasDevanagari(text)) return null;

    final out = StringBuffer();
    final units = text.runes.toList();
    int i = 0;

    while (i < units.length) {
      final cp = units[i];

      if (_independentVowels.containsKey(cp)) {
        out.write(_independentVowels[cp]);
        i++;
        continue;
      }

      if (_consonants.containsKey(cp)) {
        var cons = _consonants[cp]!;
        i++;

        // Handle combining nukta
        if (i < units.length && units[i] == _nukta) {
          cons = _applyNukta(cons);
          i++;
        }

        // Handle virama (halant)
        if (i < units.length && units[i] == _virama) {
          out.write(cons);
          i++;
          continue;
        }

        // Handle matra
        if (i < units.length && _matras.containsKey(units[i])) {
          out.write(cons);
          out.write(_matras[units[i]]);
          i++;
          continue;
        }

        // Inherent schwa 'a': drop at word-end unless single-consonant word
        final atWordEnd = i >= units.length || !_isDevanagariLetter(units[i]);
        final prevWasDevanagari = i >= 2 && _isDevanagariLetter(units[i - 2]);
        out.write(cons);
        if (!(atWordEnd && prevWasDevanagari)) {
          out.write('a');
        }
        continue;
      }

      if (cp == _anusvara || cp == _chandrabindu) {
        final next = (i + 1 < units.length) ? units[i + 1] : 0;
        // Before labials (p, ph, b, bh, m) use 'm', otherwise 'n'
        final isLabial = next >= 0x092A && next <= 0x092E;
        out.write(isLabial ? 'm' : 'n');
        i++;
        continue;
      }

      if (cp == _visarga) {
        out.write('h');
        i++;
        continue;
      }

      if (cp == 0x0964) {
        out.write('.');
        i++;
        continue;
      }

      out.writeCharCode(cp);
      i++;
    }

    final result = out.toString().trim();
    if (result.isEmpty) return null;
    return result[0].toUpperCase() + result.substring(1);
  }

  static bool _isDevanagariLetter(int cp) =>
      _independentVowels.containsKey(cp) || _consonants.containsKey(cp) || _matras.containsKey(cp);
}
