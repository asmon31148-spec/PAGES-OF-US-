import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/stage_provider.dart';

class StagePinnedCorkboard extends StatefulWidget {
  const StagePinnedCorkboard({super.key});

  @override
  State<StagePinnedCorkboard> createState() => _StagePinnedCorkboardState();
}

class _StagePinnedCorkboardState extends State<StagePinnedCorkboard> {
  final TextEditingController _noteController = TextEditingController();
  bool _isEditing = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProv = context.watch<ThemeProvider>();
    final isDark = themeProv.isDark;
    final palette = themeProv.currentPalette;
    final authProvider = context.watch<AuthProvider>();
    final stageProvider = context.watch<StageProvider>();
    final user = authProvider.user;
    final partner = authProvider.partner;
    final space = authProvider.space;

    final myNoteObj = user != null ? stageProvider.pinnedNotes[user.id] : null;
    final myNote = myNoteObj?.text;
    final otherNotes = stageProvider.pinnedNotes.entries.where((e) => e.key != user?.id);
    final partnerEntry = otherNotes.isNotEmpty ? otherNotes.first : null;
    final partnerNoteObj = (partner != null && stageProvider.pinnedNotes.containsKey(partner.id))
        ? stageProvider.pinnedNotes[partner.id]
        : partnerEntry?.value;
    final partnerNote = partnerNoteObj?.text;
    final partnerDisplayName = partner?.nickname ??
        (partnerEntry?.value.authorNickname.isNotEmpty == true
            ? partnerEntry!.value.authorNickname
            : 'Partner');

