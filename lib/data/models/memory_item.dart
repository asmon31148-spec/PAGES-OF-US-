import 'dart:convert';
import '../../core/utils/author_identity.dart';

class MemoryComment {
  final String id;
  final String targetId;
  final String authorId;
  final String authorName;
  final String text;
  final String createdAt;

  const MemoryComment({
    required this.id,
    required this.targetId,
    required this.authorId,
    required this.authorName,
    required this.text,
    required this.createdAt,
  });

  factory MemoryComment.fromJson(Map<String, dynamic> json) {
    return MemoryComment(
      id: json['id']?.toString() ?? '',
      targetId: json['target_id']?.toString() ?? '',
      authorId: json['author_id']?.toString() ?? '',
      authorName: json['author_name']?.toString() ?? 'Partner',
      text: json['text']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'target_id': targetId,
        'author_id': authorId,
        'author_name': authorName,
        'text': text,
        'created_at': createdAt,
      };
}

class MemoryItem {
  final String id;
  final String title;
  final String caption;
  final String mediaUrl;
  final List<String> mediaParts;
  final String? coverUrl;
  final String? voiceUrl;
  final String mediaType; // 'photo' | 'video' | 'audio'
  final String createdAt;
  final String? rawDate;
  final String author;
  final String authorName;
  final bool isMine;
  final int likesCount;

  MemoryItem({
    required this.id,
    required this.title,
    required this.caption,
    required this.mediaUrl,
    this.mediaParts = const [],
    this.coverUrl,
    this.voiceUrl,
    required this.mediaType,
    required this.createdAt,
    this.rawDate,
    required this.author,
    required this.authorName,
    required this.isMine,
    this.likesCount = 0,
  });

  /// Returns the raw value persisted to `media_url` (JSON array if multi-part, else single URL).
  String get rawMediaField =>
      mediaParts.length > 1 ? jsonEncode(mediaParts) : mediaUrl;

  factory MemoryItem.fromJson(
    Map<String, dynamic> json, {
    String? currentUserId,
    String? currentUserNickname,
    String? partnerId,
    String? partnerNickname,
    Set<String> myLegacyUids = const {},
    Set<String> partnerLegacyUids = const {},
  }) {
    final identity = AuthorIdentity.resolve(
      rawAuthor: json['author']?.toString(),
      rawAuthorId: json['author_id']?.toString(),
      currentUserId: currentUserId,
      currentUserNickname: currentUserNickname,
      partnerId: partnerId,
      partnerNickname: partnerNickname,
      myLegacyUids: myLegacyUids,
      partnerLegacyUids: partnerLegacyUids,
      explicitIsMine: json['is_mine'] == true,
    );
    final authorStr = identity.rawAuthor;
    final isMine = identity.isMine;
    final authorName = identity.displayName;

    final rawMediaStr = (json['media_url']?.toString() ?? '').trim();
    List<String> parsedParts = const [];
    String mUrl = rawMediaStr;
    if (rawMediaStr.startsWith('[')) {
      try {
        final decoded = jsonDecode(rawMediaStr);
        if (decoded is List) {
          parsedParts = decoded.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
          if (parsedParts.isNotEmpty) {
            mUrl = parsedParts.first;
          }
        }
      } catch (_) {}
    }
    if (parsedParts.isEmpty && mUrl.isNotEmpty) {
      parsedParts = [mUrl];
    }
    final thumb = json['thumbnail_url']?.toString();

    final isAudio = (mUrl.isEmpty && (thumb != null && thumb.isNotEmpty)) ||
        mUrl.contains('.m4a') ||
        mUrl.contains('.mp3') ||
        mUrl.contains('.wav') ||
        mUrl.contains('.aac') ||
        mUrl.contains('audio/') ||
        mUrl.contains('vault_voice') ||
        mUrl.contains('memories_voice');

    final isVideo = !isAudio && (mUrl.contains('.mp4') ||
        mUrl.contains('.mov') ||
        mUrl.contains('.webm') ||
        mUrl.contains('video/'));

    final mediaType = isAudio
        ? 'audio'
        : isVideo
            ? 'video'
            : 'photo';

    final thumbLower = (thumb ?? '').toLowerCase();
    final isThumbImage = thumb != null &&
        thumb.isNotEmpty &&
        (thumbLower.contains('.jpg') ||
            thumbLower.contains('.jpeg') ||
            thumbLower.contains('.png') ||
            thumbLower.contains('.webp') ||
            thumbLower.contains('/image/upload/') ||
            thumbLower.contains('memories_covers'));

    String? resolvedVoiceUrl;
    if (isAudio) {
      resolvedVoiceUrl = (thumb != null && thumb.isNotEmpty && !isThumbImage)
          ? thumb
          : mUrl;
    } else if (!isThumbImage &&
        thumb != null &&
        (thumb.startsWith('http') ||
            thumb.startsWith('data:audio') ||
            thumb.contains('.m4a') ||
            thumb.contains('.mp3'))) {
      resolvedVoiceUrl = thumb;
    }

    return MemoryItem(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ??
          (isAudio
              ? 'Voice Whisper'
              : isVideo
                  ? 'Video Moment'
                  : 'Photo Moment'),
      caption: json['caption']?.toString() ?? '',
      mediaUrl: isAudio ? '' : mUrl,
      mediaParts: isAudio ? const [] : parsedParts,
      coverUrl: isThumbImage ? thumb : null,
      voiceUrl: resolvedVoiceUrl,
      mediaType: mediaType,
      createdAt: json['created_at']?.toString() ?? '',
      rawDate: json['created_at']?.toString(),
      author: authorStr,
      authorName: authorName,
      isMine: isMine,
      likesCount: json['likes_count'] is int ? json['likes_count'] as int : 0,
    );
  }

  Map<String, dynamic> toJson({required String spaceId}) {
    final resolvedMedia =
        rawMediaField.isNotEmpty ? rawMediaField : (voiceUrl ?? '');
    return {
      'id': id,
      'space_id': spaceId,
      'title': title,
      'caption': caption,
      'media_url': resolvedMedia,
      'thumbnail_url': coverUrl ?? (mediaType == 'audio' ? null : voiceUrl),
      'author': author,
      'created_at': createdAt,
    };
  }
}
