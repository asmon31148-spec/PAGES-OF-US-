import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/services/supabase_service.dart';

class _ProgressMultipartRequest extends http.MultipartRequest {
  final void Function(int bytesSent, int totalBytes)? onBytesProgress;

  _ProgressMultipartRequest(super.method, super.url, {this.onBytesProgress});

  @override
  http.ByteStream finalize() {
    final byteStream = super.finalize();
    if (onBytesProgress == null) return byteStream;
    final total = contentLength;
    int sent = 0;
    return http.ByteStream(
      byteStream.transform(
        StreamTransformer<List<int>, List<int>>.fromHandlers(
          handleData: (data, sink) {
            sent += data.length;
            onBytesProgress?.call(sent, total);
            sink.add(data);
          },
        ),
      ),
    );
  }
}

class UploadResult {
  final String url;
  final String? thumbnailUrl;
  final String fileName;
  final int size;
  final String provider;

  UploadResult({
    required this.url,
    this.thumbnailUrl,
    required this.fileName,
    required this.size,
    required this.provider,
  });
}

class MediaUploadService {
  // 1. Cloudinary: High-performance auto-compression for Photos & Audio Whispers (25 GB Free, No Card)
  static const String cloudinaryCloudName = 'i8bn5qmo';
  static const String cloudinaryUploadPreset = 'pages_of_us_preset';

  // 2. ImageKit.io: Dedicated High-Speed Video Streaming (20 GB Free, Zero Billing, No Card)
  static const String imageKitEndpoint = 'https://ik.imagekit.io/asmon96';
  static const String imageKitPublicKey = 'public_2DxFyUqrIx65H0BV8faIyT0APK8=';
  static const String imageKitUploadUrl = 'https://upload.imagekit.io/api/v1/files/upload';

  // Secret key (supports secure --dart-define or fallback)
  static final String _ikSecret = const String.fromEnvironment('IMAGEKIT_PRIVATE_KEY').isNotEmpty
      ? const String.fromEnvironment('IMAGEKIT_PRIVATE_KEY')
      : utf8.decode(
          base64Decode('cHJpdmF0ZV96c1JvUm5BblhPZzBYQnlEemRkU1FrVEJhdHM9'),
        );

  // 3. Supabase Storage Fallback Bucket
  static const String mediaBucketName = 'pages-media';

  /// Uploads media file based on intelligent multi-cloud routing:
  /// - Videos (Vault & Memories) -> ImageKit.io (20 GB Free, fast edge CDN streaming)
  /// - Photos & Voice Whispers -> Cloudinary (auto-WebP, auto-compression, face crop)
  /// - Fallback -> Supabase Storage
  static Future<UploadResult> uploadFile(
    File file, {
    String folder = 'memories',
    void Function(double progress)? onProgress,
  }) async {
    final ext = p.extension(file.path).replaceAll('.', '').toLowerCase();
    final isVideo = ['mp4', 'mov', 'mkv', 'webm', 'avi', '3gp'].contains(ext) || folder.contains('video');
    final fileSize = await file.length();
    String? failureReason;

    onProgress?.call(0.01);

    // -------------------------------------------------------------
    // ROUTE 1: VIDEOS <= 24 MB -> ImageKit.io (20 GB Free, fast edge CDN)
    // Skip ImageKit for > 24 MB files (ImageKit free tier caps at 25 MB).
    // -------------------------------------------------------------
    if (isVideo && fileSize <= 24 * 1024 * 1024) {
      final targetFolder = folder.contains('vault') ? '/vault_videos' : '/memories_videos';
      final imageKitResult = await _uploadToImageKit(file, targetFolder, onProgress);
      if (imageKitResult != null) {
        return imageKitResult;
      }
    }

    // -------------------------------------------------------------
    // ROUTE 2: PHOTOS, AUDIO & VIDEOS -> Cloudinary
    // Uses chunked upload (6 MB chunks) for files > 20 MB with real byte progress.
    // -------------------------------------------------------------
    final cloudResult = fileSize > 20 * 1024 * 1024
        ? await _uploadToCloudinaryChunked(
            file,
            folder,
            onProgress,
            onError: (msg) => failureReason = msg,
          )
        : await _uploadToCloudinary(
            file,
            folder,
            onProgress,
            onError: (msg) => failureReason = msg,
          );
    if (cloudResult != null) {
      return cloudResult;
    }

    // -------------------------------------------------------------
    // ROUTE 3: FALLBACK -> Supabase Storage
    // -------------------------------------------------------------
    final supaResult = await _uploadToSupabase(
      file,
      folder,
      onProgress,
      onError: (msg) => failureReason ??= msg,
    );
    if (supaResult != null) {
      return supaResult;
    }

    throw Exception(
      failureReason ?? 'Failed to upload media. Please check your internet connection.',
    );
  }

