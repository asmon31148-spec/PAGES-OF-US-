import 'bot_policy.dart';
import 'mind_meld.dart';
import 'seeded_rng.dart';

class MindMeldConceptCluster {
  final String targetWord;
  final String category;
  final List<String> variants;
  final String hint;

  const MindMeldConceptCluster({
    required this.targetWord,
    required this.category,
    required this.variants,
    required this.hint,
  });
}

class MindMeldBotReply {
  final String botWord;
  final String targetCategory;
  final String reaction;
  final String? progressiveHint;

  const MindMeldBotReply({
    required this.botWord,
    required this.targetCategory,
    required this.reaction,
    this.progressiveHint,
  });
}

/// Curated offline semantic association partner for Mind Meld solo mode.
/// Never calls a live LLM; deterministic & fair.
class MindMeldBot {
  static const Map<String, List<MindMeldConceptCluster>> _themeClusters = {
    'rain': [
      MindMeldConceptCluster(
        targetWord: 'chai',
        category: 'a drink',
        variants: ['tea', 'masala chai', 'hot tea'],
        hint: 'Something warm you sip while watching droplets',
      ),
      MindMeldConceptCluster(
        targetWord: 'petrichor',
        category: 'a smell',
        variants: ['earth', 'wet earth', 'soil', 'mud'],
        hint: 'The earthy scent right after the first shower',
      ),
      MindMeldConceptCluster(
        targetWord: 'thunder',
        category: 'a sound',
        variants: ['lightning', 'storm', 'rumble'],
        hint: 'A dramatic rumble across the dark sky',
      ),
    ],
    'midnight': [
      MindMeldConceptCluster(
        targetWord: 'stars',
        category: 'a sky',
        variants: ['starlight', 'moon', 'moonlight'],
        hint: 'Quiet lights above when the city sleeps',
      ),
      MindMeldConceptCluster(
        targetWord: 'silence',
        category: 'a sound',
        variants: ['quiet', 'stillness', 'peace'],
        hint: 'What fills the room after everyone goes to bed',
      ),
      MindMeldConceptCluster(
        targetWord: 'maggi',
        category: 'a snack',
        variants: ['noodles', 'ramen', 'coffee'],
        hint: 'A classic late-night craving',
      ),
    ],
    'sunday chai': [
      MindMeldConceptCluster(
        targetWord: 'pakora',
        category: 'a snack',
        variants: ['pakoda', 'biscuit', 'samosa'],
        hint: 'Crispy evening snack paired with a hot cup',
      ),
      MindMeldConceptCluster(
        targetWord: 'ginger',
        category: 'a flavor',
        variants: ['adrak', 'cardamom', 'elaichi', 'masala'],
        hint: 'An aromatic spice crushed into the pot',
      ),
    ],
    'winter': [
      MindMeldConceptCluster(
        targetWord: 'blanket',
        category: 'a clothing',
        variants: ['sweater', 'hoodie', 'shawl', 'scarf'],
        hint: 'Something cozy you wrap around yourself',
      ),
      MindMeldConceptCluster(
        targetWord: 'coffee',
        category: 'a drink',
        variants: ['hot chocolate', 'chai', 'cocoa'],
        hint: 'A steaming mug between cold hands',
      ),
    ],
    'coffee': [
      MindMeldConceptCluster(
        targetWord: 'morning',
        category: 'a time',
        variants: ['sunrise', 'dawn', 'breakfast'],
        hint: 'When the first cup wakes you up',
      ),
      MindMeldConceptCluster(
        targetWord: 'cafe',
        category: 'a place',
        variants: ['bakery', 'bookshop', 'balcony'],
        hint: 'A cozy spot with warm lighting',
      ),
    ],
    'beach': [
      MindMeldConceptCluster(
        targetWord: 'waves',
        category: 'a sound',
        variants: ['ocean', 'sea', 'tide', 'water'],
        hint: 'Rhythmic motion along the shore',
      ),
      MindMeldConceptCluster(
        targetWord: 'sunset',
        category: 'a time',
        variants: ['golden', 'orange', 'evening'],
        hint: 'Warm colors melting into the horizon',
      ),
    ],
    'mountains': [
      MindMeldConceptCluster(
        targetWord: 'clouds',
        category: 'a view',
        variants: ['mist', 'fog', 'peaks', 'snow'],
        hint: 'Drifting softly across the high ridges',
      ),
      MindMeldConceptCluster(
        targetWord: 'bonfire',
        category: 'a warmth',
        variants: ['campfire', 'jacket', 'chai'],
        hint: 'Keeping warm under crisp mountain air',
      ),
    ],
  };