    return Container(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(
        color: Colors.transparent,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('📌 ', style: TextStyle(fontSize: 14)),
                  Text(
                    'Pinned For Today',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkInk : AppColors.lightInk,
                    ),
                  ),
                ],
              ),
              if (!_isEditing)
                GestureDetector(
                  onTap: () {
                    _noteController.text = myNote ?? '';
                    setState(() => _isEditing = true);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Write Note ✎',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          if (_isEditing) ...[
            TextField(
              controller: _noteController,
              maxLines: 3,
              style: TextStyle(
                fontSize: 13,
                color: isDark ? AppColors.darkInk : AppColors.lightInk,
              ),
              decoration: InputDecoration(
                hintText: 'Leave a sweet little love note for $partnerDisplayName...',
                hintStyle: TextStyle(
                  fontSize: 12,
                  color: isDark ? AppColors.darkSoft : AppColors.lightSoft,
                ),
                filled: true,
                fillColor: isDark ? AppColors.darkCard : AppColors.lightCard,
                contentPadding: const EdgeInsets.all(12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => setState(() => _isEditing = false),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? AppColors.darkSoft : AppColors.lightSoft,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () async {
                    HapticFeedback.lightImpact();
                    if (space != null && user != null) {
                      await stageProvider.savePinnedNote(
                        space.id,
                        user.id,
                        user.nickname,
                        _noteController.text.trim(),
                      );
                    }
                    setState(() => _isEditing = false);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.sage,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Pin Note', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ] else ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Partner note first (most prominent), or Your note
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    if (myNote?.isNotEmpty == true) {
                      _showFullNoteModal(
                        context: context,
                        title: 'From You',
                        emoji: '✍️',
                        noteText: myNote,
                        isMine: true,
                        isDark: isDark,
                        partnerDisplayName: partnerDisplayName,
                      );
                    } else {
                      _noteController.text = '';
                      setState(() => _isEditing = true);
                    }
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: palette.flatSurfaceColor(isDark),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: palette.crispBorderColor(isDark),
                        width: 1.0,
                      ),
                      boxShadow: isDark
                          ? null
                          : [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.035),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.edit_note_rounded, size: 16, color: palette.accentColor),
                                const SizedBox(width: 6),
                                Text(
                                  'From You',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.2,
                                    color: palette.accentColor,
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (myNote?.isNotEmpty == true) ...[
                                  Icon(
                                    Icons.open_in_full_rounded,
                                    size: 12,
                                    color: palette.secondaryText,
                                  ),
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    onTap: () async {
                                      HapticFeedback.lightImpact();
                                      if (space != null && user != null) {
                                        await stageProvider.savePinnedNote(space.id, user.id, user.nickname, '');
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: palette.subtleFillColor(isDark),
                                      ),
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 14,
                                        color: palette.secondaryText,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          myNote?.isNotEmpty == true
                              ? myNote!
                              : 'Tap write note to leave a whisper...',
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.45,
                            fontStyle: myNote?.isNotEmpty == true
                                ? FontStyle.normal
                                : FontStyle.italic,
                            color: myNote?.isNotEmpty == true
                                ? palette.primaryText
                                : palette.secondaryText,
                          ),
                          maxLines: 6,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (myNote?.isNotEmpty == true && (myNoteObj?.updatedAt.isNotEmpty ?? false)) ...[
                          const SizedBox(height: 8),
                          Builder(
                            builder: (_) {
                              final dt = DateTime.tryParse(myNoteObj!.updatedAt)?.toLocal();
                              if (dt == null) return const SizedBox.shrink();
                              return Text(
                                'Pinned ${DateFormat('MMM d, h:mm a').format(dt)}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: palette.secondaryText,
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Partner note
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    _showFullNoteModal(
                      context: context,
                      title: 'From $partnerDisplayName',
                      emoji: '💌',
                      noteText: partnerNote,
                      isMine: false,
                      isDark: isDark,
                      partnerDisplayName: partnerDisplayName,
                    );
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: palette.flatSurfaceColor(isDark),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: palette.accentColor.withValues(alpha: isDark ? 0.35 : 0.25),
                        width: 1.0,
                      ),
                      boxShadow: isDark
                          ? null
                          : [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.035),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.favorite_outline_rounded, size: 15, color: palette.accentColor),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'From $partnerDisplayName',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                  color: palette.accentColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (partnerNote?.isNotEmpty == true)
                              Icon(
                                Icons.open_in_full_rounded,
                                size: 12,
                                color: palette.secondaryText,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          partnerNote?.isNotEmpty == true
                              ? partnerNote!
                              : 'Waiting for a sweet note from $partnerDisplayName... 🍃',
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.45,
                            fontStyle: partnerNote?.isNotEmpty == true
                                ? FontStyle.normal
                                : FontStyle.italic,
                            color: partnerNote?.isNotEmpty == true
                                ? palette.primaryText
                                : palette.secondaryText,
                          ),
                          maxLines: 6,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (partnerNote?.isNotEmpty == true && (partnerNoteObj?.updatedAt.isNotEmpty ?? false)) ...[
                          const SizedBox(height: 8),
                          Builder(
                            builder: (_) {
                              final dt = DateTime.tryParse(partnerNoteObj!.updatedAt)?.toLocal();
                              if (dt == null) return const SizedBox.shrink();
                              return Text(
                                'Pinned ${DateFormat('MMM d, h:mm a').format(dt)}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: palette.secondaryText,
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _showFullNoteModal({
    required BuildContext context,
    required String title,
    required String emoji,
    required String? noteText,
    required bool isMine,
    required bool isDark,
    required String partnerDisplayName,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.75,
              ),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF13151B).withValues(alpha: 0.96)
                    : Colors.white.withValues(alpha: 0.96),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(
                  top: BorderSide(
                    color: isDark ? Colors.white.withOpacity(0.25) : Colors.black.withOpacity(0.1),
                    width: 1.2,
                  ),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Text(emoji, style: const TextStyle(fontSize: 22)),
                          const SizedBox(width: 8),
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: isMine
                                  ? (isDark ? AppColors.sageLight : AppColors.sage)
                                  : AppColors.terra,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: Icon(
                          Icons.close_rounded,
                          color: isDark ? AppColors.darkSoft : AppColors.lightSoft,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: isMine
                              ? (isDark ? const Color(0xFF1B2620) : AppColors.sage.withOpacity(0.10))
                              : (isDark ? const Color(0xFF261D1A) : AppColors.terra.withOpacity(0.10)),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isMine
                                ? (isDark ? AppColors.sage.withOpacity(0.35) : AppColors.sage.withOpacity(0.25))
                                : (isDark ? AppColors.terra.withOpacity(0.35) : AppColors.terra.withOpacity(0.25)),
                          ),
                        ),
                        child: SelectableText(
                          noteText?.isNotEmpty == true
                              ? noteText!
                              : (isMine
                                  ? 'No note pinned yet. Tap edit below to write one!'
                                  : 'Waiting for a sweet note from $partnerDisplayName... 🍃'),
                          style: TextStyle(
                            fontSize: 15.5,
                            height: 1.6,
                            letterSpacing: 0.2,
                            fontStyle: noteText?.isNotEmpty == true ? FontStyle.normal : FontStyle.italic,
                            color: noteText?.isNotEmpty == true
                                ? (isDark ? AppColors.darkInk : AppColors.lightInk)
                                : (isDark ? AppColors.darkSoft : AppColors.lightSoft),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (isMine)
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(ctx);
                              _noteController.text = noteText ?? '';
                              setState(() => _isEditing = true);
                            },
                            icon: const Icon(Icons.edit_note_rounded, size: 20),
                            label: const Text('Edit Note ✎', style: TextStyle(fontWeight: FontWeight.bold)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.sage,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(46),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: isDark ? AppColors.darkInk : AppColors.lightInk,
                              minimumSize: const Size.fromHeight(46),
                              side: BorderSide(
                                color: isDark ? Colors.white.withOpacity(0.2) : Colors.black.withOpacity(0.15),
                              ),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            child: const Text('Close'),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
        );
      },
    );
  }
}