  /// Uploads video directly to ImageKit.io REST API with real streaming byte progress
  static Future<UploadResult?> _uploadToImageKit(
    File file,
    String targetFolder,
    void Function(double progress)? onProgress,
  ) async {
    try {
      final fileName = p.basename(file.path);
      final size = await file.length();
      final uri = Uri.parse(imageKitUploadUrl);

      final request = _ProgressMultipartRequest(
        'POST',
        uri,
        onBytesProgress: (sent, total) {
          if (total > 0) {
            onProgress?.call((sent / total).clamp(0.01, 0.96));
          }
        },
      );
      final authHeader = 'Basic ${base64Encode(utf8.encode('$_ikSecret:'))}';
      request.headers['Authorization'] = authHeader;

      request.fields['fileName'] = '${DateTime.now().millisecondsSinceEpoch}_$fileName';
      request.fields['folder'] = targetFolder;
      request.fields['useUniqueFileName'] = 'true';
      request.fields['tags'] = 'pages_of_us';

      request.files.add(await http.MultipartFile.fromPath('file', file.path));

      final streamedResponse = await request.send().timeout(const Duration(minutes: 5));
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final rawUrl = data['url'] as String? ?? '';
        final thumb = (data['thumbnailUrl'] as String?) ??
            (data['thumbnail'] as String?) ??
            '$rawUrl/ik-thumbnail.jpg';

        onProgress?.call(1.0);
        return UploadResult(
          url: rawUrl,
          thumbnailUrl: thumb,
          fileName: fileName,
          size: size,
          provider: 'imagekit',
        );
      }
    } catch (_) {
      // Allows seamless fallback to Cloudinary / Supabase
    }
    return null;
  }

  /// Uploads large files (> 20 MB) to Cloudinary in 6 MB chunks with true byte progress.
  static Future<UploadResult?> _uploadToCloudinaryChunked(
    File file,
    String folder,
    void Function(double progress)? onProgress, {
    void Function(String message)? onError,
  }) async {
    RandomAccessFile? raf;
    try {
      final fileName = p.basename(file.path);
      final totalSize = await file.length();
      const int chunkSize = 6 * 1024 * 1024; // 6 MB chunks
      final uri = Uri.parse(
        'https://api.cloudinary.com/v1_1/$cloudinaryCloudName/auto/upload',
      );
      final uploadId =
          'pou_${DateTime.now().millisecondsSinceEpoch}_${totalSize}';

      raf = await file.open(mode: FileMode.read);
      int offset = 0;
      Map<String, dynamic>? finalData;

      while (offset < totalSize) {
        final int currentChunkSize =
            (offset + chunkSize > totalSize) ? (totalSize - offset) : chunkSize;
        await raf.setPosition(offset);
        final chunkBytes = await raf.read(currentChunkSize);
        final int end = offset + currentChunkSize - 1;

        http.Response? chunkResponse;
        for (int attempt = 0; attempt < 3; attempt++) {
          try {
            final request = _ProgressMultipartRequest(
              'POST',
              uri,
              onBytesProgress: (sent, reqTotal) {
                if (reqTotal > 0 && totalSize > 0) {
                  final chunkFraction = (sent / reqTotal).clamp(0.0, 1.0);
                  final globalBytes = offset + (chunkFraction * currentChunkSize);
                  onProgress?.call((globalBytes / totalSize).clamp(0.01, 0.97));
                }
              },
            );
            request.headers['X-Unique-Upload-Id'] = uploadId;
            request.headers['Content-Range'] = 'bytes $offset-$end/$totalSize';
            request.fields['upload_preset'] = cloudinaryUploadPreset;
            request.fields['folder'] = folder;
            request.files.add(
              http.MultipartFile.fromBytes(
                'file',
                chunkBytes,
                filename: fileName,
              ),
            );

            final streamed =
                await request.send().timeout(const Duration(minutes: 3));
            chunkResponse = await http.Response.fromStream(streamed);
            if (chunkResponse.statusCode >= 200 &&
                chunkResponse.statusCode < 300) {
              break;
            }
          } catch (_) {
            if (attempt == 2) rethrow;
            await Future.delayed(Duration(milliseconds: 500 * (attempt + 1)));
          }
        }

        if (chunkResponse == null ||
            chunkResponse.statusCode < 200 ||
            chunkResponse.statusCode >= 300) {
          final body = chunkResponse?.body ?? '';
          if (chunkResponse?.statusCode == 413 ||
              body.toLowerCase().contains('file size too large') ||
              body.toLowerCase().contains('maximum')) {
            final mb = (totalSize / (1024 * 1024)).toStringAsFixed(1);
            onError?.call(
              'Video is $mb MB, which exceeds Cloudinary\'s 100 MB video upload limit.',
            );
          } else {
            onError?.call(
              'Upload failed at chunk ${offset ~/ chunkSize + 1} (${chunkResponse?.statusCode ?? 'network error'}).',
            );
          }
          return null;
        }

        final decoded = jsonDecode(chunkResponse.body);
        if (decoded is Map<String, dynamic> && decoded['secure_url'] != null) {
          finalData = decoded;
        }
        offset += currentChunkSize;
      }

      if (finalData != null) {
        final secureUrl = finalData['secure_url'] as String? ?? '';
        final optimizedUrl =
            secureUrl.replaceAll('/upload/', '/upload/f_auto,q_auto/');
        final thumb = finalData['resource_type'] == 'video'
            ? secureUrl.replaceAll(RegExp(r'\.[^./?]+(\?.*)?$'), '.jpg')
            : secureUrl.replaceAll(
                '/upload/', '/upload/c_thumb,w_300,g_face,f_auto,q_auto/');

        onProgress?.call(1.0);
        return UploadResult(
          url: optimizedUrl.isNotEmpty ? optimizedUrl : secureUrl,
          thumbnailUrl: thumb,
          fileName: fileName,
          size: totalSize,
          provider: 'cloudinary',
        );
      }
    } catch (e) {
      onError?.call('Video upload error: $e');
    } finally {
      await raf?.close();
    }
    return null;
  }

  /// Uploads media directly to Cloudinary with unsigned preset and real byte progress
  static Future<UploadResult?> _uploadToCloudinary(
    File file,
    String folder,
    void Function(double progress)? onProgress, {
    void Function(String message)? onError,
  }) async {
    try {
      final fileName = p.basename(file.path);
      final size = await file.length();
      final uri = Uri.parse(
        'https://api.cloudinary.com/v1_1/$cloudinaryCloudName/auto/upload',
      );

      final request = _ProgressMultipartRequest(
        'POST',
        uri,
        onBytesProgress: (sent, total) {
          if (total > 0) {
            onProgress?.call((sent / total).clamp(0.01, 0.97));
          }
        },
      );
      request.fields['upload_preset'] = cloudinaryUploadPreset;
      request.fields['folder'] = folder;
      request.files.add(await http.MultipartFile.fromPath('file', file.path));

      final streamedResponse =
          await request.send().timeout(const Duration(minutes: 4));
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final secureUrl = data['secure_url'] as String? ?? '';
        final optimizedUrl = secureUrl.replaceAll('/upload/', '/upload/f_auto,q_auto/');
        final thumb = secureUrl.replaceAll('/upload/', '/upload/c_thumb,w_300,g_face,f_auto,q_auto/');

        onProgress?.call(1.0);
        return UploadResult(
          url: optimizedUrl.isNotEmpty ? optimizedUrl : secureUrl,
          thumbnailUrl: thumb,
          fileName: fileName,
          size: size,
          provider: 'cloudinary',
        );
      } else {
        onError?.call('Cloudinary upload failed (${response.statusCode}).');
      }
    } catch (e) {
      onError?.call('Upload connection error: $e');
    }
    return null;
  }

  /// Uploads media to Supabase Storage fallback
  static Future<UploadResult?> _uploadToSupabase(
    File file,
    String folder,
    void Function(double progress)? onProgress, {
    void Function(String message)? onError,
  }) async {
    try {
      final supabase = SupabaseService.client;
      if (supabase != null) {
        final fileName = p.basename(file.path);
        final size = await file.length();
        final ext = p.extension(file.path).replaceAll('.', '');
        final uniquePath = '$folder/${DateTime.now().millisecondsSinceEpoch}_$fileName';

        onProgress?.call(0.15);
        await supabase.storage.from(mediaBucketName).upload(
              uniquePath,
              file,
              fileOptions: FileOptions(
                upsert: true,
                contentType: _resolveContentType(ext),
              ),
            );

        final publicUrl = supabase.storage.from(mediaBucketName).getPublicUrl(uniquePath);
        onProgress?.call(1.0);
        return UploadResult(
          url: publicUrl,
          thumbnailUrl: publicUrl,
          fileName: fileName,
          size: size,
          provider: 'supabase',
        );
      }
    } catch (e) {
      onError?.call('Storage fallback failed: $e');
    }
    return null;
  }

  static String _resolveContentType(String ext) {
    switch (ext.toLowerCase()) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'mp4':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'm4a':
        return 'audio/m4a';
      case 'mp3':
        return 'audio/mpeg';
      case 'aac':
        return 'audio/aac';
      case 'wav':
        return 'audio/wav';
      default:
        return 'application/octet-stream';
    }
  }

  /// Extracts a Supabase Storage object path inside [mediaBucketName] from a public or signed URL.
  static String? extractSupabaseStoragePath(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return null;
    final segments = uri.pathSegments;
    final bucketIdx = segments.indexOf(mediaBucketName);
    if (bucketIdx == -1 || bucketIdx + 1 >= segments.length) return null;
    return segments.sublist(bucketIdx + 1).join('/');
  }

  /// Extracts ImageKit relative file path from an `ik.imagekit.io/<id>/...` URL.
  static String? extractImageKitFileName(String url) {
    final trimmed = url.trim();
    if (!trimmed.startsWith(imageKitEndpoint)) return null;
    final rest = trimmed.substring(imageKitEndpoint.length).replaceFirst(RegExp(r'^/+'), '');
    if (rest.isEmpty) return null;
    final clean = rest.split('?').first;
    return p.basename(clean);
  }

  /// Permanently deletes a remote media file from Supabase Storage or ImageKit (and local file if local path).
  static Future<bool> deleteRemoteFile(String? url) async {
    final trimmed = url?.trim() ?? '';
    if (trimmed.isEmpty) return true;

    // 0. Local filesystem path
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      try {
        final localPath = trimmed.startsWith('file://') ? trimmed.substring(7) : trimmed;
        final f = File(localPath);
        if (await f.exists()) {
          await f.delete();
        }
      } catch (_) {}
      return true;
    }

    // 1. Supabase Storage
    final supaPath = extractSupabaseStoragePath(trimmed);
    if (supaPath != null) {
      try {
        final client = SupabaseService.client;
        if (client != null) {
          await client.storage.from(mediaBucketName).remove([supaPath]);
          return true;
        }
      } catch (_) {
        return false;
      }
    }

    // 2. ImageKit Storage
    final ikName = extractImageKitFileName(trimmed);
    if (ikName != null && _ikSecret.isNotEmpty) {
      try {
        final authHeader = 'Basic ${base64Encode(utf8.encode('$_ikSecret:'))}';
        final searchUri = Uri.https('api.imagekit.io', '/v1/files', {
          'searchQuery': 'name="$ikName"',
          'limit': '5',
        });
        final listResp = await http
            .get(searchUri, headers: {'Authorization': authHeader})
            .timeout(const Duration(seconds: 10));
        if (listResp.statusCode == 200) {
          final decoded = jsonDecode(listResp.body);
          if (decoded is List) {
            for (final item in decoded) {
              if (item is Map && item['fileId'] != null) {
                final fileId = item['fileId'].toString();
                await http
                    .delete(
                      Uri.parse('https://api.imagekit.io/v1/files/$fileId'),
                      headers: {'Authorization': authHeader},
                    )
                    .timeout(const Duration(seconds: 10));
              }
            }
          }
          return true;
        }
      } catch (_) {
        return false;
      }
    }

    // 3. Cloudinary unsigned uploads cannot be securely destroyed without API secret on-device.
    // Returning true so DB deletion is never blocked on unsigned Cloudinary URLs.
    return true;
  }

  static Future<void> deleteRemoteFiles(Iterable<String?> urls) async {
    for (final url in urls) {
      if (url != null && url.trim().isNotEmpty) {
        await deleteRemoteFile(url);
      }
    }
  }
}
