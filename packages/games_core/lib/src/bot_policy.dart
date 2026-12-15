/// Shared bot difficulty and personality definitions for Playroom solo mode.
enum BotDifficulty {
  easy,
  medium,
  hard,
}

/// Playful association personalities for Mind Meld solo mode.
enum BotPersonality {
  dreamer,
  literal,
  chaotic,
}

/// Player controller metadata separating human and local bot participants.
enum PlayerControllerType {
  human,
  bot,
}

class BotProfile {
  final String id;
  final String name;
  final BotDifficulty difficulty;
  final BotPersonality? personality;
  final String tagline;

  const BotProfile({
    required this.id,
    required this.name,
    required this.difficulty,
    this.personality,
    required this.tagline,
  });

  String get difficultyLabel {
    switch (difficulty) {
      case BotDifficulty.easy:
        return 'Easy';
      case BotDifficulty.medium:
        return 'Medium';
      case BotDifficulty.hard:
        return 'Hard';
    }
  }

  static BotProfile forGame({
    required String gameId,
    required BotDifficulty difficulty,
    BotPersonality? personality,
  }) {
    final diffTag = switch (difficulty) {
      BotDifficulty.easy => 'Relaxed practice',
      BotDifficulty.medium => 'Balanced tactician',
      BotDifficulty.hard => 'Sharp strategist',
    };
    if (gameId == 'mind_meld') {
      final p = personality ?? BotPersonality.dreamer;
      final pName = switch (p) {
        BotPersonality.dreamer => 'Poetic Bot',
        BotPersonality.literal => 'Literal Bot',
        BotPersonality.chaotic => 'Wildcard Bot',
      };
      return BotProfile(
        id: 'bot_mind_meld_${p.name}',
        name: '$pName (${difficulty.name[0].toUpperCase()}${difficulty.name.substring(1)})',
        difficulty: difficulty,
        personality: p,
        tagline: '$diffTag · Local practice partner',
      );
    }
    final baseName = switch (gameId) {
      'heist' => 'Mansion Bot',
      _ => 'Grid Bot',
    };
    return BotProfile(
      id: 'bot_$gameId',
      name: '$baseName (${difficulty.name[0].toUpperCase()}${difficulty.name.substring(1)})',
      difficulty: difficulty,
      tagline: '$diffTag · Local practice opponent',
    );
  }
}

/// Abstract controller interface for human and bot players outside the rules engine.
abstract class GamePlayerController<TState, TAction> {
  String get playerId;
  PlayerControllerType get controllerType;
  bool get isBot => controllerType == PlayerControllerType.bot;

  Future<TAction> selectAction(TState state);
}
