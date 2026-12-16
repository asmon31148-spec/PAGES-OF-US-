import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../core/utils/author_identity.dart';
import '../../../core/widgets/liquid_glass/liquid_glass_card.dart';
import '../../../core/widgets/liquid_glass/liquid_glass_button.dart';
import '../../../core/widgets/liquid_glass/liquid_glass_theme.dart';
import '../../../widgets/editorial_ui.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/memories_provider.dart';
import '../../../data/models/letter_item.dart';
import '../screens/letter_book_screen.dart';

class LetterboxSubview extends StatefulWidget {
  const LetterboxSubview({super.key});

  @override
  State<LetterboxSubview> createState() => _LetterboxSubviewState();
}

class _LetterboxSubviewState extends State<LetterboxSubview> {
  LetterItem? _openedLetter;

  IconData _emblemForCategory(String category) {
    final c = category.toLowerCase();
    if (c.contains('anniversary') || c.contains('love')) {
      return Icons.favorite_rounded;
    }
    if (c.contains('quiet') || c.contains('night')) {
      return Icons.nightlight_round;
    }
    if (c.contains('miss') || c.contains('distance')) {
      return Icons.mark_email_unread_rounded;
    }
    if (c.contains('reminder') || c.contains('care')) {
      return Icons.spa_rounded;
    }
    if (c.contains('birthday') || c.contains('celebrat')) {
      return Icons.cake_rounded;
    }
    return Icons.mail_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final themeProv = context.watch<ThemeProvider>();
    final isDark = themeProv.isDark;
    final palette = themeProv.currentPalette;
    final memoriesProvider = context.watch<MemoriesProvider>();
    final authProvider = context.watch<AuthProvider>();
    final spaceId = authProvider.effectiveSpaceId ?? '';

    final letters = memoriesProvider.letters;
    final sealedCount = letters.where((l) {
      if (l.sealedUntilDate == null) return false;
      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      return todayStr.compareTo(l.sealedUntilDate!) < 0;
    }).length;

    return Column(
      children: [
        // Redesigned Storybook Hero Card
        LiquidGlassCard(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          radius: 22,
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.accentColor.withValues(alpha: isDark ? 0.20 : 0.12),
                  border: Border.all(
                    color: palette.accentColor.withValues(alpha: 0.40),
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(Icons.menu_book_rounded, color: palette.accentColor, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'OUR STORYBOOK',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: palette.accentColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      letters.isEmpty
                          ? 'Start your first chapter'
                          : '${letters.length} ${letters.length == 1 ? 'letter' : 'letters'}${sealedCount > 0 ? ' · $sealedCount sealed' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: palette.primaryText,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (letters.isNotEmpty) ...[
                    TactileTap(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => LetterBookScreen(
                              letters: letters,
                              spaceId: spaceId,
                              startInWriteMode: false,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: palette.subtleFillColor(isDark),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: palette.crispBorderColor(isDark)),
                        ),
                        child: Text(
                          'Read',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: palette.primaryText,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  TactileTap(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => LetterBookScreen(
                            letters: letters,
                            spaceId: spaceId,
                            startInWriteMode: true,
                          ),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                        color: palette.resolvedPrimaryButtonBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.edit_rounded,
                            size: 13,
                            color: ThemePalette.contrastTextOn(palette.resolvedPrimaryButtonBg),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Write',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: ThemePalette.contrastTextOn(palette.resolvedPrimaryButtonBg),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Letters List
        if (letters.isEmpty)
          LiquidGlassCard(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
            radius: 22,
            child: Column(
              children: [
                const Text('✉️', style: TextStyle(fontSize: 44)),
                const SizedBox(height: 12),
                Text(
                  'No sealed letters yet',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: palette.primaryText,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Write a quiet note, an open-when letter, or set a sealed-until date for your partner.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: palette.secondaryText,
                  ),
                ),
              ],
            ),
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            itemCount: letters.length,
            itemBuilder: (context, index) {
              final letter = letters[index];
              return RepaintBoundary(
                child: _buildEnvelopeCard(context, letter, isDark, palette, spaceId, letters, index),
              );
            },
          ),
      ],
    );
  }

  Widget _buildEnvelopeCard(
    BuildContext context,
    LetterItem letter,
    bool isDark,
    dynamic palette,
    String spaceId,
    List<LetterItem> allLetters,
    int index,
  ) {
    Color sealColor = palette.accentColor;
    if (letter.sealType == 'green') sealColor = isDark ? AppColors.sageLight : AppColors.sage;
    if (letter.sealType == 'terra') sealColor = AppColors.terra;
    if (letter.sealType == 'slate') sealColor = isDark ? const Color(0xFF94A3B8) : AppColors.slate;
    if (letter.sealType == 'rose') sealColor = isDark ? const Color(0xFFF472B6) : AppColors.rose;

    final badgeTextColor = sealColor;
    final timelockColor = isDark ? AppColors.gold : AppColors.goldDark;

    // Check sealed until date
    bool isSealed = false;
    if (letter.sealedUntilDate != null) {
      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      if (todayStr.compareTo(letter.sealedUntilDate!) < 0) {
        isSealed = true;
      }
    }

    final parsedDate = DateTime.tryParse(letter.writtenDate)?.toLocal();
    final dateLabel = parsedDate != null
        ? DateFormat('MMM d, yyyy').format(parsedDate)
        : letter.writtenDate.split('T').first;
    final snippet = (!isSealed || letter.isMine) ? letter.plainBody.trim().replaceAll('\n', ' ') : '';

    return LiquidGlassCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      radius: 22,
      onTap: () {
        if (isSealed && !letter.isMine) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Sealed until ${letter.sealedUntilDate} 🔒'),
            ),
          );
          return;
        }
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => LetterBookScreen(
              letters: allLetters,
              initialIndex: index,
              spaceId: spaceId,
            ),
          ),
        );
      },
      child: Row(
        children: [
          // Expressive Occasion Emblem (solid crisp color, no muddy wash)
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: sealColor,
            ),
            alignment: Alignment.center,
            child: Icon(
              isSealed ? Icons.lock_rounded : _emblemForCategory(letter.category),
              size: 21,
              color: ThemePalette.contrastTextOn(sealColor),
            ),
          ),
          const SizedBox(width: 14),

