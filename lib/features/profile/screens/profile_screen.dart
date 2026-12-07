import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/liquid_glass/liquid_glass_background.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/stage_provider.dart';
import '../../../providers/vault_provider.dart';
import '../../../providers/memories_provider.dart';
import '../../../providers/world_provider.dart';
import '../../../providers/audio_provider.dart';
import '../../../core/services/media_upload_service.dart';
import '../../../core/services/update_service.dart';
import '../../../core/widgets/update_dialog.dart';
import '../../auth/widgets/pairing_modal.dart';
import '../widgets/policy_dialogs.dart';
import 'support_bot_screen.dart';
import 'theme_picker_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _thoughtController;
  bool _isSaving = false;
  bool _isUploadingAvatar = false;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _nameController = TextEditingController(text: user?.nickname ?? '');
    _thoughtController = TextEditingController(text: user?.thought ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _thoughtController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadAvatar(ImageSource source) async {
    Navigator.pop(context); // close picker bottom sheet
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null) return;

      setState(() => _isUploadingAvatar = true);

      final file = File(picked.path);
      final result = await MediaUploadService.uploadFile(file, folder: 'avatars');

      if (!mounted) return;
      final authProvider = context.read<AuthProvider>();
      await authProvider.updateProfile(avatarUrl: result.url);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile picture updated ✦'),
          backgroundColor: AppColors.sage,
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update picture: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
      }
    }
  }

  void _showAvatarPickerSheet(bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Change Profile Photo',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkInk : AppColors.lightInk,
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: Icon(Icons.photo_library_outlined, color: Theme.of(context).colorScheme.primary),
                title: Text(
                  'Choose from Gallery',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? AppColors.darkInk : AppColors.lightInk,
                  ),
                ),
                onTap: () => _pickAndUploadAvatar(ImageSource.gallery),
              ),
              ListTile(
                leading: Icon(Icons.camera_alt_outlined, color: Theme.of(context).colorScheme.primary),
                title: Text(
                  'Take Photo with Camera',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? AppColors.darkInk : AppColors.lightInk,
                  ),
                ),
                onTap: () => _pickAndUploadAvatar(ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveProfile() async {
    final cleanName = _nameController.text.trim();
    final cleanThought = _thoughtController.text.trim();

    setState(() => _isSaving = true);
    final authProvider = context.read<AuthProvider>();
    await authProvider.updateProfile(
      nickname: cleanName.isEmpty ? 'Partner' : cleanName,
      thought: cleanThought,
    );
    setState(() => _isSaving = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Profile saved successfully ✦'),
          backgroundColor: Theme.of(context).colorScheme.primary,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _confirmLogout(BuildContext context, AuthProvider authProvider) {
    final isDark = context.read<ThemeProvider>().isDark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Log Out of Sanctuary?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkInk : AppColors.lightInk,
          ),
        ),
        content: Text(
          'Your sanctuary will remain secure. You can log back in anytime with your credentials.',
          style: TextStyle(
            fontSize: 12,
            color: isDark ? AppColors.darkSoft : AppColors.lightSoft,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: TextStyle(
                color: isDark ? AppColors.darkSoft : AppColors.lightSoft,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              Navigator.pop(context); // exit profile screen
              try { context.read<VaultProvider>().resetState(); } catch (_) {}
              try { context.read<MemoriesProvider>().resetState(); } catch (_) {}
              try { context.read<StageProvider>().resetState(); } catch (_) {}
              try { context.read<WorldProvider>().resetState(); } catch (_) {}
              try { context.read<AudioProvider>().resetState(); } catch (_) {}
              await authProvider.signOut();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final isDark = themeProvider.isDark;
    final palette = themeProvider.currentPalette;
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.user;
    final partner = authProvider.partner;
    final space = authProvider.space;

    final bg = Colors.transparent;
    final surface = isDark
        ? palette.cardBackground.withOpacity(0.78)
        : Colors.white.withOpacity(0.85);
    final ink = isDark ? palette.primaryText : palette.primaryText;
    final soft = isDark ? palette.secondaryText : palette.secondaryText;
    final cardBg = isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.04);
    final border = isDark ? Colors.white.withOpacity(0.12) : Colors.black.withOpacity(0.08);

    final avatarUrl = user?.avatarUrl;
    final initial = (user?.nickname.isNotEmpty ?? false)
        ? user!.nickname.substring(0, 1).toUpperCase()
        : '✦';

    final systemOverlay = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: isDark ? palette.canvasBackground : Colors.white,
      systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemOverlay,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: LiquidGlassBackground(
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Top Custom Seamless Header (Apple Liquid Glass pill navigation)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          Navigator.pop(context);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isDark
                                ? Colors.white.withOpacity(0.10)
                                : Colors.black.withOpacity(0.05),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withOpacity(0.12)
                                  : Colors.black.withOpacity(0.08),
                              width: 0.8,
                            ),
                          ),
                          child: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 16,
                            color: ink,
                          ),
                        ),
                      ),
                      Text(
                        'Your Sanctuary Profile',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: -0.2,
                          color: ink,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _confirmLogout(context, authProvider),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: Colors.redAccent.withOpacity(isDark ? 0.16 : 0.08),
                            border: Border.all(
                              color: Colors.redAccent.withOpacity(0.28),
                              width: 0.8,
                            ),
                          ),
                          child: const Text(
                            'Log out',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.redAccent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Scrollable Profile Sections
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // 1. Large Profile Avatar with Camera Badge
              Center(
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.sage, width: 2.0),
                      ),
                      child: ClipOval(
                        child: _isUploadingAvatar
                            ? const Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: AppColors.sage,
                                ),
                              )
                            : (avatarUrl != null && avatarUrl.isNotEmpty)
                                ? CachedNetworkImage(
                                    imageUrl: avatarUrl,
                                    fit: BoxFit.cover,
                                    placeholder: (_, __) => Container(
                                      color: cardBg,
                                      child: const Center(
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.sage,
                                        ),
                                      ),
                                    ),
                                    errorWidget: (_, __, ___) => _buildAvatarFallback(initial),
                                  )
                                : _buildAvatarFallback(initial),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _showAvatarPickerSheet(isDark),
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: AppColors.sage,
                          shape: BoxShape.circle,
                          border: Border.all(color: bg, width: 1.5),
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          size: 15,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                user?.nickname ?? 'Partner',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: ink,
                ),
              ),
              Text(
                user?.email ?? '',
                style: TextStyle(fontSize: 11, color: soft),
              ),
              const SizedBox(height: 20),

              // 2. Profile Edit Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Your Nickname',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: soft,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _nameController,
                      style: TextStyle(fontSize: 13, color: ink),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: cardBg,
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    Text(
                      'Personal Note / Thought Bubble',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: soft,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _thoughtController,
                      maxLines: 2,
                      style: TextStyle(fontSize: 13, color: ink),
                      decoration: InputDecoration(
                        hintText: 'e.g. Thinking of you 🌿 or on my way...',
                        hintStyle: TextStyle(fontSize: 12, color: soft),
                        filled: true,
                        fillColor: cardBg,
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _saveProfile,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.sage,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Save Profile ✦',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Space Connection Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.link_rounded, color: AppColors.sage, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          'Shared Sanctuary Space',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (partner != null) ...[
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.sage.withValues(alpha: 0.16),
                              border: Border.all(color: AppColors.sage.withValues(alpha: 0.45), width: 1.0),
                            ),
                            child: ClipOval(
                              child: (partner.avatarUrl != null &&
                                      partner.avatarUrl!.isNotEmpty)
                                  ? CachedNetworkImage(
                                      imageUrl: partner.avatarUrl!,
                                      fit: BoxFit.cover,
                                    )
                                  : Center(
                                      child: Text(
                                        partner.nickname.isNotEmpty
                                            ? partner.nickname[0].toUpperCase()
                                            : 'P',
                                        style: TextStyle(
                                          color: isDark ? Colors.white : AppColors.sage,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  partner.nickname,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: ink,
                                  ),
                                ),
                                Text(
                                  'Paired in sanctuary ✦',
                                  style: TextStyle(fontSize: 11, color: AppColors.sage),
                                ),
                              ],
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => _confirmDisconnectPartner(context, authProvider, partner.nickname),
                            icon: const Icon(Icons.link_off_rounded, size: 14, color: AppColors.terra),
                            label: const Text(
                              'Disconnect',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.terra,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      Text(
                        'Not paired with a partner yet. Share your Pair Code to connect.',
                        style: TextStyle(fontSize: 11.5, color: soft),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () => PairingModal.show(context),
                        icon: const Icon(Icons.favorite_border_rounded, size: 15, color: AppColors.sage),
                        label: const Text(
                          'Enter Partner\'s Pair Code ✦',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.sage,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: AppColors.sage.withOpacity(0.5)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        ),
                      ),
                    ],
                    if (space != null && space.pairCode.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Text(
                              'Pair Code: ',
                              style: TextStyle(fontSize: 11, color: soft),
                            ),
                            Text(
                              space!.pairCode,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                                color: ink,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              icon: const Icon(Icons.copy_rounded, size: 16),
                              color: AppColors.sage,
                              tooltip: 'Copy Pair Code',
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: space.pairCode));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Pair Code copied to clipboard ✦'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 4. Sanctuary Concierge & Support Bot (Help)
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SupportBotScreen()),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurface
                        : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.sage.withOpacity(0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.sage,
                        ),
                        child: const Center(
                          child: Text('🌿', style: TextStyle(fontSize: 22)),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Sanctuary Concierge & Help',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: ink,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.sage,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    '24/7',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Chat with our assistant for complaints, bug reports, or feature ideas.',
                              style: TextStyle(fontSize: 11, color: soft),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.arrow_forward_ios_rounded, size: 14, color: soft),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 4b. Shared Living Theme Selector (Realtime Couple Theme)
              Consumer<ThemeProvider>(
                builder: (context, theme, _) {
                  return GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ThemePickerScreen()),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: theme.currentPalette.accentColor.withValues(alpha: 0.18),
                              border: Border.all(
                                color: theme.currentPalette.accentColor.withValues(alpha: 0.45),
                                width: 1.0,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                theme.currentTheme.emoji,
                                style: const TextStyle(fontSize: 20),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Shared Living Theme',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: ink,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.terra.withOpacity(0.15),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        'LIVE',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.terra,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${theme.currentTheme.name} · Syncs with partner in real-time',
                                  style: TextStyle(fontSize: 11, color: soft),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.arrow_forward_ios_rounded, size: 14, color: soft),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // 4b. Permissions & Location Sharing (Moved from World)
              Consumer<WorldProvider>(
                builder: (context, worldProvider, _) {
                  final spaceId = authProvider.effectiveSpaceId ?? '';
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.security_rounded, color: AppColors.sage, size: 18),
                            const SizedBox(width: 8),
                            Text(
                              'Permissions & Location Sharing',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: ink,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Mutual Location Tether',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: ink,
                                    ),
                                  ),
                                  Text(
                                    worldProvider.isSharing
                                        ? 'Live location is shared with your partner'
                                        : 'Paused — solo map mode active',
                                    style: TextStyle(fontSize: 11, color: soft),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: worldProvider.isSharing,
                              activeColor: AppColors.sage,
                              onChanged: (_) {
                                if (user != null && spaceId.isNotEmpty) {
                                  worldProvider.toggleSharing(
                                    spaceId: spaceId,
                                    currentUserId: user.id,
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => Geolocator.openAppSettings(),
                                icon: const Icon(Icons.tune_rounded, size: 15),
                                label: const Text('App Permissions', style: TextStyle(fontSize: 12)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  if (spaceId.isNotEmpty) {
                                    worldProvider.clearLocationHistory(spaceId);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Location history cleared'),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.delete_sweep_outlined, size: 15),
                                label: const Text('Clear History', style: TextStyle(fontSize: 12)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // 5. Legal & Policies Section
              Container(
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Column(
                  children: [
                    _buildSettingsTile(
                      icon: Icons.shield_outlined,
                      title: 'Privacy Policy',
                      subtitle: 'Couple data ownership & zero tracking guarantee',
                      ink: ink,
                      soft: soft,
                      onTap: () => PolicyDialogs.showPrivacyPolicy(context),
                    ),
                    Divider(height: 1, color: border, indent: 50),
                    _buildSettingsTile(
                      icon: Icons.gavel_outlined,
                      title: 'Terms of Service',
                      subtitle: 'Peaceful sanctuary usage & etiquette',
                      ink: ink,
                      soft: soft,
                      onTap: () => PolicyDialogs.showTermsOfService(context),
                    ),
                    Divider(height: 1, color: border, indent: 50),
                    _buildSettingsTile(
                      icon: Icons.info_outline_rounded,
                      title: 'About Pages of Us',
                      subtitle: 'Version ${UpdateService.currentVersion} (Native Flutter Edition)',
                      ink: ink,
                      soft: soft,
                      onTap: () => PolicyDialogs.showAbout(context),
                    ),
                    Divider(height: 1, color: border, indent: 50),
                    _buildSettingsTile(
                      icon: Icons.system_update_rounded,
                      title: 'Check for Updates',
                      subtitle: 'Get latest features & fixes directly',
                      ink: ink,
                      soft: soft,
                      onTap: () async {
                        final update = await UpdateService.checkLatestRelease();
                        if (!context.mounted) return;
                        if (update != null) {
                          showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (_) => UpdateDialog(updateInfo: update),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('You are on the latest version of Pages of Us ✨'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    ],
  ),
),
),
),
);
}

  Widget _buildAvatarFallback(String initial) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.sage.withValues(alpha: 0.2),
      ),
      child: Center(
        child: Text(
          initial,
          style: const TextStyle(
            fontSize: 36,
            fontWeight: FontWeight.bold,
            color: AppColors.sage,
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color ink,
    required Color soft,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: AppColors.sage, size: 22),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 10.5, color: soft),
      ),
      trailing: Icon(Icons.arrow_forward_ios_rounded, size: 12, color: soft),
      onTap: onTap,
    );
  }

  void _confirmDisconnectPartner(BuildContext context, AuthProvider authProvider, String partnerName) {
    final isDark = context.read<ThemeProvider>().isDark;
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.link_off_rounded, color: AppColors.terra, size: 22),
              const SizedBox(width: 8),
              Text(
                'Disconnect Partner?',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : AppColors.lightInk,
                ),
              ),
            ],
          ),
          content: Text(
            'Are you sure you want to disconnect from $partnerName? Both of you will return to your own private sanctuaries, and you can reconnect anytime.',
            style: TextStyle(
              fontSize: 13,
              color: isDark ? AppColors.darkSoft : AppColors.lightSoft,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text(
                'Cancel',
                style: TextStyle(color: isDark ? Colors.white70 : AppColors.lightSoft),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.terra,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                Navigator.pop(dialogCtx);
                final success = await authProvider.disconnectPartner();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        success
                            ? 'Disconnected from $partnerName. Your personal sanctuary is ready 🌿'
                            : 'Failed to disconnect. Please check connection and try again.',
                      ),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              child: const Text('Disconnect', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }
}
