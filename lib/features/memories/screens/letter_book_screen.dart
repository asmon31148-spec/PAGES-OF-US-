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
    switch (_paperTint) {
      case _BookPaperTint.ivory:
        paperBg = const Color(0xFFFAF6EE);
        textColor = const Color(0xFF1F1B18);
        subtextColor = const Color(0xFF6B6258);
        isPaperDark = false;
        break;
      case _BookPaperTint.sepia:
        paperBg = const Color(0xFFF4EAD5);
        textColor = const Color(0xFF2C2118);
        subtextColor = const Color(0xFF6E5C48);
        isPaperDark = false;
        break;
      case _BookPaperTint.midnight:
        paperBg = const Color(0xFF141822);
        textColor = const Color(0xFFF2EFE9);
        subtextColor = const Color(0xFF9BA3B4);
        isPaperDark = true;
        break;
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
        body: SafeArea(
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isWriting
                                  ? (_editingLetterId != null ? 'EDITING CHAPTER' : 'NEW LETTER')
                                  : 'OUR STORYBOOK',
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
                              _isWriting
                                  ? 'Auto-saving draft'
                                  : (letters.isEmpty ? 'Empty volume' : 'Chapter ${safeIdx + 1} of ${letters.length}'),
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
                        ElevatedButton.icon(
                          onPressed: _isSaving ? null : _saveLetter,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: palette.accentColor,
                            foregroundColor: palette.onAccentText,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                            elevation: 0,
                          ),
                          icon: _isSaving
                              ? SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: palette.onAccentText),
                                )
                              : const Icon(Icons.check_rounded, size: 16),
                          label: Text(_editingLetterId != null ? 'Save' : 'Seal', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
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
                                  isPaperDark: isPaperDark,
                                  paperBg: paperBg,
                                  textColor: textColor,
                                  subtextColor: subtextColor,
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
          ),
      ),
    );
  }

  Widget _buildOnScreenEditor({
    required Color paperBg,
    required Color textColor,
    required Color subtextColor,
    required bool isPaperDark,
  }) {
    final words = _bodyCtrl.text.trim().isEmpty
        ? 0
        : _bodyCtrl.text.trim().split(RegExp(r'\s+')).length;
    final seals = ['terra', 'rose', 'green', 'slate'];
    final categories = ['Sweet Note', 'Open When', 'Promise', 'Memory'];

    return Container(
      width: double.infinity,
      color: paperBg,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
                    // Row 1: Wax Seal + Time-Lock Pill
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: seals.map((s) {
                            final c = _getSealColor(s);
                            final sel = _selectedSeal == s;
                            return GestureDetector(
                              onTap: () => setState(() => _selectedSeal = s),
                              child: Container(
                                margin: const EdgeInsets.only(right: 8),
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: c,
                                  shape: BoxShape.circle,
                                  border: sel ? Border.all(color: textColor, width: 2) : null,
                                ),
                                child: sel ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
                              ),
                            );
                          }).toList(),
                        ),
                        GestureDetector(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _sealedUntilDate ?? DateTime.now().add(const Duration(days: 1)),
                              firstDate: DateTime.now().add(const Duration(days: 1)),
                              lastDate: DateTime.now().add(const Duration(days: 3650)),
                            );
                            if (picked != null && mounted) {
                              setState(() => _sealedUntilDate = picked);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: _sealedUntilDate != null
                                  ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.16)
                                  : subtextColor.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(12),
                              border: _sealedUntilDate != null
                                  ? Border.all(
                                      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.45),
                                    )
                                  : null,
                            ),
                            child: Text(
                              _sealedUntilDate == null
                                  ? '🔓 Open now'
                                  : '🔒 ${_sealedUntilDate!.toIso8601String().split('T').first}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _sealedUntilDate != null
                                    ? Theme.of(context).colorScheme.primary
                                    : textColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Row 2: Category Chips
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: categories.map((cat) {
                          final sel = _selectedCategory == cat;
                          final accent = Theme.of(context).colorScheme.primary;
                          return GestureDetector(
                            onTap: () => setState(() => _selectedCategory = cat),
                            child: Container(
                              margin: const EdgeInsets.only(right: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                              decoration: BoxDecoration(
                                color: sel ? accent.withValues(alpha: 0.18) : subtextColor.withOpacity(0.10),
                                borderRadius: BorderRadius.circular(12),
                                border: sel ? Border.all(color: accent.withValues(alpha: 0.45)) : null,
                              ),
                              child: Text(
                                cat,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                                  color: sel ? accent : subtextColor,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Row 3: Live WYSIWYG Formatting & Insert Image Toolbar
                    AnimatedBuilder(
                      animation: _bodyCtrl,
                      builder: (context, _) {
                        final accent = Theme.of(context).colorScheme.primary;
                        final isHeading = _bodyCtrl.isBitActive(RichTextFormatBit.heading);
                        final isBold = _bodyCtrl.isBitActive(RichTextFormatBit.bold);
                        final isItalic = _bodyCtrl.isBitActive(RichTextFormatBit.italic);
                        final isUnderline = _bodyCtrl.isBitActive(RichTextFormatBit.underline);

                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: subtextColor.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: subtextColor.withValues(alpha: 0.14)),
                          ),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                // Font style selector
                                PopupMenuButton<String>(
                                  tooltip: 'Font Style',
                                  onSelected: (f) {
                                    setState(() => _fontFamily = f);
                                    _saveDraftQuietly();
                                  },
                                  itemBuilder: (_) => _fontOptions
                                      .map((opt) => PopupMenuItem<String>(
                                            value: opt['family'],
                                            child: Text(
                                              opt['label']!,
                                              style: TextStyle(fontFamily: opt['family']),
                                            ),
                                          ))
                                      .toList(),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: subtextColor.withValues(alpha: 0.10),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.font_download_outlined, size: 15, color: textColor),
                                        const SizedBox(width: 4),
                                        Text(
                                          _fontOptions.firstWhere(
                                            (e) => e['family'] == _fontFamily,
                                            orElse: () => _fontOptions.first,
                                          )['label']!,
                                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: textColor),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Decrease Size',
                                  icon: Text('A-', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: textColor)),
                                  onPressed: () {
                                    setState(() => _fontSize = (_fontSize - 1).clamp(13.0, 24.0));
                                    _saveDraftQuietly();
                                  },
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Increase Size',
                                  icon: Text('A+', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textColor)),
                                  onPressed: () {
                                    setState(() => _fontSize = (_fontSize + 1).clamp(13.0, 24.0));
                                    _saveDraftQuietly();
                                  },
                                ),
                                _buildToolbarFormatButton(
                                  tooltip: 'Heading',
                                  active: isHeading,
                                  accent: accent,
                                  textColor: textColor,
                                  onTap: () {
                                    _bodyCtrl.toggleBit(RichTextFormatBit.heading);
                                    _saveDraftQuietly();
                                  },
                                  child: Text(
                                    'H',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: isHeading ? accent : textColor,
                                    ),
                                  ),
                                ),
                                _buildToolbarFormatButton(
                                  tooltip: 'Bold',
                                  active: isBold,
                                  accent: accent,
                                  textColor: textColor,
                                  onTap: () {
                                    _bodyCtrl.toggleBit(RichTextFormatBit.bold);
                                    _saveDraftQuietly();
                                  },
                                  child: Icon(
                                    Icons.format_bold_rounded,
                                    size: 18,
                                    color: isBold ? accent : textColor,
                                  ),
                                ),
                                _buildToolbarFormatButton(
                                  tooltip: 'Italic',
                                  active: isItalic,
                                  accent: accent,
                                  textColor: textColor,
                                  onTap: () {
                                    _bodyCtrl.toggleBit(RichTextFormatBit.italic);
                                    _saveDraftQuietly();
                                  },
                                  child: Icon(
                                    Icons.format_italic_rounded,
                                    size: 18,
                                    color: isItalic ? accent : textColor,
                                  ),
                                ),
                                _buildToolbarFormatButton(
                                  tooltip: 'Underline',
                                  active: isUnderline,
                                  accent: accent,
                                  textColor: textColor,
                                  onTap: () {
                                    _bodyCtrl.toggleBit(RichTextFormatBit.underline);
                                    _saveDraftQuietly();
                                  },
                                  child: Icon(
                                    Icons.format_underline_rounded,
                                    size: 18,
                                    color: isUnderline ? accent : textColor,
                                  ),
                                ),
                                _buildToolbarFormatButton(
                                  tooltip: 'Text Alignment',
                                  active: _textAlign != TextAlign.left,
                                  accent: accent,
                                  textColor: textColor,
                                  onTap: () {
                                    setState(() {
                                      _textAlign = _textAlign == TextAlign.left
                                          ? TextAlign.center
                                          : _textAlign == TextAlign.center
                                              ? TextAlign.right
                                              : TextAlign.left;
                                    });
                                    _saveDraftQuietly();
                                  },
                                  child: Icon(
                                    _textAlign == TextAlign.center
                                        ? Icons.format_align_center_rounded
                                        : _textAlign == TextAlign.right
                                            ? Icons.format_align_right_rounded
                                            : Icons.format_align_left_rounded,
                                    size: 18,
                                    color: _textAlign != TextAlign.left ? accent : textColor,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Bullet List',
                                  icon: Icon(Icons.format_list_bulleted_rounded, size: 18, color: textColor),
                                  onPressed: _bodyCtrl.insertBulletLine,
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Numbered List',
                                  icon: Icon(Icons.format_list_numbered_rounded, size: 18, color: textColor),
                                  onPressed: _bodyCtrl.insertNumberedLine,
                                ),
                                const SizedBox(width: 2),
                                // Image box style selector
                                PopupMenuButton<String>(
                                  tooltip: 'Image Box Style',
                                  onSelected: (s) => setState(() => _imageBoxStyle = s),
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(value: 'rounded', child: Text('Rounded Card')),
                                    PopupMenuItem(value: 'polaroid', child: Text('Polaroid Frame')),
                                    PopupMenuItem(value: 'full', child: Text('Full Width')),
                                  ],
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      _imageBoxStyle == 'polaroid'
                                          ? 'Polaroid'
                                          : _imageBoxStyle == 'full'
                                              ? 'Full'
                                              : 'Rounded',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        color: accent,
                                      ),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Attach Photo',
                                  icon: _isUploadingImage
                                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                      : Icon(Icons.add_photo_alternate_outlined, size: 19, color: accent),
                                  onPressed: _insertLetterImage,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _titleCtrl,
                      style: TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Chapter title...',
                        hintStyle: TextStyle(color: subtextColor.withValues(alpha: 0.55), fontFamily: _fontFamily),
                        border: InputBorder.none,
                      ),
                    ),
                    Divider(color: subtextColor.withValues(alpha: 0.18)),
                    TextField(
                      controller: _bodyCtrl,
                      maxLines: null,
                      minLines: 10,
                      textAlign: _textAlign,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: _fontSize,
                        height: 1.75,
                        color: textColor,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Write from the heart...',
                        hintStyle: TextStyle(color: subtextColor.withValues(alpha: 0.5), fontFamily: _fontFamily),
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
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '$words words',
                          style: TextStyle(fontSize: 11, color: subtextColor),
                        ),
                        GestureDetector(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _sealedUntilDate ?? DateTime.now().add(const Duration(days: 1)),
                              firstDate: DateTime.now().add(const Duration(days: 1)),
                              lastDate: DateTime.now().add(const Duration(days: 3650)),
                            );
                            if (picked != null && mounted) {
                              setState(() => _sealedUntilDate = picked);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: subtextColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _sealedUntilDate == null
                                  ? '🔓 Open immediately'
                                  : '🔒 Sealed until ${_sealedUntilDate!.toIso8601String().split('T').first}',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: textColor),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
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
    required bool isPaperDark,
    required Color paperBg,
    required Color textColor,
    required Color subtextColor,
  }) {
    final sealColor = _getSealColor(letter.sealType);
    final dateStr = letter.writtenDate.split('T').first;
    final doc = letter.richDocument;

    return Container(
      color: paperBg,
      child: Stack(
        children: [
          Positioned(
            top: 0,
            bottom: 0,
            left: 0,
            width: 14,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withOpacity(isPaperDark ? 0.30 : 0.06),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(28, 18, 26, 44),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'CHAPTER ${_toRoman(chapterNum)}',
                          style: TextStyle(
                            fontFamily: 'Georgia',
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.6,
                            color: sealColor,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            color: sealColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            letter.category.toUpperCase(),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.7,
                              color: sealColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      letter.title,
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      dateStr,
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        color: subtextColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: Divider(color: subtextColor.withOpacity(0.18), thickness: 1)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text('✦ ⋆⋅♥⋅⋆ ✦', style: TextStyle(fontSize: 11, color: sealColor.withOpacity(0.8))),
                        ),
                        Expanded(child: Divider(color: subtextColor.withOpacity(0.18), thickness: 1)),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _buildRichLetterBody(
                      doc: doc,
                      textColor: textColor,
                      isPaperDark: isPaperDark,
                    ),
                    if (letter.voiceUrl != null && letter.voiceUrl!.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      SanctuaryVoicePlayer(
                        id: 'letter_${letter.id}',
                        audioUrl: letter.voiceUrl!,
                        isDark: isPaperDark,
                      ),
                    ],
                    const SizedBox(height: 30),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton.icon(
                          onPressed: () => showMemoryCommentsSheet(
                            context: context,
                            spaceId: widget.spaceId,
                            targetId: letter.id,
                            targetTitle: letter.title,
                            targetType: 'letter',
                          ),
                          icon: Icon(Icons.chat_bubble_outline_rounded, size: 16, color: sealColor),
                          label: Text(
                            context.watch<MemoriesProvider>().commentsFor(letter.id).isEmpty
                                ? 'Comment'
                                : 'Comments (${context.watch<MemoriesProvider>().commentsFor(letter.id).length})',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: sealColor),
                          ),
                        ),
                        Text(
                          '— Yours, ${letter.authorName}',
                          style: TextStyle(
                            fontFamily: doc.fontFamily,
                            fontSize: 14,
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.w600,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                  ],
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
