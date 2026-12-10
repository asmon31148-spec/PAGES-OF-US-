import 'dart:convert';
import '../../core/utils/author_identity.dart';
import '../../core/utils/rich_letter_document.dart';

class LetterItem {
  final String id;
  final String title;
  final String body;
  final String author;
  final String authorName;
  final bool isMine;
  final String createdAt;
  final String writtenDate;
  final String sealType; // 'green', 'terra', 'slate', 'rose'
  final String category;
  final String? sealedUntilDate; // YYYY-MM-DD
  final bool isRead;
  final String? voiceUrl;

  RichLetterDocument get richDocument => RichLetterDocument.parse(body);

  String get plainBody => richDocument.text;

  LetterItem({
    required this.id,
    required this.title,
    required this.body,
    required this.author,
    required this.authorName,
    required this.isMine,
    required this.createdAt,
    required this.writtenDate,
    this.sealType = 'green',
    this.category = 'For a quiet day',
    this.sealedUntilDate,
    this.isRead = false,
    this.voiceUrl,
  });

  factory LetterItem.fromJson(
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
      explicitIsMine: false,
    );
    final authorStr = identity.rawAuthor;
    final isMine = identity.isMine;
    final authorName = identity.displayName;

    final envelope = (json['envelope_color']?.toString() ?? 'green:For a quiet day').trim();
    String seal = 'green';
    String cat = 'For a quiet day';
    if (envelope.startsWith('{')) {
      try {
        final decoded = jsonDecode(envelope);
        if (decoded is Map) {
          final s = decoded['seal']?.toString().trim();
          final c = decoded['category']?.toString().trim();
          if (s != null && s.isNotEmpty) seal = s;
          if (c != null && c.isNotEmpty) cat = c;
        }
      } catch (_) {}
    } else {
      final parts = envelope.split(':');
      if (parts.isNotEmpty && parts[0].trim().isNotEmpty) {
        seal = parts[0].trim();
      }
      if (parts.length > 1) {
        final joined = parts.sublist(1).join(':').trim();
        if (joined.isNotEmpty) cat = joined;
      }
    }

    final createdStr = json['created_at']?.toString() ?? '';
    final sealedUntil = json['sealed_until']?.toString();

    return LetterItem(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Sealed Letter',
      body: json['body']?.toString() ?? '',
      author: authorStr,
      authorName: authorName,
      isMine: isMine,
      createdAt: createdStr,
      writtenDate: createdStr,
      sealType: seal,
      category: cat,
      sealedUntilDate: sealedUntil != null && sealedUntil.isNotEmpty ? sealedUntil : null,
      isRead: json['is_read'] == true,
      voiceUrl: json['voice_url']?.toString(),
    );
  }

  Map<String, dynamic> toJson({required String spaceId}) {
    return {
      'id': id,
      'space_id': spaceId,
      'title': title,
      'body': body,
      'author': author,
      'envelope_color': '$sealType:$category',
      'sealed_until': sealedUntilDate,
      'is_read': isRead,
      'created_at': createdAt,
    };
  }
}
