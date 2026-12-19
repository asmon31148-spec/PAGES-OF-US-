import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/media_upload_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/rich_letter_document.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/memories_provider.dart';
import '../../../data/models/letter_item.dart';
import '../../../widgets/sanctuary_voice_player.dart';
import '../widgets/memory_actions_sheets.dart';

enum _BookPaperTint { ivory, sepia, midnight }

class LetterBookScreen extends StatefulWidget {
  final List<LetterItem> letters;
  final int initialIndex;
  final String spaceId;
  final bool startInWriteMode;

  const LetterBookScreen({
    super.key,
    required this.letters,
    this.initialIndex = 0,
    required this.spaceId,
    this.startInWriteMode = false,
  });

  @override
  State<LetterBookScreen> createState() => _LetterBookScreenState();
}

class _LetterBookScreenState extends State<LetterBookScreen> {
  late PageController _pageController;
  late int _currentIndex;

  // Reader preferences
  double _fontSize = 16.0;
  _BookPaperTint _paperTint = _BookPaperTint.ivory;

  // On-screen Compose / Edit state
  bool _isWriting = false;
  String? _editingLetterId;
  final TextEditingController _titleCtrl = TextEditingController();
  final WysiwygLetterController _bodyCtrl = WysiwygLetterController();
  String _selectedSeal = 'terra';
  String _selectedCategory = 'Sweet Note';
  DateTime? _sealedUntilDate;
  bool _isSaving = false;
  bool _isUploadingImage = false;
  String _fontFamily = 'Georgia';
  TextAlign _textAlign = TextAlign.left;
  String _imageBoxStyle = 'rounded'; // 'rounded' | 'polaroid' | 'full'
  List<RichLetterImage> _letterImages = [];
  bool _readerZoomActive = false;

  static const _fontOptions = <Map<String, String>>[
    {'label': 'Serif', 'family': 'Georgia'},
    {'label': 'Sans', 'family': 'sans-serif'},
    {'label': 'Mono', 'family': 'monospace'},
    {'label': 'Script', 'family': 'cursive'},
  ];

