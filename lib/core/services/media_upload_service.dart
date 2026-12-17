import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/services/supabase_service.dart';
import '../constants/app_constants.dart';

class UploadResult {
  final String url;
  final List<String> partUrls;
  final String? thumbnailUrl;
  final String fileName;
  final int size;
  final String provider;

  UploadResult({
    required this.url,
    this.partUrls = const [],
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

  // Optional build-time secret only; normal client uploads use Supabase `imagekit-auth` Edge Function
  static const String _ikSecret = String.fromEnvironment('IMAGEKIT_PRIVATE_KEY');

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

      await for (final chunk in fileStreamFactory()) {
        // Slice into 128 KB blocks without per-block flush() so TCP pipelines at full speed
        const int sliceSize = 128 * 1024;
        for (int i = 0; i < chunk.length; i += sliceSize) {
          final end =
              (i + sliceSize < chunk.length) ? i + sliceSize : chunk.length;
          final slice = chunk.sublist(i, end);
          request.add(slice);
          sent += slice.length;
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

  /// Losslessly splits a >90 MB video into keyframe-aligned <= 85 MB parts
  /// on Android so original 1080p/4K quality is preserved across every part.
  static Future<List<File>?> _splitLargeVideo(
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
          onStatus?.call('Preparing HD parts... ($pct%)');
        }
      });
      onStatus?.call('Preparing lossless HD video parts...');
      final rawList = await _videoCompressChannel.invokeMethod<List<dynamic>>(
        'splitVideo',
        {'path': file.path, 'maxPartBytes': 85 * 1024 * 1024},
      );
      if (rawList != null && rawList.length >= 2) {
        final files = <File>[];
        for (final item in rawList) {
          final f = File(item.toString());
          if (await f.exists() && await f.length() > 0) {
            files.add(f);
          }
        }
        if (files.length >= 2) return files;
      }
    } catch (_) {
      // Fallback to HD transcode if container cannot be remuxed cleanly
    } finally {
      _videoCompressChannel.setMethodCallHandler(null);
    }
    return null;
  }

  /// Uploads a single file (part or full) through ImageKit -> Cloudinary -> Supabase.
  static Future<UploadResult> _uploadSingleFile(
    File uploadTarget, {
    required String folder,
    required bool isVideo,
    required void Function(double progress) onProgress,
    required void Function(String? err) onError,
  }) async {
    final fileSize = await uploadTarget.length();
    String? failureReason;

    if (isVideo && fileSize <= 24 * 1024 * 1024) {
      final targetFolder =
          folder.contains('vault') ? '/vault_videos' : '/memories_videos';
      final imageKitResult = await _uploadToImageKit(
        uploadTarget,
        targetFolder,
        onProgress,
      );
      if (imageKitResult != null) return imageKitResult;
    }

    final cloudResult = fileSize > 20 * 1024 * 1024
        ? await _uploadToCloudinaryChunked(
            uploadTarget,
            folder,
            onProgress,
            onError: (msg) => failureReason = msg,
          )
        : await _uploadToCloudinary(
            uploadTarget,
            folder,
            onProgress,
            onError: (msg) => failureReason = msg,
          );
    if (cloudResult != null) return cloudResult;

    final supaResult = await _uploadToSupabase(
      uploadTarget,
      folder,
      onProgress,
      onError: (msg) => failureReason ??= msg,
    );
    if (supaResult != null) return supaResult;

    onError(failureReason);
    throw Exception(
      failureReason ?? 'Failed to upload media. Please check your internet connection.',
    );
  }

  /// Uploads media file based on intelligent multi-cloud routing:
  /// - Videos > 90 MB -> Lossless keyframe split into <= 85 MB HD parts (0 quality loss)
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

    List<File> tempParts = [];
    File? tempCompressed;
    onProgress?.call(0.01);

