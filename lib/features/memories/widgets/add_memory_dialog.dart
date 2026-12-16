import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/author_identity.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/memories_provider.dart';
import '../../../widgets/editorial_ui.dart';
import '../../../widgets/sanctuary_voice_player.dart';

enum AddMemoryType { none, photo, video, voice }

class AddMemoryDialog extends StatefulWidget {
  final String spaceId;
  final String currentUserId;
  final String userNickname;
  final MemoriesProvider memoriesProvider;

  const AddMemoryDialog({
    super.key,
    required this.spaceId,
    required this.currentUserId,
    required this.userNickname,
    required this.memoriesProvider,
  });

  static void show(
    BuildContext context, {
    required String spaceId,
    required String currentUserId,
    required String userNickname,
    required MemoriesProvider memoriesProvider,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddMemoryDialog(
          spaceId: spaceId,
          currentUserId: currentUserId,
          userNickname: userNickname,
          memoriesProvider: memoriesProvider,
        ),
      ),
    );
  }

  @override
  State<AddMemoryDialog> createState() => _AddMemoryDialogState();
}

class _AddMemoryDialogState extends State<AddMemoryDialog> {
  AddMemoryType _selectedType = AddMemoryType.none;
  final ImagePicker _picker = ImagePicker();
  final AudioRecorder _audioRecorder = AudioRecorder();

  File? _selectedMediaFile;
  final List<File> _selectedPhotoFiles = [];
  File? _selectedCoverFile;
  File? _recordedAudioFile;
  bool _isRecording = false;
  int _recordDurationSeconds = 0;
  Timer? _recordTimer;

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _captionController = TextEditingController();
  bool _isUploading = false;
  double _uploadProgress = 0.0;

