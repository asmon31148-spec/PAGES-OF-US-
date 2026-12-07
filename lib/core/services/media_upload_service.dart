import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/services/supabase_service.dart';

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

  static const MethodChannel _videoCompressChannel =
      MethodChannel('com.pagesofus.app/video_compress');

  /// Sends a multipart/form-data POST using dart:io HttpClient with
  /// `bufferOutput = false` so bytes flush immediately to the socket and
  /// `onBytesProgress` ticks smoothly without stalling in RAM buffers.
  static Future<({int statusCode, String body})> _sendStreamingMultipart({
    required Uri uri,
    Map<String, String> headers = const {},
    required Map<String, String> fields,
    required String fileFieldName,
    required String fileName,
    required int fileLength,
    required Stream<List<int>> Function() fileStreamFactory,
    void Function(int bytesSent, int totalBytes)? onBytesProgress,
    Duration timeout = const Duration(minutes: 5),
  }) async {
    final boundary =
        '----PagesOfUsBoundary${DateTime.now().microsecondsSinceEpoch}';
    final prefixBuffer = StringBuffer();
    fields.forEach((key, value) {
      prefixBuffer.write('--$boundary\r\n');
      prefixBuffer.write('Content-Disposition: form-data; name="$key"\r\n\r\n');
      prefixBuffer.write('$value\r\n');
    });
    prefixBuffer.write('--$boundary\r\n');
    prefixBuffer.write(
      'Content-Disposition: form-data; name="$fileFieldName"; filename="$fileName"\r\n',
    );
    prefixBuffer.write('Content-Type: application/octet-stream\r\n\r\n');

    final prefixBytes = utf8.encode(prefixBuffer.toString());
    final suffixBytes = utf8.encode('\r\n--$boundary--\r\n');
    final totalLength = prefixBytes.length + fileLength + suffixBytes.length;

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
    try {
      final request = await client.postUrl(uri);
      request.bufferOutput = false;
      request.contentLength = totalLength;
      headers.forEach((k, v) => request.headers.set(k, v));
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'multipart/form-data; boundary=$boundary',
      );

      request.add(prefixBytes);
      int sent = prefixBytes.length;
      int sinceFlush = 0;

      await for (final chunk in fileStreamFactory()) {
        // Slice into 64 KB blocks so OS TCP socket drains steadily & reports progress
        const int sliceSize = 64 * 1024;
        for (int i = 0; i < chunk.length; i += sliceSize) {
          final end =
              (i + sliceSize < chunk.length) ? i + sliceSize : chunk.length;
          final slice = chunk.sublist(i, end);
          request.add(slice);
          sent += slice.length;
          sinceFlush += slice.length;
          if (sinceFlush >= 256 * 1024) {
            await request.flush();
            sinceFlush = 0;
          }
          onBytesProgress?.call(sent, totalLength);
        }
      }

      request.add(suffixBytes);
      await request.flush();
      onBytesProgress?.call(totalLength, totalLength);

      final response = await request.close().timeout(timeout);
      final body = await utf8.decodeStream(response);
      return (statusCode: response.statusCode, body: body);
    } finally {
      client.close(force: false);
    }
  }

  /// Compresses large Android videos (> 20 MB) to 720p H.264/AAC via Media3 Transformer.
  static Future<File?> _compressLargeVideo(
    File file, {
    void Function(double progress)? onProgress,
    void Function(String status)? onStatus,
  }) async {
    if (!Platform.isAndroid) return null;
    try {
      _videoCompressChannel.setMethodCallHandler((call) async {
        if (call.method == 'onCompressionProgress') {
          final pct = (call.arguments as num?)?.toInt() ?? 0;
          onProgress?.call((pct / 100.0).clamp(0.0, 1.0));
          onStatus?.call('Optimizing video... ($pct%)');
        }
      });
      onStatus?.call('Optimizing video for fast upload...');
      final outPath = await _videoCompressChannel.invokeMethod<String>(
        'compressVideo',
        {'path': file.path, 'targetHeight': 720},
      );
      if (outPath != null && outPath.isNotEmpty) {
        final outFile = File(outPath);
        if (await outFile.exists() && await outFile.length() > 0) {
          return outFile;
        }
      }
    } catch (_) {
      // Fallback safely to original file if device hardware encoder rejects
    } finally {
      _videoCompressChannel.setMethodCallHandler(null);
    }
    return null;
  }

  /// Uploads media file based on intelligent multi-cloud routing:
  /// - Large Videos (> 20 MB) -> Media3 720p compression + Chunked streaming upload
  /// - Videos <= 24 MB -> ImageKit.io
  /// - Photos, Audio & Videos -> Cloudinary (streaming / chunked)
  /// - Fallback -> Supabase Storage
  static Future<UploadResult> uploadFile(
    File file, {
    String folder = 'memories',
    void Function(double progress)? onProgress,
    void Function(String status)? onStatus,
  }) async {
    final ext = p.extension(file.path).replaceAll('.', '').toLowerCase();
    final isVideo = ['mp4', 'mov', 'mkv', 'webm', 'avi', '3gp'].contains(ext) || folder.contains('video');
    final originalSize = await file.length();
    String? failureReason;

    File uploadTarget = file;
    File? tempCompressed;
    double progressBase = 0.0;
    double progressSpan = 1.0;

    onProgress?.call(0.01);

    try {
      // Compress large videos (> 20 MB) so 250 MB clips shrink to ~25-45 MB
      if (isVideo && originalSize > 20 * 1024 * 1024) {
        progressBase = 0.35;
        progressSpan = 0.65;
        final compressed = await _compressLargeVideo(
          file,
          onProgress: (cp) => onProgress?.call((cp * 0.35).clamp(0.01, 0.35)),
          onStatus: onStatus,
        );
        if (compressed != null) {
          final compressedSize = await compressed.length();
          if (compressedSize < originalSize) {
            tempCompressed = compressed;
            uploadTarget = compressed;
          }
        }
      }

      final fileSize = await uploadTarget.length();
      final totalMb = (fileSize / (1024 * 1024)).toStringAsFixed(1);

      void reportUploadProgress(double u) {
        final mapped = (progressBase + (u * progressSpan)).clamp(0.01, 0.99);
        onProgress?.call(mapped);
        final sentMb = ((fileSize * u) / (1024 * 1024)).toStringAsFixed(1);
        final pct = (mapped * 100).toInt();
        onStatus?.call('Uploading... $pct% ($sentMb / $totalMb MB)');
      }

      // -------------------------------------------------------------
      // ROUTE 1: VIDEOS <= 24 MB -> ImageKit.io
      // -------------------------------------------------------------
      if (isVideo && fileSize <= 24 * 1024 * 1024) {
        final targetFolder =
            folder.contains('vault') ? '/vault_videos' : '/memories_videos';
        final imageKitResult = await _uploadToImageKit(
          uploadTarget,
          targetFolder,
          reportUploadProgress,
        );
        if (imageKitResult != null) {
          onProgress?.call(1.0);
          return imageKitResult;
        }
      }

      // -------------------------------------------------------------
      // ROUTE 2: PHOTOS, AUDIO & VIDEOS -> Cloudinary (streaming / chunked)
      // -------------------------------------------------------------
      final cloudResult = fileSize > 20 * 1024 * 1024
          ? await _uploadToCloudinaryChunked(
              uploadTarget,
              folder,
              reportUploadProgress,
              onError: (msg) => failureReason = msg,
            )
          : await _uploadToCloudinary(
              uploadTarget,
              folder,
              reportUploadProgress,
              onError: (msg) => failureReason = msg,
            );
      if (cloudResult != null) {
        onProgress?.call(1.0);
        return cloudResult;
      }

      // -------------------------------------------------------------
      // ROUTE 3: FALLBACK -> Supabase Storage
      // -------------------------------------------------------------
      final supaResult = await _uploadToSupabase(
        uploadTarget,
        folder,
        reportUploadProgress,
        onError: (msg) => failureReason ??= msg,
      );
      if (supaResult != null) {
        onProgress?.call(1.0);
        return supaResult;
      }

      throw Exception(
        failureReason ?? 'Failed to upload media. Please check your internet connection.',
      );
    } finally {
      if (tempCompressed != null) {
        try {
          if (await tempCompressed.exists()) await tempCompressed.delete();
        } catch (_) {}
      }
    }
  }

  /// Uploads video directly to ImageKit.io REST API with real socket byte progress
  static Future<UploadResult?> _uploadToImageKit(
    File file,
    String targetFolder,
    void Function(double progress)? onProgress,
  ) async {
    try {
      final fileName = p.basename(file.path);
      final size = await file.length();
      final uri = Uri.parse(imageKitUploadUrl);
      final authHeader = 'Basic ${base64Encode(utf8.encode('$_ikSecret:'))}';

      final res = await _sendStreamingMultipart(
        uri: uri,
        headers: {'Authorization': authHeader},
        fields: {
          'fileName': '${DateTime.now().millisecondsSinceEpoch}_$fileName',
          'folder': targetFolder,
          'useUniqueFileName': 'true',
          'tags': 'pages_of_us',
        },
        fileFieldName: 'file',
        fileName: fileName,
        fileLength: size,
        fileStreamFactory: () => file.openRead(),
        onBytesProgress: (sent, total) {
          if (total > 0) {
            onProgress?.call((sent / total).clamp(0.01, 0.96));
          }
        },
      );

      if (res.statusCode >= 200 && res.statusCode < 300) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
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

  /// Uploads large files (> 20 MB) to Cloudinary in 6 MB streaming chunks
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
          'pou_${DateTime.now().millisecondsSinceEpoch}_$totalSize';

      raf = await file.open(mode: FileMode.read);
      int offset = 0;
      Map<String, dynamic>? finalData;

      while (offset < totalSize) {
        final int currentChunkSize =
            (offset + chunkSize > totalSize) ? (totalSize - offset) : chunkSize;
        await raf.setPosition(offset);
        final chunkBytes = await raf.read(currentChunkSize);
        final int end = offset + currentChunkSize - 1;

        ({int statusCode, String body})? chunkRes;
        for (int attempt = 0; attempt < 3; attempt++) {
          try {
            chunkRes = await _sendStreamingMultipart(
              uri: uri,
              headers: {
                'X-Unique-Upload-Id': uploadId,
                'Content-Range': 'bytes $offset-$end/$totalSize',
              },
              fields: {
                'upload_preset': cloudinaryUploadPreset,
                'folder': folder,
              },
              fileFieldName: 'file',
              fileName: fileName,
              fileLength: chunkBytes.length,
              fileStreamFactory: () => Stream.value(chunkBytes),
              onBytesProgress: (sent, reqTotal) {
                if (reqTotal > 0 && totalSize > 0) {
                  final chunkFraction = (sent / reqTotal).clamp(0.0, 1.0);
                  final globalBytes =
                      offset + (chunkFraction * currentChunkSize);
                  onProgress?.call((globalBytes / totalSize).clamp(0.01, 0.98));
                }
              },
              timeout: const Duration(minutes: 3),
            );
            if (chunkRes.statusCode >= 200 && chunkRes.statusCode < 300) {
              break;
            }
          } catch (_) {
            if (attempt == 2) rethrow;
            await Future.delayed(Duration(milliseconds: 500 * (attempt + 1)));
          }
        }

        if (chunkRes == null ||
            chunkRes.statusCode < 200 ||
            chunkRes.statusCode >= 300) {
          final body = chunkRes?.body ?? '';
          if (chunkRes?.statusCode == 413 ||
              body.toLowerCase().contains('file size too large') ||
              body.toLowerCase().contains('maximum')) {
            final mb = (totalSize / (1024 * 1024)).toStringAsFixed(1);
            onError?.call(
              'Video is $mb MB, which exceeds Cloudinary\'s 100 MB video upload limit.',
            );
          } else {
            onError?.call(
              'Upload failed at chunk ${offset ~/ chunkSize + 1} (${chunkRes?.statusCode ?? 'network error'}).',
            );
          }
          return null;
        }

        final decoded = jsonDecode(chunkRes.body);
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

  /// Uploads media directly to Cloudinary with streaming socket byte progress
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

      final res = await _sendStreamingMultipart(
        uri: uri,
        fields: {
          'upload_preset': cloudinaryUploadPreset,
          'folder': folder,
        },
        fileFieldName: 'file',
        fileName: fileName,
        fileLength: size,
        fileStreamFactory: () => file.openRead(),
        onBytesProgress: (sent, total) {
          if (total > 0) {
            onProgress?.call((sent / total).clamp(0.01, 0.98));
          }
        },
        timeout: const Duration(minutes: 4),
      );

      if (res.statusCode >= 200 && res.statusCode < 300) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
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
        onError?.call('Cloudinary upload failed (${res.statusCode}).');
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