          // Content Preview
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: badgeTextColor.withValues(alpha: isDark ? 0.22 : 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          letter.category.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                            color: badgeTextColor,
                          ),
                        ),
                      ),
                    ),
                    if (isSealed) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: timelockColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'TIMELOCKED',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: timelockColor,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  letter.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: palette.primaryText,
                  ),
                ),
                if (snippet.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    snippet,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.secondaryText,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  'From ${letter.authorName} · $dateLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: palette.secondaryText.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),

          Icon(
            Icons.chevron_right_rounded,
            color: palette.secondaryText,
            size: 20,
          ),
        ],
      ),
    );
  }

  void _showReadLetterModal(BuildContext context, LetterItem letter, String spaceId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = ctx.read<ThemeProvider>().isDark;
        return Container(
          height: MediaQuery.of(ctx).size.height * 0.75,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF141722) : const Color(0xFFFFFFFF),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(
                color: isDark ? Colors.white.withValues(alpha: 0.20) : Colors.black.withValues(alpha: 0.08),
                width: 1.2,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    letter.category.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                      color: AppColors.terra,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, size: 20, color: isDark ? Colors.white70 : Colors.black54),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              Text(
                letter.title,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: isDark ? const Color(0xFFFBFBFC) : const Color(0xFF1C1D21),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Written by ${letter.authorName} · ${letter.writtenDate.split("T").first}',
                style: TextStyle(
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                  color: isDark ? const Color(0xFFA0A6B2) : const Color(0xFF6B7280),
                ),
              ),
              Divider(height: 24, color: isDark ? Colors.white12 : Colors.black12),
              Expanded(
                child: SingleChildScrollView(
                  child: Text(
                    letter.plainBody,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.6,
                      color: isDark ? const Color(0xFFE5E7EB) : const Color(0xFF2E3239),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showWriteLetterModal(BuildContext context, String spaceId, String? userId) {
    if (userId == null) return;
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    String category = 'For a quiet day';
    String sealType = 'green';
    DateTime? sealedUntil;

    final categories = [
      'For a quiet day',
      'Open on our anniversary',
      'When you need a reminder',
      'For when we fight',
      'Open when you miss me',
      'Just because',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = ctx.read<ThemeProvider>().isDark;
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
              child: Container(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF141722) : const Color(0xFFFFFFFF),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                  border: Border(
                    top: BorderSide(
                      color: isDark ? Colors.white.withValues(alpha: 0.20) : Colors.black.withValues(alpha: 0.08),
                      width: 1.2,
                    ),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Seal a Love Letter in Letterbox',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isDark ? const Color(0xFFFBFBFC) : const Color(0xFF1C1D21),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleCtrl,
                      style: TextStyle(color: isDark ? AppColors.darkInk : AppColors.lightInk),
                      decoration: InputDecoration(
                        labelText: 'Letter Title (e.g. When you miss home)',
                        labelStyle: TextStyle(color: isDark ? AppColors.darkSoft : AppColors.lightSoft),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      dropdownColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                      decoration: InputDecoration(
                        labelText: 'Envelope Prompt / Occasion',
                        labelStyle: TextStyle(color: isDark ? AppColors.darkSoft : AppColors.lightSoft),
                      ),
                      items: categories.map((c) => DropdownMenuItem(value: c, child: Text(c, style: TextStyle(fontSize: 12, color: isDark ? AppColors.darkInk : AppColors.lightInk)))).toList(),
                      onChanged: (val) {
                        if (val != null) setModalState(() => category = val);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: bodyCtrl,
                      maxLines: 4,
                      style: TextStyle(color: isDark ? AppColors.darkInk : AppColors.lightInk),
                      decoration: InputDecoration(
                        labelText: 'Your Letter',
                        labelStyle: TextStyle(color: isDark ? AppColors.darkSoft : AppColors.lightSoft),
                        hintText: 'Write whatever is in your heart...',
                        hintStyle: TextStyle(color: isDark ? AppColors.darkSoft : AppColors.lightSoft),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Seal color
                    Row(
                      children: [
                        Text(
                          'Seal: ',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.darkInk : AppColors.lightInk,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ...[
                          {'id': 'green', 'color': AppColors.sage},
                          {'id': 'terra', 'color': AppColors.terra},
                          {'id': 'slate', 'color': AppColors.slate},
                          {'id': 'rose', 'color': AppColors.rose},
                        ].map((s) {
                          final isSel = sealType == s['id'];
                          return GestureDetector(
                            onTap: () => setModalState(() => sealType = s['id'] as String),
                            child: Container(
                              margin: const EdgeInsets.only(right: 8),
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: s['color'] as Color,
                                border: isSel ? Border.all(color: Colors.white, width: 2) : null,
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.terra,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: () {
                          if (titleCtrl.text.trim().isNotEmpty && bodyCtrl.text.trim().isNotEmpty) {
                            final myNick = context.read<AuthProvider>().user?.nickname;
                            context.read<MemoriesProvider>().sendLetter(
                                  spaceId: spaceId,
                                  title: titleCtrl.text.trim(),
                                  body: bodyCtrl.text.trim(),
                                  sealType: sealType,
                                  category: category,
                                  author: AuthorIdentity.formatAuthorToken(
                                    userId: userId,
                                    userNickname: myNick,
                                  ),
                                ).catchError((e) {
                                  debugPrint('sendLetter error: $e');
                                });
                            Navigator.pop(ctx);
                          }
                        },
                        child: const Text('Seal in Letterbox ✉️', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