    try {
      // 1. Large Videos (> 90 MB): Losslessly split into <= 85 MB parts at keyframes
      if (isVideo && originalSize > 90 * 1024 * 1024) {
        final parts = await _splitLargeVideo(
          file,
          onProgress: (sp) => onProgress?.call((sp * 0.12).clamp(0.01, 0.12)),
          onStatus: onStatus,
        );
        if (parts != null && parts.length >= 2) {
          tempParts = parts;
          final uploadedUrls = <String>[];
          String? firstThumb;
          String provider = 'cloudinary';
          final totalMb = (originalSize / (1024 * 1024)).toStringAsFixed(1);

          for (int i = 0; i < parts.length; i++) {
            final partFile = parts[i];
            final partBase = 0.12 + (i / parts.length) * 0.88;
            final partSpan = 0.88 / parts.length;
            final res = await _uploadSingleFile(
              partFile,
              folder: folder,
              isVideo: true,
              onProgress: (u) {
                final mapped = (partBase + u * partSpan).clamp(0.12, 0.99);
                onProgress?.call(mapped);
                onStatus?.call('Uploading HD part ${i + 1}/${parts.length} (${(mapped * 100).toInt()}% • $totalMb MB)');
              },
              onError: (err) => failureReason = err,
            );
            uploadedUrls.add(res.url);
            firstThumb ??= res.thumbnailUrl;
            provider = res.provider;
          }

          onProgress?.call(1.0);
          return UploadResult(
            url: jsonEncode(uploadedUrls),
            partUrls: uploadedUrls,
            thumbnailUrl: firstThumb,
            fileName: p.basename(file.path),
            size: originalSize,
            provider: provider,
          );
        }

        // Fallback to high-bitrate 720p/1080p transcode only if container couldn't remux
        final compressed = await _compressLargeVideo(
          file,
          onProgress: (cp) => onProgress?.call((cp * 0.25).clamp(0.01, 0.25)),
          onStatus: onStatus,
        );
        if (compressed != null && await compressed.length() < originalSize) {
          tempCompressed = compressed;
        }
      }

      final uploadTarget = tempCompressed ?? file;
      final fileSize = await uploadTarget.length();
      final totalMb = (fileSize / (1024 * 1024)).toStringAsFixed(1);
      final progressBase = tempCompressed != null ? 0.25 : 0.0;
      final progressSpan = 1.0 - progressBase;

      final res = await _uploadSingleFile(
        uploadTarget,
        folder: folder,
        isVideo: isVideo,
        onProgress: (u) {
          final mapped = (progressBase + (u * progressSpan)).clamp(0.01, 0.99);
          onProgress?.call(mapped);
          final sentMb = ((fileSize * u) / (1024 * 1024)).toStringAsFixed(1);
          final pct = (mapped * 100).toInt();
          onStatus?.call('Uploading... $pct% ($sentMb / $totalMb MB)');
        },
        onError: (err) => failureReason = err,
      );
      onProgress?.call(1.0);
      return res;
    } finally {
      for (final f in tempParts) {
        try {
          if (f.path != file.path && await f.exists()) await f.delete();
        } catch (_) {}
      }
      if (tempCompressed != null) {
        try {
          if (await tempCompressed.exists()) await tempCompressed.delete();
        } catch (_) {}
      }
    }
  }

  static Future<Map<String, String>?> _fetchImageKitUploadAuth() async {
    try {
      String bearer = AppConstants.supabaseAnonKey;
      try {
        final jwt = await FirebaseAuth.instance.currentUser?.getIdToken();
        if (jwt != null && jwt.isNotEmpty) bearer = jwt;
      } catch (_) {}

      final res = await http.post(
        Uri.parse(AppConstants.imagekitAuthEdgeUrl),
        headers: {
          'apikey': AppConstants.supabaseAnonKey,
          'Authorization': 'Bearer $bearer',
          'Content-Type': 'application/json',
        },
        body: '{}',
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map &&
            decoded['token'] != null &&
            decoded['expire'] != null &&
            decoded['signature'] != null) {
          return {
            'token': decoded['token'].toString(),
            'expire': decoded['expire'].toString(),
            'signature': decoded['signature'].toString(),
          };
        }
      }
    } catch (_) {}
    return null;
  }

  /// Uploads video directly to ImageKit.io REST API with real socket byte progress
  static Future<UploadResult?> _uploadToImageKit(
    File file,
    String targetFolder,
    void Function(double progress)? onProgress,
  ) async {
    try {
      final authSig = await _fetchImageKitUploadAuth();
      if (authSig == null) return null;

      final fileName = p.basename(file.path);
      final size = await file.length();
      final uri = Uri.parse(imageKitUploadUrl);

      final res = await _sendStreamingMultipart(
        uri: uri,
        headers: const {},
        fields: {
          'publicKey': imageKitPublicKey,
          'token': authSig['token']!,
          'expire': authSig['expire']!,
          'signature': authSig['signature']!,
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