  static const Map<String, List<MindMeldConceptCluster>> _categoryFallbacks = {
    'a drink': [
      MindMeldConceptCluster(targetWord: 'chai', category: 'a drink', variants: ['tea', 'coffee', 'latte'], hint: 'A comforting warm cup'),
    ],
    'a snack': [
      MindMeldConceptCluster(targetWord: 'pakora', category: 'a snack', variants: ['fries', 'pizza', 'maggi'], hint: 'Something tasty to share'),
    ],
    'a feeling': [
      MindMeldConceptCluster(targetWord: 'warmth', category: 'a feeling', variants: ['peace', 'love', 'cozy', 'joy'], hint: 'A soft, comforting emotion'),
    ],
    'a sound': [
      MindMeldConceptCluster(targetWord: 'music', category: 'a sound', variants: ['song', 'melody', 'laughter'], hint: 'Something you love hearing together'),
    ],
    'a color': [
      MindMeldConceptCluster(targetWord: 'gold', category: 'a color', variants: ['amber', 'blue', 'crimson'], hint: 'A rich, atmospheric shade'),
    ],
    'a place': [
      MindMeldConceptCluster(targetWord: 'home', category: 'a place', variants: ['balcony', 'rooftop', 'cafe'], hint: 'Somewhere quiet for two'),
    ],
  };

  static MindMeldConceptCluster pickTargetForTheme({
    required String themeWord,
    required List<String> categories,
    required BotDifficulty difficulty,
    required SeededRng rng,
  }) {
    final key = MindMeldMatcher.normalize(themeWord);
    final specific = _themeClusters[key];
    if (specific != null && specific.isNotEmpty) {
      if (difficulty == BotDifficulty.easy) return specific.first;
      return specific[rng.nextInt(specific.length)];
    }

    for (final cat in categories) {
      final fb = _categoryFallbacks[cat];
      if (fb != null && fb.isNotEmpty) {
        return fb[rng.nextInt(fb.length)];
      }
    }

    return const MindMeldConceptCluster(
      targetWord: 'love',
      category: 'a feeling',
      variants: ['heart', 'home', 'warmth', 'peace'],
      hint: 'Think of what brings you both closer',
    );
  }

  static bool matchesConcept(
    String playerWord,
    MindMeldConceptCluster target, {
    List<Set<String>> extraAliases = const [],
  }) {
    if (MindMeldMatcher.isMatch(
      playerWord,
      target.targetWord,
      extraAliasGroups: extraAliases,
    )) {
      return true;
    }
    for (final v in target.variants) {
      if (MindMeldMatcher.isMatch(playerWord, v, extraAliasGroups: extraAliases)) {
        return true;
      }
    }
    return false;
  }

  static MindMeldBotReply reactToMiss({
    required MindMeldConceptCluster target,
    required int attemptNumber,
    required BotDifficulty difficulty,
    required BotPersonality personality,
  }) {
    final reaction = switch (personality) {
      BotPersonality.dreamer => 'I drifted toward "${target.category}" — let us meet halfway.',
      BotPersonality.literal => 'Close! I was thinking in terms of ${target.category}.',
      BotPersonality.chaotic => 'Plot twist! My mind jumped to ${target.category}.',
    };

    final showHint = difficulty == BotDifficulty.easy ||
        (difficulty == BotDifficulty.medium && attemptNumber >= 2) ||
        (difficulty == BotDifficulty.hard && attemptNumber >= 3);

    return MindMeldBotReply(
      botWord: target.targetWord,
      targetCategory: target.category,
      reaction: reaction,
      progressiveHint: showHint ? target.hint : null,
    );
  }
}
