import 'package:flutter/material.dart';
import 'package:games_core/games_core.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../providers/theme_provider.dart';
import '../../../widgets/editorial_ui.dart';
import 'solo_stats_service.dart';

class SoloLaunchConfig {
  final BotDifficulty difficulty;
  final BotPersonality personality;
  final bool isPracticeMode;

  const SoloLaunchConfig({
    required this.difficulty,
    this.personality = BotPersonality.dreamer,
    this.isPracticeMode = false,
  });
}

class SoloModeSheet extends StatefulWidget {
  final String gameId;
  final String gameTitle;

  const SoloModeSheet({
    super.key,
    required this.gameId,
    required this.gameTitle,
  });

  static Future<SoloLaunchConfig?> show(
    BuildContext context, {
    required String gameId,
    required String gameTitle,
  }) {
    return showModalBottomSheet<SoloLaunchConfig>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => SoloModeSheet(gameId: gameId, gameTitle: gameTitle),
    );
  }

  @override
  State<SoloModeSheet> createState() => _SoloModeSheetState();
}

class _SoloModeSheetState extends State<SoloModeSheet> {
  BotDifficulty _difficulty = BotDifficulty.medium;
  BotPersonality _personality = BotPersonality.dreamer;
  bool _practiceMode = false;
  SoloRecord _record = const SoloRecord();

  @override
  void initState() {
    super.initState();
    _loadRecord();
  }

  Future<void> _loadRecord() async {
    final rec = await SoloStatsService.getRecord(widget.gameId, _difficulty);
    if (mounted) setState(() => _record = rec);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final palette = theme.currentPalette;
    final isDark = theme.isDark;

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewPadding.bottom + 20,
      ),
      decoration: BoxDecoration(
        color: palette.cardBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: palette.crispBorderColor(isDark)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: palette.secondaryText.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Solo Practice · ${widget.gameTitle}',
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: palette.primaryText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Plays offline against a local strategic bot. Never affects partner league stats.',
            style: TextStyle(fontSize: 12.5, color: palette.secondaryText),
          ),
          const SizedBox(height: 16),
          Text(
            'BOT DIFFICULTY',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w700,
              color: palette.secondaryText,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: BotDifficulty.values.map((d) {
              final selected = _difficulty == d;
              final label = d.name[0].toUpperCase() + d.name.substring(1);
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: d == BotDifficulty.hard ? 0 : 8),
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _difficulty = d);
                      _loadRecord();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: selected
                            ? palette.accentColor.withValues(alpha: 0.18)
                            : palette.flatSurfaceColor(isDark),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? palette.accentColor
                              : palette.crispBorderColor(isDark),
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: selected ? palette.accentColor : palette.primaryText,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Text(
            switch (_difficulty) {
              BotDifficulty.easy => 'Easy: Relaxed practice with occasional safe suboptimal choices.',
              BotDifficulty.medium => 'Medium: Tactical 2-ply evaluation that punishes careless openings.',
              BotDifficulty.hard => 'Hard: Deep lookahead, resource timing & adaptive planning.',
            },
            style: TextStyle(fontSize: 12, color: palette.secondaryText),
          ),
          if (widget.gameId == 'mind_meld') ...[
            const SizedBox(height: 14),
            Text(
              'BOT PERSONALITY',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w700,
                color: palette.secondaryText,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: BotPersonality.values.map((p) {
                final selected = _personality == p;
                final label = p.name[0].toUpperCase() + p.name.substring(1);
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: p == BotPersonality.chaotic ? 0 : 8),
                    child: GestureDetector(
                      onTap: () => setState(() => _personality = p),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: selected
                              ? palette.accentColor.withValues(alpha: 0.16)
                              : palette.flatSurfaceColor(isDark),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected
                                ? palette.accentColor
                                : palette.crispBorderColor(isDark),
                          ),
                        ),
                        child: Center(
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: selected ? palette.accentColor : palette.primaryText,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _practiceMode,
              activeTrackColor: palette.accentColor,
              title: Text(
                'Practice Mode (Unlimited Retries)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.primaryText,
                ),
              ),
              subtitle: Text(
                'No 5-attempt limit or score penalty',
                style: TextStyle(fontSize: 11.5, color: palette.secondaryText),
              ),
              onChanged: (v) => setState(() => _practiceMode = v),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.flatSurfaceColor(isDark),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.crispBorderColor(isDark)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Solo Record (${_difficulty.name})',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.secondaryText,
                  ),
                ),
                Text(
                  '${_record.wins}W · ${_record.losses}L · ${_record.draws}D · Best ${_record.bestScore}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: palette.primaryText,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: EditorialPillButton(
              label: 'Start Solo Match',
              icon: Icons.smart_toy_rounded,
              expand: true,
              onTap: () {
                Navigator.pop(
                  context,
                  SoloLaunchConfig(
                    difficulty: _difficulty,
                    personality: _personality,
                    isPracticeMode: _practiceMode,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