  @override
  void dispose() {
    _recordTimer?.cancel();
    if (_isRecording) {
      _audioRecorder.stop().catchError((_) => null);
    }
    _audioRecorder.dispose();
    _titleController.dispose();
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final List<XFile> files = await _picker.pickMultiImage(
        maxWidth: 1920,
        imageQuality: 85,
      );
      if (files.isNotEmpty && mounted) {
        setState(() {
          for (final f in files) {
            if (_selectedPhotoFiles.length >= 10) break;
            if (!_selectedPhotoFiles.any((existing) => existing.path == f.path)) {
              _selectedPhotoFiles.add(File(f.path));
            }
          }
          _selectedMediaFile =
              _selectedPhotoFiles.isNotEmpty ? _selectedPhotoFiles.first : null;
        });
      }
    } catch (_) {}
  }

  Future<void> _pickVideo() async {
    try {
      final XFile? file = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 15),
      );
      if (file != null) {
        setState(() => _selectedMediaFile = File(file.path));
      }
    } catch (_) {}
  }

  String? _pickedAudioFileName;

  Future<void> _pickCoverImage() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1280,
        imageQuality: 88,
      );
      if (file != null) {
        setState(() => _selectedCoverFile = File(file.path));
      }
    } catch (_) {}
  }

  Future<void> _pickAudioFile() async {
    try {
      if (_isRecording) {
        await _stopAudioRecording();
      }
      final result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
      );
      final pickedPath = result?.files.single.path;
      if (pickedPath != null && pickedPath.isNotEmpty) {
        setState(() {
          _recordedAudioFile = File(pickedPath);
          _pickedAudioFileName = result!.files.single.name;
          _recordDurationSeconds = 0;
        });
      }
    } catch (_) {}
  }

  Future<void> _startAudioRecording({int maxSeconds = 30}) async {
    try {
      if (await _audioRecorder.hasPermission()) {
        final tempDir = await getTemporaryDirectory();
        final path = '${tempDir.path}/whisper_${DateTime.now().millisecondsSinceEpoch}.m4a';

        await _audioRecorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc),
          path: path,
        );

        setState(() {
          _isRecording = true;
          _recordDurationSeconds = 0;
          _pickedAudioFileName = null;
        });

        _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
          setState(() => _recordDurationSeconds++);
          if (_recordDurationSeconds >= maxSeconds) {
            await _stopAudioRecording();
          }
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please grant microphone permission in Settings to record voice notes.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _stopAudioRecording() async {
    try {
      _recordTimer?.cancel();
      final path = await _audioRecorder.stop();
      if (path != null) {
        setState(() {
          _isRecording = false;
          _recordedAudioFile = File(path);
        });
      }
    } catch (_) {
      setState(() => _isRecording = false);
    }
  }

  Future<void> _submitMemory() async {
    if (_isRecording) {
      await _stopAudioRecording();
    }
    if (_titleController.text.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add a title for this memory.')),
      );
      return;
    }
    if (_selectedMediaFile == null &&
        _selectedPhotoFiles.isEmpty &&
        _recordedAudioFile == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please attach a photo, video, or voice whisper first.')),
      );
      return;
    }

    if (widget.memoriesProvider.isUploadingMemory) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Another memory is currently uploading in the background.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Launch upload in MemoriesProvider so closing this sheet or backgrounding
    // the app keeps compression + upload running with live notification progress.
    unawaited(
      widget.memoriesProvider.startBackgroundMemoryUpload(
        spaceId: widget.spaceId,
        title: _titleController.text.trim(),
        caption: _captionController.text.trim(),
        author: AuthorIdentity.formatAuthorToken(
          userId: widget.currentUserId,
          userNickname: widget.userNickname,
        ),
        currentUserId: widget.currentUserId,
        mediaFile: _selectedMediaFile,
        mediaFiles: _selectedType == AddMemoryType.photo
            ? List<File>.from(_selectedPhotoFiles)
            : const [],
        coverFile: _selectedCoverFile,
        audioFile: _recordedAudioFile,
        isStandaloneVoice: _selectedType == AddMemoryType.voice,
      ),
    );

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Uploading in background — progress shown in Library & notifications ✦'),
          behavior: SnackBarBehavior.floating,
        ),
      );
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
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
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
                      'New Sanctuary Memory',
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
                child: _selectedType == AddMemoryType.none
                    ? SingleChildScrollView(child: _buildTypeChooser(isDark))
                    : _buildMemoryForm(isDark),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypeChooser(bool isDark) {
    final palette = context.read<ThemeProvider>().currentPalette;
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: palette.mutedTrackColor(isDark),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text(
            'NEW SANCTUARY MEMORY',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
              color: palette.accentColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'What would you like to keep?',
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: palette.primaryText,
            ),
          ),
          const SizedBox(height: 20),

          // Option 1: Photo + 30s voice whisper
          _buildOptionCard(
            title: 'Photo Memory',
            subtitle: 'Upload photo with optional 30s voice whisper',
            icon: Icons.photo_library_outlined,
            color: palette.accentColor,
            isDark: isDark,
            onTap: () {
              setState(() => _selectedType = AddMemoryType.photo);
              _pickImage();
            },
          ),
          const SizedBox(height: 12),

          // Option 2: Video Moment with caption
          _buildOptionCard(
            title: 'Video Moment',
            subtitle: 'Upload memorable clip from Google Photos or files',
            icon: Icons.videocam_outlined,
            color: palette.iconColor,
            isDark: isDark,
            onTap: () {
              setState(() => _selectedType = AddMemoryType.video);
              _pickVideo();
            },
          ),
          const SizedBox(height: 12),

          // Option 3: Voice Message only with caption
          _buildOptionCard(
            title: 'Voice Message',
            subtitle: 'Record an audio whisper directly or attach voice note',
            icon: Icons.mic_none_outlined,
            color: palette.primaryText,
            isDark: isDark,
            onTap: () {
              setState(() => _selectedType = AddMemoryType.voice);
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildOptionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkInk : AppColors.lightInk,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? AppColors.darkSoft : AppColors.lightSoft,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: isDark ? AppColors.darkSoft : AppColors.lightSoft,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMemoryForm(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, size: 20),
                onPressed: () => setState(() => _selectedType = AddMemoryType.none),
              ),
              Text(
                _selectedType == AddMemoryType.photo
                    ? 'Photo Memory'
                    : _selectedType == AddMemoryType.video
                        ? 'Video Moment'
                        : 'Voice Message',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkInk : AppColors.lightInk,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Media Preview / Picker Box
          if (_selectedType == AddMemoryType.photo) ...[
            if (_selectedPhotoFiles.isEmpty)
              GestureDetector(
                onTap: _pickImage,
                child: Container(
                  height: 160,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightCard,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.add_photo_alternate, size: 36, color: AppColors.sage),
                      const SizedBox(height: 8),
                      Text(
                        'Choose Photo(s) from Gallery',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: isDark ? AppColors.darkInk : AppColors.lightInk,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Select 1 or multiple photos for this memory',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? AppColors.darkSoft : AppColors.lightSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              SizedBox(
                height: 152,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _selectedPhotoFiles.length + (_selectedPhotoFiles.length < 10 ? 1 : 0),
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, idx) {
                    if (idx == _selectedPhotoFiles.length) {
                      return GestureDetector(
                        onTap: _pickImage,
                        child: Container(
                          width: 110,
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.darkCard : AppColors.lightCard,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.add_photo_alternate_outlined, size: 28, color: AppColors.sage),
                              const SizedBox(height: 6),
                              Text(
                                'Add More\n(${_selectedPhotoFiles.length}/10)',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? AppColors.darkSoft : AppColors.lightSoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    final file = _selectedPhotoFiles[idx];
                    return Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.file(
                            file,
                            width: 132,
                            height: 152,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: 6,
                          left: 6,
                          child: GestureDetector(
                            onTap: idx == 0
                                ? null
                                : () {
                                    HapticFeedback.selectionClick();
                                    setState(() {
                                      final picked = _selectedPhotoFiles.removeAt(idx);
                                      _selectedPhotoFiles.insert(0, picked);
                                      _selectedMediaFile = _selectedPhotoFiles.first;
                                    });
                                  },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: idx == 0
                                    ? AppColors.terra.withValues(alpha: 0.88)
                                    : Colors.black.withValues(alpha: 0.62),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                idx == 0 ? 'Cover ★' : '${idx + 1} · Set Cover',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 6,
                          right: 6,
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _selectedPhotoFiles.removeAt(idx);
                                _selectedMediaFile = _selectedPhotoFiles.isNotEmpty
                                    ? _selectedPhotoFiles.first
                                    : null;
                              });
                            },
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.68),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.close_rounded, color: Colors.white, size: 15),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            const SizedBox(height: 12),

            // Optional 30s Voice Whisper Recorder
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      IconButton(
                        icon: Icon(
                          _isRecording ? Icons.stop_circle : Icons.mic,
                          color: _isRecording ? Colors.redAccent : AppColors.terra,
                          size: 28,
                        ),
                        onPressed: _isRecording ? _stopAudioRecording : () => _startAudioRecording(maxSeconds: 30),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isRecording
                                  ? 'Recording... ($_recordDurationSeconds / 30s)'
                                  : (_recordedAudioFile != null ? 'Voice Whisper Attached ✦' : 'Optional: Record 30s Voice Whisper'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _isRecording ? Colors.redAccent : (isDark ? AppColors.darkInk : AppColors.lightInk),
                              ),
                            ),
                            Text(
                              'Plays via "Listen Voice Whisper" on this card',
                              style: TextStyle(fontSize: 10, color: isDark ? AppColors.darkSoft : AppColors.lightSoft),
                            ),
                          ],
                        ),
                      ),
                      if (_recordedAudioFile != null && !_isRecording)
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setState(() => _recordedAudioFile = null),
                        ),
                    ],
                  ),
                  if (_recordedAudioFile != null && !_isRecording) ...[
                    const SizedBox(height: 8),
                    SanctuaryVoicePlayer(
                      id: 'preview_attached_whisper',
                      audioUrl: _recordedAudioFile!.path,
                      durationSeconds: _recordDurationSeconds > 0 ? _recordDurationSeconds : null,
                      isDark: isDark,
                    ),
                  ],
                ],
              ),
            ),
          ],

          if (_selectedType == AddMemoryType.video) ...[
            GestureDetector(
              onTap: _pickVideo,
              child: Container(
                height: 150,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : AppColors.lightCard,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _selectedMediaFile != null ? Icons.check_circle : Icons.video_library,
                      size: 36,
                      color: _selectedMediaFile != null ? AppColors.sage : AppColors.terra,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _selectedMediaFile != null
                          ? 'Video Attached 🎬 (Tap to change)'
                          : 'Select Video from Files / Gallery',
                      style: TextStyle(fontSize: 12, color: isDark ? AppColors.darkInk : AppColors.lightInk),
                    ),
                  ],
                ),
              ),
            ),
          ],

          if (_selectedType == AddMemoryType.voice) ...[
            Container(
              padding: const EdgeInsets.all(20),
              width: double.infinity,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _isRecording ? _stopAudioRecording : () => _startAudioRecording(maxSeconds: 180),
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isRecording ? Colors.redAccent : AppColors.sage,
                        border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1.0),
                      ),
                      child: Icon(
                        _isRecording ? Icons.stop : Icons.mic,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _isRecording
                        ? 'Recording voice note... ($_recordDurationSeconds s)'
                        : (_recordedAudioFile != null
                            ? (_pickedAudioFileName != null
                                ? 'Audio Selected: $_pickedAudioFileName ✦'
                                : 'Voice Message Recorded ✦')
                            : 'Tap mic to record live'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: _isRecording ? Colors.redAccent : (isDark ? AppColors.darkInk : AppColors.lightInk),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Plays in the upper sanctuary audio track',
                    style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkSoft : AppColors.lightSoft),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _pickAudioFile,
                    icon: const Icon(Icons.audio_file_outlined, size: 17),
                    label: const Text(
                      'Upload Audio from Files or Drive',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.sage,
                      side: BorderSide(color: AppColors.sage.withValues(alpha: 0.55)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    ),
                  ),
                  if (_recordedAudioFile != null && !_isRecording) ...[
                    const SizedBox(height: 14),
                    SanctuaryVoicePlayer(
                      id: 'preview_standalone_voice',
                      audioUrl: _recordedAudioFile!.path,
                      durationSeconds: _recordDurationSeconds > 0 ? _recordDurationSeconds : null,
                      isDark: isDark,
                    ),
                  ],
                ],
              ),
            ),
          ],

          if (_selectedType != AddMemoryType.none) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: _pickCoverImage,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : AppColors.lightCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                child: Row(
                  children: [
                    if (_selectedCoverFile != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          _selectedCoverFile!,
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                        ),
                      )
                    else
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.terra.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.image_outlined, color: AppColors.terra, size: 22),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _selectedCoverFile != null
                                ? (_selectedType == AddMemoryType.voice
                                    ? 'Custom Voice Cover Selected ✨'
                                    : 'Custom Video Cover Selected ✨')
                                : 'Add Custom Cover Image (Optional)',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: isDark ? AppColors.darkInk : AppColors.lightInk,
                            ),
                          ),
                          Text(
                            _selectedType == AddMemoryType.voice
                                ? 'Choose cover art to display on your voice card'
                                : 'Replace the auto-grabbed video frame with any photo',
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? AppColors.darkSoft : AppColors.lightSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_selectedCoverFile != null)
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () => setState(() => _selectedCoverFile = null),
                      )
                    else
                      const Icon(Icons.add_photo_alternate_outlined, size: 18, color: AppColors.terra),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Title
          TextField(
            controller: _titleController,
            decoration: InputDecoration(
              labelText: 'Title',
              hintText: _selectedType == AddMemoryType.voice
                  ? 'e.g. Good morning my love...'
                  : _selectedType == AddMemoryType.video
                      ? 'e.g. Cooking together...'
                      : 'e.g. Our cozy cafe date...',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 12),

          // Caption
          TextField(
            controller: _captionController,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'Caption / Sweet note',
              hintText: 'Write a few sweet words to remember this moment...',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 18),

          if (_isUploading) ...[
            Builder(
              builder: (context) {
                final palette = context.read<ThemeProvider>().currentPalette;
                final pct = (_uploadProgress * 100).clamp(0, 100).toInt();
                return Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: _uploadProgress > 0 ? _uploadProgress : null,
                        minHeight: 6,
                        color: palette.accentColor,
                        backgroundColor: palette.mutedTrackColor(isDark),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Preserving to sanctuary... ($pct%)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.accentColor,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                );
              },
            ),
          ],

          Builder(
            builder: (context) {
              final palette = context.read<ThemeProvider>().currentPalette;
              return SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: palette.accentColor,
                    foregroundColor: palette.onAccentText,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _isUploading ? null : _submitMemory,
                  child: const Text(
                    'Preserve to Sanctuary ✦',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
