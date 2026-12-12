import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../../../data/models/memory_item.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/memories_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../widgets/editorial_ui.dart';

/// Opens a real-time, permanently synced comments sheet for any Memory, Letter, or Journey Moment.
Future<void> showMemoryCommentsSheet({
  required BuildContext context,
  required String spaceId,
  required String targetId,
  required String targetTitle,
  required String targetType,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _CommentsSheetBody(
      spaceId: spaceId,
      targetId: targetId,
      targetTitle: targetTitle,
      targetType: targetType,
    ),
  );
}

class _CommentsSheetBody extends StatefulWidget {
  final String spaceId;
  final String targetId;
  final String targetTitle;
  final String targetType;

  const _CommentsSheetBody({
    required this.spaceId,
    required this.targetId,
    required this.targetTitle,
    required this.targetType,
  });

  @override
  State<_CommentsSheetBody> createState() => _CommentsSheetBodyState();
}

class _CommentsSheetBodyState extends State<_CommentsSheetBody> {
  final TextEditingController _ctrl = TextEditingController();
  bool _isSending = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _isSending) return;
    final auth = context.read<AuthProvider>();
    final user = auth.user;
    if (user == null) return;

    setState(() => _isSending = true);
    _ctrl.clear();
    try {
      await context.read<MemoriesProvider>().addComment(
            spaceId: widget.spaceId,
            targetId: widget.targetId,
            targetTitle: widget.targetTitle,
            targetType: widget.targetType,
            text: text,
            authorId: user.id,
            authorName: user.nickname,
          );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProv = context.watch<ThemeProvider>();
    final isDark = themeProv.isDark;
    final palette = themeProv.currentPalette;
    final memoriesProv = context.watch<MemoriesProvider>();
    final comments = memoriesProv.commentsFor(widget.targetId);
    final myUid = context.read<AuthProvider>().user?.id;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(18, 12, 18, 14 + bottomInset),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.72,
      ),
      decoration: BoxDecoration(
        color: palette.flatSurfaceColor(isDark),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: palette.crispBorderColor(isDark), width: 1.0),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: palette.mutedTrackColor(isDark),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.chat_bubble_outline_rounded, size: 18, color: palette.accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Comments · ${widget.targetTitle.isNotEmpty ? widget.targetTitle : "Memory"}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: palette.primaryText,
                  ),
                ),
              ),
              Text(
                '${comments.length}',
                style: TextStyle(fontSize: 12, color: palette.secondaryText, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Flexible(
            child: comments.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Text(
                      'No comments yet. Leave a sweet note for your partner!',
                      style: TextStyle(fontSize: 13, color: palette.secondaryText),
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: comments.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final c = comments[i];
                      final isMine = myUid != null && c.authorId == myUid;
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: isMine
                              ? palette.accentColor.withValues(alpha: isDark ? 0.14 : 0.08)
                              : palette.subtleFillColor(isDark),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: palette.crispBorderColor(isDark)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  isMine ? 'You' : c.authorName,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: isMine ? palette.accentColor : palette.iconColor,
                                  ),
                                ),
                                Text(
                                  c.createdAt.split('T').first,
                                  style: TextStyle(fontSize: 10, color: palette.secondaryText),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              c.text,
                              style: TextStyle(fontSize: 13.5, color: palette.primaryText, height: 1.35),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  style: TextStyle(fontSize: 14, color: palette.primaryText),
                  decoration: InputDecoration(
                    hintText: 'Write a comment...',
                    hintStyle: TextStyle(fontSize: 13, color: palette.secondaryText),
                    filled: true,
                    fillColor: palette.subtleFillColor(isDark),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: palette.crispBorderColor(isDark)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: palette.crispBorderColor(isDark)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: palette.accentColor, width: 1.3),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _send,
                style: IconButton.styleFrom(
                  backgroundColor: palette.accentColor,
                  foregroundColor: palette.onAccentText,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: _isSending
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: palette.onAccentText),
                      )
                    : const Icon(Icons.send_rounded, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Opens a full-screen live-themed page to edit a memory's title, caption, and (for videos) custom cover image.
Future<void> showEditMemorySheet({
  required BuildContext context,
  required String spaceId,
  required MemoryItem memory,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => _EditMemorySheetBody(spaceId: spaceId, memory: memory),
    ),
  );
}

class _EditMemorySheetBody extends StatefulWidget {
  final String spaceId;
  final MemoryItem memory;

  const _EditMemorySheetBody({required this.spaceId, required this.memory});

  @override
  State<_EditMemorySheetBody> createState() => _EditMemorySheetBodyState();
}

class _EditMemorySheetBodyState extends State<_EditMemorySheetBody> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _captionCtrl;
  File? _newCoverFile;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.memory.title);
    _captionCtrl = TextEditingController(text: widget.memory.caption);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _captionCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickCover() async {
    try {
      final XFile? file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1280,
        imageQuality: 88,
      );
      if (file != null && mounted) {
        setState(() => _newCoverFile = File(file.path));
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final memProv = context.read<MemoriesProvider>();
      final ok = await memProv.updateMemory(
            spaceId: widget.spaceId,
            memoryId: widget.memory.id,
            title: _titleCtrl.text.trim(),
            caption: _captionCtrl.text.trim(),
            newCoverFile: _newCoverFile,
          );
      if (mounted) {
        if (ok) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Memory updated ✨'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else {
          final reason = memProv.uploadError;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                reason != null && reason.isNotEmpty
                    ? 'Could not update memory: $reason'
                    : 'Could not update memory.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProv = context.watch<ThemeProvider>();
    final isDark = themeProv.isDark;
    final palette = themeProv.currentPalette;

    return Scaffold(
      backgroundColor: palette.canvasBackground,
      body: SharedLivingThemeBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.flatSurfaceColor(isDark),
                          border: Border.all(color: palette.crispBorderColor(isDark)),
                        ),
                        child: Icon(Icons.arrow_back_ios_new_rounded, size: 17, color: palette.primaryText),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Edit Memory',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: palette.primaryText,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  child: EditorialCard(
                    padding: const EdgeInsets.all(18),
                    radius: 22,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
            TextField(
              controller: _titleCtrl,
              style: TextStyle(color: palette.primaryText),
              decoration: InputDecoration(
                labelText: 'Title',
                labelStyle: TextStyle(color: palette.secondaryText),
                filled: true,
                fillColor: palette.subtleFillColor(isDark),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _captionCtrl,
              maxLines: 3,
              style: TextStyle(color: palette.primaryText),
              decoration: InputDecoration(
                labelText: 'Caption',
                labelStyle: TextStyle(color: palette.secondaryText),
                filled: true,
                fillColor: palette.subtleFillColor(isDark),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            if (widget.memory.mediaType == 'video' || widget.memory.mediaType == 'audio') ...[
              const SizedBox(height: 12),
              GestureDetector(
                onTap: _pickCover,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.subtleFillColor(isDark),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: palette.crispBorderColor(isDark)),
                  ),
                  child: Row(
                    children: [
                      if (_newCoverFile != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(_newCoverFile!, width: 42, height: 42, fit: BoxFit.cover),
                        )
                      else
                        Icon(Icons.image_outlined, color: palette.accentColor, size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _newCoverFile != null
                              ? 'New Cover Image Selected ✨'
                              : (widget.memory.mediaType == 'audio'
                                  ? 'Change Audio Cover Image'
                                  : 'Change Video Cover Thumbnail'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: palette.primaryText,
                          ),
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: palette.secondaryText),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: palette.accentColor,
                  foregroundColor: palette.onAccentText,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: _isSaving
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: palette.onAccentText),
                      )
                    : const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Confirms and permanently deletes a memory created by the current user.
Future<bool> confirmAndDeleteMemory({
  required BuildContext context,
  required String spaceId,
  required MemoryItem memory,
}) async {
  final isDark = context.read<ThemeProvider>().isDark;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      title: Text(
        'Delete Memory?',
        style: TextStyle(
          color: isDark ? AppColors.darkInk : AppColors.lightInk,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Text(
        'This will permanently remove "${memory.title}" from your shared library.',
        style: TextStyle(color: isDark ? AppColors.darkSoft : AppColors.lightSoft),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: AppColors.terra),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;
  HapticFeedback.mediumImpact();
  final ok = await context.read<MemoriesProvider>().deleteMemory(spaceId, memory.id);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Only the creator can delete this memory or server failed.')),
    );
  }
  return ok;
}
