import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/update_service.dart';

class UpdateDialog extends StatefulWidget {
  final UpdateInfo updateInfo;

  const UpdateDialog({super.key, required this.updateInfo});

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  bool _isDownloading = false;
  double _progress = 0.0;
  int _downloaded = 0;
  int _total = 0;
  String? _error;

  Future<void> _startUpdate() async {
    setState(() {
      _isDownloading = true;
      _error = null;
    });

    try {
      await UpdateService.downloadAndInstall(
        downloadUrl: widget.updateInfo.apkDownloadUrl,
        onProgress: (progress, downloaded, total) {
          if (mounted) {
            setState(() {
              _progress = progress;
              _downloaded = downloaded;
              _total = total;
            });
          }
        },
      );
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString().replaceFirst('Exception: ', '').trim();
        setState(() {
          _isDownloading = false;
          _error = msg.isNotEmpty ? msg : 'Update failed. Please try opening in browser.';
        });
      }
    }
  }

  String _formatMb(int bytes) {
    return (bytes / (1024 * 1024)).toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isDownloading,
      child: Dialog(
        backgroundColor: const Color(0xFF1E202B), // Deep slate matching Echo Music
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Top Pill Badge: "Update available"
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF383B4E),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.refresh_rounded, color: Color(0xFFC7D2FE), size: 14),
                    SizedBox(width: 6),
                    Text(
                      'Update available',
                      style: TextStyle(
                        color: Color(0xFFC7D2FE),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Title: "Version vX.X.X is available"
              Text(
                'Version ${widget.updateInfo.version} is available',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 18),

              // 3. Scrollable Changelog Card
              Flexible(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFF161720),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Changelog',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _buildFormattedChangelog(widget.updateInfo.changelog),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // 4. Download Progress State vs Action Buttons
              if (_isDownloading) ...[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Downloading update...',
                          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${(_progress * 100).toInt()}% (${_formatMb(_downloaded)} / ${_formatMb(_total)} MB)',
                          style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _progress > 0 ? _progress : null,
                        minHeight: 6,
                        backgroundColor: const Color(0xFF2E3245),
                        valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF818CF8)),
                      ),
                    ),
                  ],
                ),
              ] else if (_error != null) ...[
                Text(
                  _error!,
                  style: const TextStyle(color: Color(0xFFF87171), fontSize: 12),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Dismiss', style: TextStyle(color: Color(0xFF94A3B8))),
                    ),
                    const SizedBox(width: 6),
                    TextButton(
                      onPressed: () async {
                        final uri = Uri.tryParse(widget.updateInfo.apkDownloadUrl);
                        if (uri != null) {
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        }
                      },
                      child: const Text('Browser', style: TextStyle(color: Color(0xFF818CF8))),
                    ),
                    const SizedBox(width: 6),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4F46E5),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _startUpdate,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ] else ...[
                // Normal Action Buttons: "Next time" | "Update"
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () async {
                        try {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setString('dismissed_update_version', widget.updateInfo.version);
                          await prefs.setInt('last_update_prompt_timestamp', DateTime.now().millisecondsSinceEpoch);
                        } catch (_) {}
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: const Text(
                        'Next time',
                        style: TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE2E8F0),
                        foregroundColor: const Color(0xFF0F172A),
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        elevation: 0,
                      ),
                      onPressed: _startUpdate,
                      child: const Text(
                        'Update',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

  Widget _buildFormattedChangelog(String rawChangelog) {
    final lines = rawChangelog.split('\n');
    final cleanWidgets = <Widget>[];
    bool skipSection = false;

    for (final rawLine in lines) {
      var line = rawLine.trim();

      // Filter out technical certificate/signing fingerprints and setup guides
      if (line.contains('SHA-1') ||
          line.contains('SHA-256') ||
          line.contains('Signing Certificate') ||
          line.contains('Application ID') ||
          line.contains('Firebase Console') ||
          line.contains('Add fingerprint') ||
          line.contains('Code 10') ||
          line.toLowerCase().contains('keystore')) {
        continue;
      }

      if (line.startsWith('#### 🔑') || line.contains('Google Sign-In Setup')) {
        skipSection = true;
        continue;
      }
      if (skipSection) {
        if (line.startsWith('###') || line.startsWith('##') || line.startsWith('✨')) {
          skipSection = false;
        } else {
          continue;
        }
      }

      if (line.isEmpty) {
        cleanWidgets.add(const SizedBox(height: 5));
        continue;
      }

      // Section Headings (e.g. "### 🌿 ...", "✨ What's New...")
      if (line.startsWith('###') || line.startsWith('##') || line.startsWith('#')) {
        line = line.replaceAll(RegExp(r'^#+\s*'), '').trim();
        line = line.replaceAll('**', '');
        cleanWidgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              line,
              style: const TextStyle(
                color: Color(0xFFC7D2FE),
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.2,
              ),
            ),
          ),
        );
        continue;
      }

      // Bullet points (e.g. "- **Title**: Description" or "• Description")
      if (line.startsWith('-') || line.startsWith('•') || line.startsWith('*')) {
        line = line.replaceFirst(RegExp(r'^[-•*]\s*'), '').trim();

        // Check if there is a bold title prefix (e.g. "**Title**: Description")
        final parts = line.split('**:');
        if (parts.length == 2 && parts[0].startsWith('**')) {
          final title = parts[0].replaceAll('**', '').trim();
          final desc = parts[1].replaceAll('**', '').trim();

          cleanWidgets.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2.5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 6, right: 8),
                    child: Icon(Icons.circle, size: 4.5, color: Color(0xFF818CF8)),
                  ),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.85),
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                        children: [
                          TextSpan(
                            text: '$title: ',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          TextSpan(text: desc),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          continue;
        }

        line = line.replaceAll('**', '').trim();
        cleanWidgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2.5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 6, right: 8),
                  child: Icon(Icons.circle, size: 4.5, color: Color(0xFF818CF8)),
                ),
                Expanded(
                  child: Text(
                    line,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.85),
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      // Normal text line
      line = line.replaceAll('**', '').trim();
      cleanWidgets.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(
            line,
            style: TextStyle(
              color: Colors.white.withOpacity(0.75),
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
        ),
      );
    }

    if (cleanWidgets.isEmpty) {
      return Text(
        'Fresh features, bug fixes, and performance improvements for your couple sanctuary ✦',
        style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 13, height: 1.4),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: cleanWidgets,
    );
  }
}