  static const _prefFontSize = 'letter_book_font_size';
  static const _prefPaperTintDark = 'letter_book_paper_tint_dark';
  static const _prefPaperTintLight = 'letter_book_paper_tint_light';
  static const _prefDraftTitle = 'letter_book_draft_title';
  static const _prefDraftBody = 'letter_book_draft_body';

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.letters.isNotEmpty ? widget.letters.length - 1 : 0);
    _pageController = PageController(initialPage: _currentIndex);
    _isWriting = widget.startInWriteMode;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final isDark = context.read<ThemeProvider>().isDark;
        setState(() {
          _paperTint = isDark ? _BookPaperTint.midnight : _BookPaperTint.ivory;
        });
        _loadReaderPrefs();
      }
    });
    _titleCtrl.addListener(_saveDraftQuietly);
    _bodyCtrl.addListener(_saveDraftQuietly);
  }

  Future<void> _loadReaderPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isDark = mounted ? context.read<ThemeProvider>().isDark : false;
      final savedSize = prefs.getDouble(_prefFontSize);
      final tintKey = isDark ? _prefPaperTintDark : _prefPaperTintLight;
      final savedTintIdx = prefs.getInt(tintKey);
      final draftTitle = prefs.getString(_prefDraftTitle) ?? '';
      final draftBody = prefs.getString(_prefDraftBody) ?? '';

      if (!mounted) return;
      setState(() {
        if (savedSize != null) _fontSize = savedSize.clamp(13.0, 22.0);
        if (savedTintIdx != null && savedTintIdx >= 0 && savedTintIdx < _BookPaperTint.values.length) {
          _paperTint = _BookPaperTint.values[savedTintIdx];
        } else {
          _paperTint = isDark ? _BookPaperTint.midnight : _BookPaperTint.ivory;
        }
        if (_isWriting && _editingLetterId == null && (draftTitle.isNotEmpty || draftBody.isNotEmpty)) {
          _titleCtrl.text = draftTitle;
          _applyDocumentToEditor(RichLetterDocument.parse(draftBody));
        }
      });
    } catch (_) {}
  }

  RichLetterDocument _currentDocument() {
    return RichLetterDocument(
      text: _bodyCtrl.text,
      spans: _bodyCtrl.exportSpans(),
      align: RichLetterDocument.alignToString(_textAlign),
      fontFamily: _fontFamily,
      fontSize: _fontSize,
      images: List<RichLetterImage>.from(_letterImages),
    );
  }

  void _applyDocumentToEditor(RichLetterDocument doc) {
    _bodyCtrl.loadFromDocument(doc);
    _textAlign = doc.textAlign;
    _fontFamily = doc.fontFamily;
    _fontSize = doc.fontSize;
    _letterImages = List<RichLetterImage>.from(doc.images);
  }

  Future<void> _saveDraftQuietly() async {
    if (!_isWriting || _editingLetterId != null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefDraftTitle, _titleCtrl.text);
      await prefs.setString(_prefDraftBody, _currentDocument().encode());
    } catch (_) {}
  }

  Future<void> _clearDraft() async {
    _letterImages = [];
    _textAlign = TextAlign.left;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefDraftTitle);
      await prefs.remove(_prefDraftBody);
    } catch (_) {}
  }

  Future<void> _setFontSize(double next) async {
    final clamped = next.clamp(13.0, 22.0);
    setState(() {
      _fontSize = clamped;
      _readerZoomActive = true;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_prefFontSize, clamped);
    } catch (_) {}
  }

  void _showReaderOptionsSheet({
    required List<LetterItem> letters,
    required Color paperBg,
    required Color textColor,
    required Color subtextColor,
    required bool isPaperDark,
    required Color accent,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
          decoration: BoxDecoration(
            color: paperBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(
                color: isPaperDark ? Colors.white.withValues(alpha: 0.14) : Colors.black.withValues(alpha: 0.10),
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: subtextColor.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Text Size',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: textColor),
                    ),
                    Row(
                      children: [
                        OutlinedButton(
                          onPressed: () {
                            _setFontSize(_fontSize - 1);
                            setSheetState(() {});
                          },
                          child: Text('A-', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            '${_fontSize.toInt()}',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: accent),
                          ),
                        ),
                        OutlinedButton(
                          onPressed: () {
                            _setFontSize(_fontSize + 1);
                            setSheetState(() {});
                          },
                          child: Text('A+', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Paper Mood',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: textColor),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final entry in [
                      (_BookPaperTint.ivory, 'Ivory', const Color(0xFFFAF6EE), const Color(0xFF1F1B18)),
                      (_BookPaperTint.sepia, 'Sepia', const Color(0xFFF4EAD5), const Color(0xFF2C2118)),
                      (_BookPaperTint.midnight, 'Midnight', const Color(0xFF141822), const Color(0xFFF2EFE9)),
                    ])
                      Expanded(
                        child: GestureDetector(
                          onTap: () async {
                            HapticFeedback.selectionClick();
                            setState(() => _paperTint = entry.$1);
                            setSheetState(() {});
                            try {
                              final prefs = await SharedPreferences.getInstance();
                              final isDark = context.read<ThemeProvider>().isDark;
                              await prefs.setInt(
                                isDark ? _prefPaperTintDark : _prefPaperTintLight,
                                entry.$1.index,
                              );
                            } catch (_) {}
                          },
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: entry.$3,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _paperTint == entry.$1 ? accent : subtextColor.withValues(alpha: 0.3),
                                width: _paperTint == entry.$1 ? 2.0 : 1.0,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              entry.$2,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: entry.$4),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (letters.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showTableOfContents(letters, paperBg, textColor, subtextColor);
                      },
                      icon: Icon(Icons.menu_book_rounded, size: 17, color: accent),
                      label: Text('Table of Contents (${letters.length})', style: TextStyle(color: textColor)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Color _getSealColor(String sealType) {
    switch (sealType.toLowerCase()) {
      case 'terra':
        return AppColors.terra;
      case 'slate':
        return AppColors.slate;
      case 'rose':
        return AppColors.rose;
      case 'green':
      default:
        return AppColors.sage;
    }
  }

  bool _isLetterLocked(LetterItem letter) {
    if (letter.sealedUntilDate == null) return false;
    final todayStr = DateTime.now().toIso8601String().split('T').first;
    return todayStr.compareTo(letter.sealedUntilDate!) < 0;
  }

  String _toRoman(int n) {
    if (n <= 0) return 'I';
    const vals = [100, 90, 50, 40, 10, 9, 5, 4, 1];
    const syms = ['C', 'XC', 'L', 'XL', 'X', 'IX', 'V', 'IV', 'I'];
    var rem = n;
    final buf = StringBuffer();
    for (int i = 0; i < vals.length; i++) {
      while (rem >= vals[i]) {
        buf.write(syms[i]);
        rem -= vals[i];
      }
    }
    return buf.toString();
  }

  void _enterWriteNewMode() async {
    HapticFeedback.lightImpact();
    String draftTitle = '';
    String draftBody = '';
    try {
      final prefs = await SharedPreferences.getInstance();
      draftTitle = prefs.getString(_prefDraftTitle) ?? '';
      draftBody = prefs.getString(_prefDraftBody) ?? '';
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _editingLetterId = null;
      _titleCtrl.text = draftTitle;
      if (draftBody.isNotEmpty) {
        _applyDocumentToEditor(RichLetterDocument.parse(draftBody));
      } else {
        _applyDocumentToEditor(RichLetterDocument.empty());
      }
      _selectedSeal = 'terra';
      _selectedCategory = 'Sweet Note';
      _sealedUntilDate = null;
      _isWriting = true;
    });
  }

  void _enterEditMode(LetterItem letter) {
    HapticFeedback.lightImpact();
    setState(() {
      _editingLetterId = letter.id;
      _titleCtrl.text = letter.title;
      _applyDocumentToEditor(letter.richDocument);
      _selectedSeal = letter.sealType;
      _selectedCategory = letter.category.isNotEmpty ? letter.category : 'Sweet Note';
      _sealedUntilDate = letter.sealedUntilDate != null ? DateTime.tryParse(letter.sealedUntilDate!) : null;
      _isWriting = true;
    });
  }

  Future<void> _insertLetterImage() async {
    if (_isUploadingImage) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1440,
        imageQuality: 88,
      );
      if (picked == null || !mounted) return;
      setState(() => _isUploadingImage = true);
      final res = await MediaUploadService.uploadFile(
        File(picked.path),
        folder: 'letter_images',
      );
      if (!mounted) return;
      setState(() {
        _letterImages.add(
          RichLetterImage(url: res.url, style: _imageBoxStyle),
        );
      });
      await _saveDraftQuietly();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not upload image: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  Future<void> _saveLetter() async {
    final title = _titleCtrl.text.trim();
    final doc = _currentDocument();
    if (title.isEmpty || (doc.text.trim().isEmpty && doc.images.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please write both a title and your letter first ✍️'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final body = doc.encode();

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    final auth = context.read<AuthProvider>();
    final mem = context.read<MemoriesProvider>();
    final spaceId = widget.spaceId.isNotEmpty ? widget.spaceId : (auth.effectiveSpaceId ?? '');
    final userId = auth.user?.id ?? 'me';
    final sealDateStr = _sealedUntilDate?.toIso8601String().split('T').first;
    final wasEditing = _editingLetterId != null;

    try {
      if (wasEditing) {
        await mem.updateLetter(
          spaceId: spaceId,
          letterId: _editingLetterId!,
          title: title,
          body: body,
          sealType: _selectedSeal,
          category: _selectedCategory,
          sealedUntilDate: sealDateStr,
        );
      } else {
        await mem.sendLetter(
          spaceId: spaceId,
          title: title,
          body: body,
          sealType: _selectedSeal,
          category: _selectedCategory,
          sealedUntilDate: sealDateStr,
          author: userId,
        );
        await _clearDraft();
        _currentIndex = 0;
        if (_pageController.hasClients) {
          _pageController.jumpToPage(0);
        }
      }

      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _isWriting = false;
        _editingLetterId = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(wasEditing ? 'Chapter updated ✦' : 'Sealed & added to your book 💌'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved locally, but cloud sync failed: $e'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _showTableOfContents(List<LetterItem> letters, Color paperBg, Color textColor, Color subtextColor) {
    showModalBottomSheet(
      context: context,
      backgroundColor: paperBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: subtextColor.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Table of Contents',
                    style: TextStyle(
                      fontFamily: 'Georgia',
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  Text(
                    '${letters.length} Chapters',
                    style: TextStyle(fontSize: 12, color: subtextColor),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: letters.length,
                separatorBuilder: (_, __) => Divider(color: subtextColor.withOpacity(0.12), height: 1),
                itemBuilder: (_, idx) {
                  final l = letters[idx];
                  final selected = idx == _currentIndex;
                  return ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 14,
                      backgroundColor: _getSealColor(l.sealType).withOpacity(0.18),
                      child: Text(
                        _toRoman(idx + 1),
                        style: TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: _getSealColor(l.sealType),
                        ),
                      ),
                    ),
                    title: Text(
                      l.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                        color: selected ? AppColors.terra : textColor,
                      ),
                    ),
                    subtitle: Text(
                      '${l.authorName} · ${l.writtenDate.split('T').first}',
                      style: TextStyle(fontSize: 11, color: subtextColor),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      setState(() {
                        _isWriting = false;
                        _currentIndex = idx;
                      });
                      _pageController.animateToPage(
                        idx,
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProv = context.watch<ThemeProvider>();
    final isDark = themeProv.isDark;
    final palette = themeProv.currentPalette;
    final memLetters = context.watch<MemoriesProvider>().letters;
    final letters = memLetters.isNotEmpty ? memLetters : widget.letters;
    final safeIdx = letters.isNotEmpty ? _currentIndex.clamp(0, letters.length - 1) : 0;

    final Color paperBg;
    final Color textColor;
    final Color subtextColor;
    final bool isPaperDark;
    if (_paperTint == _BookPaperTint.sepia) {
      paperBg = const Color(0xFFF4EAD5);
      textColor = const Color(0xFF2C2118);
      subtextColor = const Color(0xFF6E5C48);
      isPaperDark = false;
    } else {
      // Match the active live theme's canvas, palette, and dark/light mode!
      paperBg = palette.canvasBackground;
      textColor = palette.primaryText;
      subtextColor = palette.secondaryText;
      isPaperDark = isDark;
    }

    final currentLetter = (!_isWriting && letters.isNotEmpty) ? letters[safeIdx] : null;
    final canEditCurrent = currentLetter != null &&
        currentLetter.isMine &&
        !(_isLetterLocked(currentLetter) && !currentLetter.isMine);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isPaperDark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: paperBg,
        systemNavigationBarIconBrightness: isPaperDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: paperBg,
        body: Builder(
          builder: (context) {
            final bookContent = SafeArea(
              child: Column(
                children: [
                // 1. Top Novel Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          if (_isWriting && letters.isNotEmpty && !widget.startInWriteMode) {
                            setState(() {
                              _isWriting = false;
                              _editingLetterId = null;
                            });
                          } else {
                            Navigator.pop(context);
                          }
                        },
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isPaperDark ? Colors.white.withOpacity(0.10) : Colors.black.withOpacity(0.06),
                          ),
                          child: Icon(
                            _isWriting ? Icons.close_rounded : Icons.arrow_back_ios_new_rounded,
                            size: 16,
                            color: isPaperDark ? Colors.white : const Color(0xFF1C1D21),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _isWriting
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    _editingLetterId != null ? 'Edit letter' : 'New letter',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Georgia',
                                      fontStyle: FontStyle.italic,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: isPaperDark ? Colors.white : const Color(0xFF4B3832),
                                    ),
                                  ),
                                  Text(
                                    'saved as you write · ${_bodyCtrl.text.trim().isEmpty ? 0 : _bodyCtrl.text.trim().split(RegExp(r'\s+')).length} words',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Georgia',
                                      fontStyle: FontStyle.italic,
                                      fontSize: 11,
                                      color: subtextColor.withValues(alpha: 0.78),
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'OUR STORYBOOK',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.1,
                                      color: palette.accentColor,
                                    ),
                                  ),
                                  Text(
                                    letters.isEmpty ? 'Empty volume' : 'Chapter ${safeIdx + 1} of ${letters.length}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: subtextColor,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                      if (!_isWriting) ...[
                        IconButton(
                          tooltip: 'Reader Settings & Chapters',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _showReaderOptionsSheet(
                            letters: letters,
                            paperBg: paperBg,
                            textColor: textColor,
                            subtextColor: subtextColor,
                            isPaperDark: isPaperDark,
                            accent: palette.accentColor,
                          ),
                          icon: Text(
                            'Aa',
                            style: TextStyle(
                              fontFamily: 'Georgia',
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: textColor.withValues(alpha: 0.9),
                            ),
                          ),
                        ),
                        if (canEditCurrent)
                          IconButton(
                            tooltip: 'Edit Letter',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _enterEditMode(currentLetter),
                            icon: Icon(Icons.edit_outlined, size: 18, color: palette.accentColor),
                          ),
                        IconButton(
                          tooltip: 'Write New Letter',
                          visualDensity: VisualDensity.compact,
                          onPressed: _enterWriteNewMode,
                          icon: Icon(Icons.post_add_rounded, size: 20, color: palette.accentColor),
                        ),
                      ] else ...[
                        GestureDetector(
                          onTap: _isSaving ? null : _saveLetter,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                            decoration: BoxDecoration(
                              color: isPaperDark
                                  ? palette.accentColor.withValues(alpha: 0.85)
                                  : const Color(0xFFF3CDD6),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: _isSaving
                                ? SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: isPaperDark ? palette.onAccentText : const Color(0xFF7B3E52),
                                    ),
                                  )
                                : Text(
                                    _editingLetterId != null ? 'Save' : 'Seal',
                                    style: TextStyle(
                                      fontFamily: 'Georgia',
                                      fontStyle: FontStyle.italic,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: isPaperDark ? palette.onAccentText : const Color(0xFFFFFFFF),
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // 2. Main Book Body (Write/Edit Mode OR Novel PageView)
                Expanded(
                  child: _isWriting
                      ? _buildOnScreenEditor(
                          paperBg: paperBg,
                          textColor: textColor,
                          subtextColor: subtextColor,
                          isPaperDark: isPaperDark,
                        )
                      : (letters.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text('📖', style: TextStyle(fontSize: 44)),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Your storybook has no chapters yet',
                                    style: TextStyle(
                                      fontFamily: 'Georgia',
                                      color: isDark ? Colors.white70 : const Color(0xFF52525B),
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  ElevatedButton.icon(
                                    onPressed: _enterWriteNewMode,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: palette.accentColor,
                                      foregroundColor: palette.onAccentText,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                    ),
                                    icon: const Icon(Icons.edit_rounded, size: 16),
                                    label: const Text('Write First Chapter'),
                                  ),
                                ],
                              ),
                            )
                          : Builder(
                              builder: (context) {
                                final letter = letters[safeIdx];
                                final isLocked = _isLetterLocked(letter) && !letter.isMine;
                                if (isLocked) {
                                  return _buildLockedLetterPage(
                                    letter: letter,
                                    chapterNum: safeIdx + 1,
                                    isPaperDark: isPaperDark,
                                    paperBg: paperBg,
                                    textColor: textColor,
                                    subtextColor: subtextColor,
                                  );
                                }
                                return _buildOpenLetterPage(
                                  letter: letter,
                                  chapterNum: safeIdx + 1,
                                  totalChapters: letters.length,
                                  letters: letters,
                                  isPaperDark: isPaperDark,
                                  paperBg: paperBg,
                                  textColor: textColor,
                                  subtextColor: subtextColor,
                                  accentColor: palette.accentColor,
                                );
                              },
                            )),
                ),

                // 3. Bottom Chapter Navigation Bar (Reader Mode)
                if (!_isWriting && letters.length > 1)
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                    decoration: BoxDecoration(
                      color: paperBg,
                      border: Border(
                        top: BorderSide(
                          color: isPaperDark
                              ? Colors.white.withValues(alpha: 0.10)
                              : Colors.black.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton.icon(
                          onPressed: safeIdx > 0
                              ? () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _currentIndex = safeIdx - 1);
                                }
                              : null,
                          icon: Icon(
                            Icons.chevron_left_rounded,
                            size: 20,
                            color: safeIdx > 0 ? textColor : subtextColor.withValues(alpha: 0.4),
                          ),
                          label: Text(
                            'Previous',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: safeIdx > 0 ? textColor : subtextColor.withValues(alpha: 0.4),
                            ),
                          ),
                        ),
                        Text(
                          '${safeIdx + 1} / ${letters.length}',
                          style: TextStyle(
                            fontFamily: 'Georgia',
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: palette.accentColor,
                          ),
                        ),
                        TextButton(
                          onPressed: safeIdx < letters.length - 1
                              ? () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _currentIndex = safeIdx + 1);
                                }
                              : null,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Next',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: safeIdx < letters.length - 1
                                      ? textColor
                                      : subtextColor.withValues(alpha: 0.4),
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: safeIdx < letters.length - 1
                                    ? textColor
                                    : subtextColor.withValues(alpha: 0.4),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
            return _paperTint == _BookPaperTint.sepia
                ? bookContent
                : SharedLivingThemeBackground(child: bookContent);
          },
        ),
      ),
    );
  }

  String _formattedLetterDate() {
    const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    final now = DateTime.now();
    return '${weekdays[now.weekday - 1]}, ${now.day} ${months[now.month - 1]} ${now.year}';
  }

  Widget _buildOnScreenEditor({
    required Color paperBg,
    required Color textColor,
    required Color subtextColor,
    required bool isPaperDark,
  }) {
    final blush = isPaperDark ? const Color(0xFFE99BB0) : const Color(0xFFDF8EA5);
    final blushSoft = isPaperDark ? const Color(0xFF3E2930) : const Color(0xFFF6D9E1);
    final outerBg = isPaperDark ? const Color(0xFF1A1516) : const Color(0xFFFBF3E4);
    final sheetBg = isPaperDark ? const Color(0xFF231D1E) : const Color(0xFFFFFCF3);
    final ruleColor = isPaperDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFE8DAC7).withValues(alpha: 0.72);
    final marginColor = isPaperDark
        ? blush.withValues(alpha: 0.25)
        : const Color(0xFFF0C6D0).withValues(alpha: 0.75);
    final inkColor = isPaperDark ? const Color(0xFFF7EFEA) : const Color(0xFF5C433B);
    final lineHeightPx = _fontSize * 1.75;

    return Container(
      width: double.infinity,
      color: outerBg,
      child: Column(
        children: [
          // Main stationery paper sheet
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: sheetBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isPaperDark
                            ? Colors.white.withValues(alpha: 0.10)
                            : const Color(0xFFEADFCC),
                        width: 1.1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isPaperDark ? 0.35 : 0.06),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(19),
                      child: CustomPaint(
                        painter: _StationeryPaperPainter(
                          ruleColor: ruleColor,
                          marginColor: marginColor,
                          blushColor: blush,
                          lineHeight: lineHeightPx,
                          topRuleOffset: 132,
                        ),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(34, 24, 18, 56),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Top row: Date + Cute Postage Stamp
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                        _formattedLetterDate(),
                                        style: TextStyle(
                                          fontFamily: 'Georgia',
                                          fontStyle: FontStyle.italic,
                                          fontSize: 12.5,
                                          color: isPaperDark
                                              ? const Color(0xFFBFA8A2)
                                              : const Color(0xFF9C8472),
                                        ),
                                      ),
                                    ),
                                  ),
                                  _CutePostageStamp(blush: blush, isDark: isPaperDark),
                                ],
                              ),
                              // Title field with cute wavy underline & heart
                              TextField(
                                controller: _titleCtrl,
                                onChanged: (_) => _saveDraftQuietly(),
                                style: TextStyle(
                                  fontFamily: 'Georgia',
                                  fontSize: 22,
                                  fontWeight: FontWeight.w500,
                                  color: inkColor,
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                                  hintText: 'Chapter title...',
                                  hintStyle: TextStyle(
                                    fontFamily: 'Georgia',
                                    color: isPaperDark
                                        ? Colors.white.withValues(alpha: 0.35)
                                        : const Color(0xFFB09884),
                                  ),
                                  border: InputBorder.none,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(top: 2, bottom: 8),
                                child: CustomPaint(
                                  size: const Size(120, 12),
                                  painter: _WavyHeartUnderlinePainter(color: blush),
                                ),
                              ),
                              // Salutation + Body ruled writing area
                              TextField(
                                controller: _bodyCtrl,
                                maxLines: null,
                                minLines: 14,
                                textAlign: _textAlign,
                                onChanged: (_) => setState(() {}),
                                style: TextStyle(
                                  fontFamily: _fontFamily,
                                  fontSize: _fontSize,
                                  height: 1.75,
                                  color: inkColor,
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                  hintText: 'Dear you,\nWrite from the heart...',
                                  hintStyle: TextStyle(
                                    fontFamily: 'Georgia',
                                    fontStyle: FontStyle.italic,
                                    color: blush.withValues(alpha: 0.85),
                                    height: 1.75,
                                  ),
                                  border: InputBorder.none,
                                ),
                              ),
                              if (_letterImages.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                ...List.generate(_letterImages.length, (idx) {
                                  final img = _letterImages[idx];
                                  return _buildRichImageCard(
                                    img,
                                    isPaperDark: isPaperDark,
                                    onCycleStyle: () {
                                      const order = ['rounded', 'polaroid', 'full'];
                                      final nextStyle = order[(order.indexOf(img.style) + 1) % order.length];
                                      setState(() {
                                        _letterImages[idx] = RichLetterImage(url: img.url, style: nextStyle);
                                      });
                                      _saveDraftQuietly();
                                    },
                                    onRemove: () {
                                      setState(() => _letterImages.removeAt(idx));
                                      _saveDraftQuietly();
                                    },
                                  );
                                }),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Pink dashed washi tape pinned across the top edge
                  Positioned(
                    top: -9,
                    child: _WashiTapeStrip(color: blush, isDark: isPaperDark),
                  ),
                ],
              ),
            ),
          ),

          // Optional time-lock indicator pill (only shown when scheduled)
          if (_sealedUntilDate != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: GestureDetector(
                onTap: () => setState(() => _sealedUntilDate = null),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: blushSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '🔒 Sealed until ${_sealedUntilDate!.toIso8601String().split('T').first}  ×',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: inkColor),
                  ),
                ),
              ),
            ),

          // Minimal bottom stationery formatting toolbar (matches reference image)
          AnimatedBuilder(
            animation: _bodyCtrl,
            builder: (context, _) {
              final isHeading = _bodyCtrl.isBitActive(RichTextFormatBit.heading);
              final isBold = _bodyCtrl.isBitActive(RichTextFormatBit.bold);
              final isItalic = _bodyCtrl.isBitActive(RichTextFormatBit.italic);
              final isUnderline = _bodyCtrl.isBitActive(RichTextFormatBit.underline);

              return Container(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                decoration: BoxDecoration(
                  color: outerBg,
                  border: Border(
                    top: BorderSide(
                      color: isPaperDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : const Color(0xFFEBDCCB),
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Round blush '+' menu (Photo, Bullet, Numbered, Time-lock)
                    PopupMenuButton<String>(
                      tooltip: 'Insert',
                      onSelected: (choice) async {
                        if (choice == 'photo') {
                          _insertLetterImage();
                        } else if (choice == 'bullet') {
                          _bodyCtrl.insertBulletLine();
                        } else if (choice == 'number') {
                          _bodyCtrl.insertNumberedLine();
                        } else if (choice == 'seal') {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _sealedUntilDate ?? DateTime.now().add(const Duration(days: 1)),
                            firstDate: DateTime.now().add(const Duration(days: 1)),
                            lastDate: DateTime.now().add(const Duration(days: 3650)),
                          );
                          if (picked != null && mounted) {
                            setState(() => _sealedUntilDate = picked);
                          }
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'photo', child: Text('Attach Photo')),
                        PopupMenuItem(value: 'bullet', child: Text('Bullet List')),
                        PopupMenuItem(value: 'number', child: Text('Numbered List')),
                        PopupMenuItem(value: 'seal', child: Text('Time-lock Seal Date')),
                      ],
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: blushSoft,
                        ),
                        child: _isUploadingImage
                            ? Padding(
                                padding: const EdgeInsets.all(8),
                                child: CircularProgressIndicator(strokeWidth: 2, color: blush),
                              )
                            : Icon(Icons.add_rounded, size: 20, color: blush),
                      ),
                    ),
                    // 'Aa' font picker pill
                    PopupMenuButton<String>(
                      tooltip: 'Font Style',
                      onSelected: (f) {
                        setState(() => _fontFamily = f);
                        _saveDraftQuietly();
                      },
                      itemBuilder: (_) => _fontOptions
                          .map((opt) => PopupMenuItem<String>(
                                value: opt['family'],
                                child: Text(opt['label']!, style: TextStyle(fontFamily: opt['family'])),
                              ))
                          .toList(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: blushSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          'Aa',
                          style: TextStyle(
                            fontFamily: 'Georgia',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: isPaperDark ? blush : const Color(0xFF8C4A5E),
                          ),
                        ),
                      ),
                    ),
                    // A- / A+
                    GestureDetector(
                      onTap: () {
                        setState(() => _fontSize = (_fontSize - 1).clamp(13.0, 24.0));
                        _saveDraftQuietly();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                        child: Text('A-', style: TextStyle(fontFamily: 'Georgia', fontSize: 13, fontWeight: FontWeight.w600, color: inkColor)),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        setState(() => _fontSize = (_fontSize + 1).clamp(13.0, 24.0));
                        _saveDraftQuietly();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                        child: Text('A+', style: TextStyle(fontFamily: 'Georgia', fontSize: 14, fontWeight: FontWeight.w600, color: inkColor)),
                      ),
                    ),
                    // H B I U
                    _buildToolbarFormatButton(
                      tooltip: 'Heading',
                      active: isHeading,
                      accent: blush,
                      textColor: inkColor,
                      onTap: () {
                        _bodyCtrl.toggleBit(RichTextFormatBit.heading);
                        _saveDraftQuietly();
                      },
                      child: Text('H', style: TextStyle(fontFamily: 'Georgia', fontSize: 14, fontWeight: FontWeight.w700, color: isHeading ? blush : inkColor)),
                    ),
                    _buildToolbarFormatButton(
                      tooltip: 'Bold',
                      active: isBold,
                      accent: blush,
                      textColor: inkColor,
                      onTap: () {
                        _bodyCtrl.toggleBit(RichTextFormatBit.bold);
                        _saveDraftQuietly();
                      },
                      child: Text('B', style: TextStyle(fontFamily: 'Georgia', fontSize: 14.5, fontWeight: FontWeight.w900, color: isBold ? blush : inkColor)),
                    ),
                    _buildToolbarFormatButton(
                      tooltip: 'Italic',
                      active: isItalic,
                      accent: blush,
                      textColor: inkColor,
                      onTap: () {
                        _bodyCtrl.toggleBit(RichTextFormatBit.italic);
                        _saveDraftQuietly();
                      },
                      child: Text('I', style: TextStyle(fontFamily: 'Georgia', fontStyle: FontStyle.italic, fontSize: 15, fontWeight: FontWeight.w600, color: isItalic ? blush : inkColor)),
                    ),
                    _buildToolbarFormatButton(
                      tooltip: 'Underline',
                      active: isUnderline,
                      accent: blush,
                      textColor: inkColor,
                      onTap: () {
                        _bodyCtrl.toggleBit(RichTextFormatBit.underline);
                        _saveDraftQuietly();
                      },
                      child: Text('U', style: TextStyle(fontFamily: 'Georgia', fontSize: 14, decoration: TextDecoration.underline, color: isUnderline ? blush : inkColor)),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildToolbarFormatButton({
    required String tooltip,
    required bool active,
    required Color accent,
    required Color textColor,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 32,
          height: 32,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? accent.withValues(alpha: 0.18) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: active
                ? Border.all(color: accent.withValues(alpha: 0.45), width: 1.0)
                : null,
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildRichImageCard(
    RichLetterImage img, {
    required bool isPaperDark,
    VoidCallback? onCycleStyle,
    VoidCallback? onRemove,
  }) {
    final isPolaroid = img.style == 'polaroid';
    final isFull = img.style == 'full';
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: isPolaroid ? const EdgeInsets.fromLTRB(10, 10, 10, 24) : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: isPolaroid
            ? (isPaperDark ? const Color(0xFF1F222D) : Colors.white)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(isFull ? 8 : 16),
        border: isPolaroid
            ? Border.all(color: Colors.black.withValues(alpha: 0.08))
            : null,
      ),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(isFull ? 8 : 14),
            child: CachedNetworkImage(
              imageUrl: img.url,
              width: double.infinity,
              fit: BoxFit.cover,
              placeholder: (_, __) => const SizedBox(
                height: 160,
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
              errorWidget: (_, __, ___) => const SizedBox(
                height: 100,
                child: Center(child: Icon(Icons.broken_image_outlined)),
              ),
            ),
          ),
          if (onCycleStyle != null || onRemove != null)
            Positioned(
              top: 8,
              right: 8,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onCycleStyle != null)
                    GestureDetector(
                      onTap: onCycleStyle,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          isPolaroid ? 'Polaroid' : isFull ? 'Full' : 'Rounded',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  if (onRemove != null) ...[
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: onRemove,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close_rounded, color: Colors.white, size: 14),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRichLetterBody({
    required RichLetterDocument doc,
    required Color textColor,
    required bool isPaperDark,
  }) {
    final baseStyle = TextStyle(
      fontFamily: doc.fontFamily,
      fontSize: _readerZoomActive ? _fontSize : doc.fontSize,
      height: 1.78,
      letterSpacing: 0.2,
      color: textColor.withValues(alpha: 0.92),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (doc.text.trim().isNotEmpty)
          RichText(
            textAlign: doc.textAlign,
            text: TextSpan(
              style: baseStyle,
              children: RichLetterDocument.buildStyledSpans(doc, baseStyle),
            ),
          ),
        if (doc.images.isNotEmpty) ...[
          const SizedBox(height: 12),
          ...doc.images.map(
            (img) => _buildRichImageCard(img, isPaperDark: isPaperDark),
          ),
        ],
      ],
    );
  }

  Widget _buildOpenLetterPage({
    required LetterItem letter,
    required int chapterNum,
    required int totalChapters,
    required List<LetterItem> letters,
    required bool isPaperDark,
    required Color paperBg,
    required Color textColor,
    required Color subtextColor,
    required Color accentColor,
  }) {
    final isLastPage = chapterNum >= totalChapters;
    final berry = isPaperDark ? const Color(0xFFE88EA8) : const Color(0xFFA64362);
    final blush = isPaperDark ? const Color(0xFFE99BB0) : const Color(0xFFF2B6C6);
    final mint = isPaperDark ? const Color(0xFF8FB8A8) : const Color(0xFFB5D3C7);
    final dotBg = isPaperDark ? const Color(0xFF191416) : const Color(0xFFFBF3E4);
    final dotColor = isPaperDark
        ? Colors.white.withValues(alpha: 0.06)
        : const Color(0xFFEED2CE).withValues(alpha: 0.85);
    final cardBg = isPaperDark ? const Color(0xFF241D1F) : const Color(0xFFFFFCF4);
    final ruleColor = isPaperDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFEDE0D0).withValues(alpha: 0.8);
    final ink = isPaperDark ? const Color(0xFFF7EFEA) : const Color(0xFF3E2D29);
    final softInk = isPaperDark ? const Color(0xFFC3ACA7) : const Color(0xFF7D655E);
    final doc = letter.richDocument;
    final dateStr = letter.writtenDate.split('T').first;
    final commentsCount = context.watch<MemoriesProvider>().commentsFor(letter.id).length;

    return CustomPaint(
      painter: _PolkaDotBackdropPainter(bg: dotBg, dot: dotColor),
      child: Column(
        children: [
          // Open stationery book card
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topLeft,
                children: [
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isPaperDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : const Color(0xFFEADFD0),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isPaperDark ? 0.42 : 0.08),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(19),
                      child: Stack(
                        children: [
                          // Left book spine shadow
                          Positioned(
                            top: 0,
                            bottom: 0,
                            left: 0,
                            width: 18,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.black.withValues(alpha: isPaperDark ? 0.34 : 0.08),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Column(
                            children: [
                              Expanded(
                                child: CustomPaint(
                                  painter: _ReaderRuledLinesPainter(
                                    ruleColor: ruleColor,
                                    lineHeight: (_readerZoomActive ? _fontSize : doc.fontSize) * 1.78,
                                    topOffset: 98,
                                  ),
                                  child: SingleChildScrollView(
                                    physics: const BouncingScrollPhysics(),
                                    padding: const EdgeInsets.fromLTRB(28, 28, 22, 24),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Chapter ${_toRoman(chapterNum)} · $dateStr',
                                          style: TextStyle(
                                            fontFamily: 'Georgia',
                                            fontStyle: FontStyle.italic,
                                            fontSize: 12,
                                            color: softInk,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          letter.title,
                                          style: TextStyle(
                                            fontFamily: 'Georgia',
                                            fontStyle: FontStyle.italic,
                                            fontSize: 24,
                                            fontWeight: FontWeight.w700,
                                            color: ink,
                                            height: 1.25,
                                          ),
                                        ),
                                        const SizedBox(height: 18),
                                        _buildRichLetterBody(
                                          doc: doc,
                                          textColor: ink,
                                          isPaperDark: isPaperDark,
                                        ),
                                        if (letter.voiceUrl != null && letter.voiceUrl!.isNotEmpty) ...[
                                          const SizedBox(height: 20),
                                          SanctuaryVoicePlayer(
                                            id: 'letter_${letter.id}',
                                            audioUrl: letter.voiceUrl!,
                                            isDark: isPaperDark,
                                          ),
                                        ],
                                        const SizedBox(height: 28),
                                        // Sign-off + Postal heart stamp (on last page)
                                        if (isLastPage) ...[
                                          Row(
                                            crossAxisAlignment: CrossAxisAlignment.center,
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      'Always yours,',
                                                      style: TextStyle(
                                                        fontFamily: 'Georgia',
                                                        fontStyle: FontStyle.italic,
                                                        fontSize: 15,
                                                        color: ink,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      letter.authorName,
                                                      style: TextStyle(
                                                        fontFamily: 'Georgia',
                                                        fontStyle: FontStyle.italic,
                                                        fontSize: 22,
                                                        fontWeight: FontWeight.w700,
                                                        color: berry,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              _HeartPostageStamp(blush: blush, berry: berry, isDark: isPaperDark),
                                            ],
                                          ),
                                          const SizedBox(height: 24),
                                          Center(
                                            child: Text(
                                              'Send a little love back',
                                              style: TextStyle(
                                                fontFamily: 'Georgia',
                                                fontStyle: FontStyle.italic,
                                                fontSize: 12,
                                                color: softInk,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              for (final icon in [
                                                Icons.favorite_border_rounded,
                                                Icons.auto_awesome_outlined,
                                                Icons.sentiment_satisfied_rounded,
                                              ]) ...[
                                                GestureDetector(
                                                  onTap: () => showMemoryCommentsSheet(
                                                    context: context,
                                                    spaceId: widget.spaceId,
                                                    targetId: letter.id,
                                                    targetTitle: letter.title,
                                                    targetType: 'letter',
                                                  ),
                                                  child: Container(
                                                    width: 40,
                                                    height: 40,
                                                    margin: const EdgeInsets.symmetric(horizontal: 7),
                                                    decoration: BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      color: isPaperDark
                                                          ? berry.withValues(alpha: 0.16)
                                                          : const Color(0xFFFCEEF2),
                                                      border: Border.all(
                                                        color: blush.withValues(alpha: 0.8),
                                                      ),
                                                    ),
                                                    child: Icon(icon, size: 19, color: berry),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 12),
                                          Center(child: _MiniPinkFlower(blush: blush, size: 28)),
                                        ] else ...[
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                '— Yours, ${letter.authorName}',
                                                style: TextStyle(
                                                  fontFamily: doc.fontFamily,
                                                  fontSize: 14,
                                                  fontStyle: FontStyle.italic,
                                                  fontWeight: FontWeight.w600,
                                                  color: berry,
                                                ),
                                              ),
                                              _MiniPinkFlower(blush: blush, size: 36),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              // Card footer: X of N · dots · Turn the page -> / The end
                              Padding(
                                padding: const EdgeInsets.fromLTRB(24, 6, 20, 14),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '$chapterNum of $totalChapters',
                                      style: TextStyle(
                                        fontFamily: 'Georgia',
                                        fontStyle: FontStyle.italic,
                                        fontSize: 12,
                                        color: softInk,
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: List.generate(
                                        totalChapters.clamp(1, 6),
                                        (i) => Container(
                                          width: (i == (chapterNum - 1).clamp(0, 5)) ? 7 : 6,
                                          height: (i == (chapterNum - 1).clamp(0, 5)) ? 7 : 6,
                                          margin: const EdgeInsets.symmetric(horizontal: 3),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: (i == (chapterNum - 1).clamp(0, 5))
                                                ? berry
                                                : blush.withValues(alpha: 0.45),
                                          ),
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: isLastPage
                                          ? null
                                          : () => setState(() => _currentIndex = chapterNum),
                                      child: Text(
                                        isLastPage ? 'The end' : 'Turn the page →',
                                        style: TextStyle(
                                          fontFamily: 'Georgia',
                                          fontStyle: FontStyle.italic,
                                          fontSize: 12,
                                          color: softInk,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Diagonal striped washi tape pinned top-left (mint on final page, blush on others)
                  Positioned(
                    top: -9,
                    left: 34,
                    child: _StripedWashiTape(color: isLastPage ? mint : blush, isDark: isPaperDark),
                  ),
                ],
              ),
            ),
          ),

          // Bottom dock: "Write back" + "Keep in Library" on last page, floating pill dock otherwise
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
            child: isLastPage
                ? Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: _enterWriteNewMode,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            decoration: BoxDecoration(
                              color: berry,
                              borderRadius: BorderRadius.circular(26),
                              boxShadow: [
                                BoxShadow(
                                  color: berry.withValues(alpha: 0.28),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Text(
                              'Write back',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Georgia',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: isPaperDark ? const Color(0xFF1A1215) : Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.of(context).pop(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(26),
                              border: Border.all(
                                color: isPaperDark
                                    ? Colors.white.withValues(alpha: 0.16)
                                    : const Color(0xFFE0CFC8),
                              ),
                            ),
                            child: Text(
                              'Keep in Library',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Georgia',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: isPaperDark ? ink : const Color(0xFF7D3D50),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: isPaperDark
                            ? Colors.white.withValues(alpha: 0.10)
                            : const Color(0xFFEBDED2),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isPaperDark ? 0.35 : 0.08),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ReaderDockCircle(
                          bg: isPaperDark ? berry.withValues(alpha: 0.18) : const Color(0xFFFCEDF2),
                          onTap: () => _showReaderOptionsSheet(
                            letters: letters,
                            paperBg: paperBg,
                            textColor: textColor,
                            subtextColor: subtextColor,
                            isPaperDark: isPaperDark,
                            accent: accentColor,
                          ),
                          child: Text(
                            'Aa',
                            style: TextStyle(
                              fontFamily: 'Georgia',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: berry,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _ReaderDockCircle(
                          bg: isPaperDark ? berry.withValues(alpha: 0.18) : const Color(0xFFFCEDF2),
                          onTap: () => context.read<ThemeProvider>().toggleDarkLight(),
                          child: Icon(
                            isPaperDark ? Icons.wb_sunny_outlined : Icons.dark_mode_outlined,
                            size: 18,
                            color: berry,
                          ),
                        ),
                        const SizedBox(width: 10),
                        _ReaderDockCircle(
                          bg: isPaperDark ? berry.withValues(alpha: 0.18) : const Color(0xFFFCEDF2),
                          onTap: () => showMemoryCommentsSheet(
                            context: context,
                            spaceId: widget.spaceId,
                            targetId: letter.id,
                            targetTitle: letter.title,
                            targetType: 'letter',
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Icon(Icons.favorite_border_rounded, size: 18, color: berry),
                              if (commentsCount > 0)
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(shape: BoxShape.circle, color: berry),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildLockedLetterPage({
    required LetterItem letter,
    required int chapterNum,
    required bool isPaperDark,
    required Color paperBg,
    required Color textColor,
    required Color subtextColor,
  }) {
    final sealColor = _getSealColor(letter.sealType);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Container(
        decoration: BoxDecoration(
          color: paperBg,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isPaperDark ? Colors.white.withOpacity(0.12) : Colors.black.withOpacity(0.09),
          ),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'CHAPTER ${_toRoman(chapterNum)}',
                  style: TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                    color: sealColor,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: sealColor.withOpacity(0.16),
                    border: Border.all(color: sealColor.withOpacity(0.45), width: 2),
                  ),
                  child: const Center(child: Text('🔒', style: TextStyle(fontSize: 32))),
                ),
                const SizedBox(height: 22),
                Text(
                  letter.title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Sealed with wax by ${letter.authorName}',
                  style: TextStyle(fontSize: 13, color: subtextColor, fontFamily: 'Georgia', fontStyle: FontStyle.italic),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.gold.withOpacity(0.35)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.lock_clock_rounded, color: AppColors.gold, size: 17),
                      const SizedBox(width: 8),
                      Text(
                        'Unlocks on ${letter.sealedUntilDate}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.gold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WashiTapeStrip extends StatelessWidget {
  final Color color;
  final bool isDark;
  const _WashiTapeStrip({required this.color, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.02,
      child: Container(
        width: 96,
        height: 20,
        decoration: BoxDecoration(
          color: color.withValues(alpha: isDark ? 0.55 : 0.72),
          borderRadius: BorderRadius.circular(3),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(
              7,
              (_) => Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: isDark ? 0.45 : 0.75),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CutePostageStamp extends StatelessWidget {
  final Color blush;
  final bool isDark;
  const _CutePostageStamp({required this.blush, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: 0.06,
      child: Container(
        width: 56,
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2D2226) : const Color(0xFFFFF5F8),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: blush.withValues(alpha: 0.65),
            width: 1.2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 30,
              decoration: BoxDecoration(
                color: blush.withValues(alpha: isDark ? 0.22 : 0.18),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Icon(Icons.local_florist_rounded, size: 18, color: blush),
            ),
            const SizedBox(height: 2),
            Text(
              'with love',
              style: TextStyle(
                fontFamily: 'Georgia',
                fontStyle: FontStyle.italic,
                fontSize: 8.5,
                color: blush,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WavyHeartUnderlinePainter extends CustomPainter {
  final Color color;
  const _WavyHeartUnderlinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path()..moveTo(0, size.height * 0.55);
    path.quadraticBezierTo(
      size.width * 0.22,
      size.height * 0.05,
      size.width * 0.44,
      size.height * 0.55,
    );
    path.quadraticBezierTo(
      size.width * 0.64,
      size.height * 0.95,
      size.width * 0.82,
      size.height * 0.50,
    );
    canvas.drawPath(path, paint);

    // Tiny heart at the right end
    final hx = size.width * 0.92;
    final hy = size.height * 0.52;
    final heartPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final heart = Path()
      ..moveTo(hx, hy + 3.5)
      ..cubicTo(hx - 5.5, hy, hx - 5.5, hy - 4.5, hx, hy - 1.5)
      ..cubicTo(hx + 5.5, hy - 4.5, hx + 5.5, hy, hx, hy + 3.5)
      ..close();
    canvas.drawPath(heart, heartPaint);
  }

  @override
  bool shouldRepaint(covariant _WavyHeartUnderlinePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _StationeryPaperPainter extends CustomPainter {
  final Color ruleColor;
  final Color marginColor;
  final Color blushColor;
  final double lineHeight;
  final double topRuleOffset;

  const _StationeryPaperPainter({
    required this.ruleColor,
    required this.marginColor,
    required this.blushColor,
    required this.lineHeight,
    required this.topRuleOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Faint vertical margin line on the left
    final marginPaint = Paint()
      ..color = marginColor
      ..strokeWidth = 1.0;
    canvas.drawLine(
      const Offset(24, 0),
      Offset(24, size.height),
      marginPaint,
    );

    // Continuous ruled notebook lines
    final rulePaint = Paint()
      ..color = ruleColor
      ..strokeWidth = 0.9;
    final step = lineHeight.clamp(22.0, 42.0);
    for (double y = topRuleOffset; y < size.height - 28; y += step) {
      canvas.drawLine(Offset(14, y), Offset(size.width - 14, y), rulePaint);
    }

    // Delicate floral sprig tucked in bottom-left corner
    final stemPaint = Paint()
      ..color = const Color(0xFF93AD84).withValues(alpha: 0.65)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final stem = Path()
      ..moveTo(14, size.height - 14)
      ..quadraticBezierTo(34, size.height - 24, 52, size.height - 46);
    canvas.drawPath(stem, stemPaint);

    final leafPaint = Paint()
      ..color = const Color(0xFFA7C198).withValues(alpha: 0.65)
      ..style = PaintingStyle.fill;
    canvas.drawOval(Rect.fromCenter(center: const Offset(28, 0).translate(0, size.height - 26), width: 12, height: 6), leafPaint);
    canvas.drawOval(Rect.fromCenter(center: const Offset(44, 0).translate(0, size.height - 32), width: 11, height: 5.5), leafPaint);

    void drawFlower(Offset c, double r) {
      final petalPaint = Paint()
        ..color = blushColor.withValues(alpha: 0.72)
        ..style = PaintingStyle.fill;
      for (int i = 0; i < 5; i++) {
        final angle = (i * 72) * 3.14159265 / 180;
        final dx = r * 0.85 * (angle == 0 ? 1 : (i == 1 ? 0.31 : i == 2 ? -0.81 : i == 3 ? -0.81 : 0.31));
        final dy = r * 0.85 * (angle == 0 ? 0 : (i == 1 ? 0.95 : i == 2 ? 0.59 : i == 3 ? -0.59 : -0.95));
        canvas.drawCircle(Offset(c.dx + dx, c.dy + dy), r * 0.52, petalPaint);
      }
      canvas.drawCircle(c, r * 0.36, Paint()..color = const Color(0xFFF4D37C));
    }

    drawFlower(Offset(26, size.height - 20), 6.2);
    drawFlower(Offset(42, size.height - 22), 4.6);
    drawFlower(Offset(50, size.height - 42), 3.8);
  }

  @override
  bool shouldRepaint(covariant _StationeryPaperPainter oldDelegate) =>
      oldDelegate.ruleColor != ruleColor ||
      oldDelegate.marginColor != marginColor ||
      oldDelegate.blushColor != blushColor ||
      oldDelegate.lineHeight != lineHeight;
}

class _PolkaDotBackdropPainter extends CustomPainter {
  final Color bg;
  final Color dot;
  const _PolkaDotBackdropPainter({required this.bg, required this.dot});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);
    final p = Paint()..color = dot;
    const spacing = 22.0;
    for (double y = 10; y < size.height; y += spacing) {
      for (double x = 10; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 1.9, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PolkaDotBackdropPainter oldDelegate) =>
      oldDelegate.bg != bg || oldDelegate.dot != dot;
}

class _ReaderRuledLinesPainter extends CustomPainter {
  final Color ruleColor;
  final double lineHeight;
  final double topOffset;
  const _ReaderRuledLinesPainter({
    required this.ruleColor,
    required this.lineHeight,
    required this.topOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = ruleColor
      ..strokeWidth = 0.9;
    final step = lineHeight.clamp(24.0, 44.0);
    for (double y = topOffset; y < size.height - 16; y += step) {
      canvas.drawLine(Offset(24, y), Offset(size.width - 20, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant _ReaderRuledLinesPainter oldDelegate) =>
      oldDelegate.ruleColor != ruleColor || oldDelegate.lineHeight != lineHeight;
}

class _StripedWashiTape extends StatelessWidget {
  final Color color;
  final bool isDark;
  const _StripedWashiTape({required this.color, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.03,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: SizedBox(
          width: 96,
          height: 20,
          child: CustomPaint(
            painter: _DiagonalTapePainter(
              baseColor: color.withValues(alpha: isDark ? 0.52 : 0.72),
              stripeColor: Colors.white.withValues(alpha: isDark ? 0.25 : 0.55),
            ),
          ),
        ),
      ),
    );
  }
}

class _DiagonalTapePainter extends CustomPainter {
  final Color baseColor;
  final Color stripeColor;
  const _DiagonalTapePainter({required this.baseColor, required this.stripeColor});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = baseColor);
    final p = Paint()
      ..color = stripeColor
      ..strokeWidth = 6.0;
    for (double x = -20; x < size.width + 20; x += 15) {
      canvas.drawLine(Offset(x, 0), Offset(x + 14, size.height), p);
    }
  }

  @override
  bool shouldRepaint(covariant _DiagonalTapePainter oldDelegate) =>
      oldDelegate.baseColor != baseColor || oldDelegate.stripeColor != stripeColor;
}

class _HeartPostageStamp extends StatelessWidget {
  final Color blush;
  final Color berry;
  final bool isDark;
  const _HeartPostageStamp({
    required this.blush,
    required this.berry,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: 0.08,
      child: Container(
        width: 58,
        height: 64,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2D2226) : const Color(0xFFFFF6F8),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: blush.withValues(alpha: 0.85),
            width: 1.8,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: blush.withValues(alpha: isDark ? 0.24 : 0.26),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Center(
            child: Icon(Icons.favorite_rounded, size: 22, color: berry),
          ),
        ),
      ),
    );
  }
}

class _MiniPinkFlower extends StatelessWidget {
  final Color blush;
  final double size;
  const _MiniPinkFlower({required this.blush, required this.size});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.local_florist_rounded, size: size, color: blush),
      ],
    );
  }
}

class _ReaderDockCircle extends StatelessWidget {
  final Color bg;
  final VoidCallback onTap;
  final Widget child;
  const _ReaderDockCircle({
    required this.bg,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Center(child: child),
        ),
      ),
    );
  }
}
