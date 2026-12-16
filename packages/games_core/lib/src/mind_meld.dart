import 'dart:math' as math;

class MindMeldConstants {
  static const int themesPerSession = 5;
  static const int maxAttemptsPerTheme = 5;
  static const int nudgeDelaySeconds = 45;
  static const int skipDelaySeconds = 90;
  static const int clueCost = 2;
  static const int perfectSyncBonus = 5;

  static int pointsForAttempt(int attemptNumber) {
    switch (attemptNumber) {
      case 1:
        return 10;
      case 2:
        return 7;
      case 3:
        return 5;
      case 4:
        return 3;
      case 5:
        return 2;
      default:
        return 0;
    }
  }
}

class MindMeldLevel {
  final String name;
  final int minScore;
  const MindMeldLevel(this.name, this.minScore);
}

class MindMeldLevels {
  static const List<MindMeldLevel> all = [
    MindMeldLevel('Strangers at a bus stop', 0),
    MindMeldLevel('Sunday chai', 100),
    MindMeldLevel('Same wavelength', 300),
    MindMeldLevel('Late-night telepathy', 700),
    MindMeldLevel('Two halves of one thought', 1500),
  ];

  static MindMeldLevel currentForScore(int syncScore) {
    var current = all.first;
    for (final lvl in all) {
      if (syncScore >= lvl.minScore) current = lvl;
    }
    return current;
  }

  static MindMeldLevel? nextForScore(int syncScore) {
    for (final lvl in all) {
      if (syncScore < lvl.minScore) return lvl;
    }
    return null;
  }
}

class MindMeldMatcher {
  static final List<Set<String>> defaultAliasGroups = [
    {'pakora', 'pakoda', 'pakode', 'bhajiya'},
    {'chai', 'tea', 'masala chai', 'cha'},
    {'baarish', 'barish', 'rain', 'bristi'},
    {'chand', 'chaand', 'moon'},
    {'dil', 'heart', 'hridoy'},
    {'khushi', 'happiness', 'joy'},
    {'neend', 'sleep', 'ghoom'},
    {'khana', 'food', 'khabar'},
    {'pyar', 'pyaar', 'love', 'bhalobasha'},
    {'subah', 'morning', 'shokal'},
    {'raat', 'night', 'ratri'},
    {'samundar', 'samudra', 'ocean', 'sea'},
    {'pahaad', 'pahad', 'mountain', 'mountains'},
    {'gaana', 'gana', 'song', 'music'},
    {'billi', 'cat', 'kitty', 'meow'},
    {'kutta', 'dog', 'puppy'},
    {'phool', 'flower', 'flowers'},
    {'tara', 'taara', 'star', 'stars'},
  ];

  static final Map<String, String> _combiningStripMap = {
    'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
    'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ñ': 'n', 'ç': 'c',
  };

  /// Lower-cases, trims, strips accents/diacritics & punctuation, and normalizes whitespace.
  /// Preserves non-Latin Unicode scripts (Hindi Devanagari, Bengali, etc.).
  static String normalize(String input) {
    var s = input.trim().toLowerCase();
    final buf = StringBuffer();
    for (final rune in s.runes) {
      final ch = String.fromCharCode(rune);
      if (_combiningStripMap.containsKey(ch)) {
        buf.write(_combiningStripMap[ch]);
        continue;
      }
      // Strip Unicode combining marks (0x0300..0x036F)
      if (rune >= 0x0300 && rune <= 0x036F) continue;
      // Strip ASCII punctuation
      if ((rune >= 0x21 && rune <= 0x2F) ||
          (rune >= 0x3A && rune <= 0x40) ||
          (rune >= 0x5B && rune <= 0x60) ||
          (rune >= 0x7B && rune <= 0x7E)) {
        continue;
      }
      buf.write(ch);
    }
    return buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static bool isMatch(
    String rawA,
    String rawB, {
    List<Set<String>> extraAliasGroups = const [],
  }) {
    final a = normalize(rawA);
    final b = normalize(rawB);
    if (a.isEmpty || b.isEmpty) return false;
    if (a == b) return true;

    for (final grp in [...defaultAliasGroups, ...extraAliasGroups]) {
      final normGrp = grp.map(normalize).toSet();
      if (normGrp.contains(a) && normGrp.contains(b)) {
        return true;
      }
    }

    if (a.length >= 5 && b.length >= 5 && levenshtein(a, b) <= 1) {
      // Prevent unrelated 5-letter words with different leading stems (e.g. train vs brain)
      final samePrefix = a.codeUnitAt(0) == b.codeUnitAt(0) &&
          a.codeUnitAt(1) == b.codeUnitAt(1);
      if (samePrefix) return true;
    }

    // Plural / singular & leading article normalization ("the stars" == "star")
    String stem(String w) {
      var res = w.replaceFirst(RegExp(r'^(the|a|an)\s+'), '');
      if (res.length >= 5 && res.endsWith('es') && !res.endsWith('ses')) {
        res = res.substring(0, res.length - 2);
      } else if (res.length >= 4 && res.endsWith('s') && !res.endsWith('ss')) {
        res = res.substring(0, res.length - 1);
      }
      return res;
    }
    if (stem(a) == stem(b)) return true;

    return false;
  }

  /// Returns true when two non-matching answers share a word or are close enough
  /// to offer a "Close Match" suggestion.
  static bool isCloseMatch(String rawA, String rawB) {
    final a = normalize(rawA);
    final b = normalize(rawB);
    if (a.isEmpty || b.isEmpty || a == b) return false;
    final wordsA = a.split(' ').where((w) => w.length >= 3).toSet();
    final wordsB = b.split(' ').where((w) => w.length >= 3).toSet();
    if (wordsA.intersection(wordsB).isNotEmpty) return true;
    if (a.length >= 5 && b.length >= 5 && levenshtein(a, b) <= 2) return true;
    return false;
  }

  static int levenshtein(String s, String t) {
    if (s == t) return 0;
    if (s.isEmpty) return t.length;
    if (t.isEmpty) return s.length;

    final sRunes = s.runes.toList();
    final tRunes = t.runes.toList();
    var prev = List<int>.generate(tRunes.length + 1, (j) => j);
    var curr = List<int>.filled(tRunes.length + 1, 0);

    for (var i = 0; i < sRunes.length; i++) {
      curr[0] = i + 1;
      for (var j = 0; j < tRunes.length; j++) {
        final cost = sRunes[i] == tRunes[j] ? 0 : 1;
        curr[j + 1] = math.min(
          math.min(curr[j] + 1, prev[j + 1] + 1),
          prev[j] + cost,
        );
      }
      final tmp = prev;
      prev = curr;
      curr = tmp;
    }
    return prev[tRunes.length];
  }

  static int scoreTheme({
    required int attemptNumber,
    required bool usedClue,
    required bool previousWasAttemptOne,
  }) {
    var pts = MindMeldConstants.pointsForAttempt(attemptNumber);
    if (pts <= 0) return 0;
    if (attemptNumber == 1 && previousWasAttemptOne) {
      pts += MindMeldConstants.perfectSyncBonus;
    }
    if (usedClue) {
      pts = math.max(1, pts - MindMeldConstants.clueCost);
    }
    return pts;
  }
}
