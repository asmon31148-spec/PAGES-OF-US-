import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pages_of_us/core/utils/rich_letter_document.dart';
import 'package:pages_of_us/data/models/letter_item.dart';
import 'package:pages_of_us/data/models/memory_item.dart';
import 'package:pages_of_us/data/models/vault_item.dart';

void main() {
  group('VaultItem memory counts & grammar', () {
    VaultItem makeVault({
      List<String> photos = const [],
      String? videoUrl,
      String? voiceNoteUrl,
      String letter = '',
    }) {
      return VaultItem(
        id: 'v1',
        title: 'Our Vault',
        createdAt: DateTime(2026, 1, 1),
        accessMode: 'always',
        creatorId: 'u1',
        creatorName: 'Me',
        photoUrls: photos,
        videoUrl: videoUrl,
        voiceNoteUrl: voiceNoteUrl,
        letter: letter,
      );
    }

    test('returns 0 memories when completely empty instead of inflating to 1', () {
      final v = makeVault();
      expect(v.totalMemoriesCount, 0);
      expect(v.memoriesCountLabel, '0 memories');
    });

    test('uses singular grammar for exactly 1 memory', () {
      final v = makeVault(letter: 'You mean the world to me.');
      expect(v.totalMemoriesCount, 1);
      expect(v.memoriesCountLabel, '1 memory');
    });

    test('counts photos, video, voice note, and letter accurately', () {
      final v = makeVault(
        photos: ['https://a.jpg', 'https://b.jpg'],
        videoUrl: 'https://v.mp4',
        voiceNoteUrl: 'https://a.m4a',
        letter: 'Forever',
      );
      expect(v.totalMemoriesCount, 5);
      expect(v.memoriesCountLabel, '5 memories');
    });
  });

  group('RichLetterDocument & WysiwygLetterController', () {
    test('parses legacy Markdown and inline image tags without leaving raw tokens', () {
      const legacy =
          'Hello **my love**, remember *this night* and __always__?\n[[img:https://cdn.example/pic.jpg|polaroid]]\nYours.';
      final doc = RichLetterDocument.parse(legacy);

      expect(doc.text.contains('**'), isFalse);
      expect(doc.text.contains('__'), isFalse);
      expect(doc.text.contains('[[img:'), isFalse);
      expect(doc.text, 'Hello my love, remember this night and always?\n\nYours.');
      expect(doc.images.length, 1);
      expect(doc.images.first.url, 'https://cdn.example/pic.jpg');
      expect(doc.images.first.style, 'polaroid');
      expect(doc.spans.length, 3);
      expect(doc.spans[0].mask, RichTextFormatBit.bold);
      expect(doc.spans[1].mask, RichTextFormatBit.italic);
      expect(doc.spans[2].mask, RichTextFormatBit.underline);
    });

    test('round-trips v2 JSON with WYSIWYG typing, selection toggling, and lists', () {
      final ctrl = WysiwygLetterController();
      addTearDown(ctrl.dispose);

      ctrl.value = const TextEditingValue(
        text: 'Dear sweetheart',
        selection: TextSelection(baseOffset: 5, extentOffset: 15),
      );
      ctrl.toggleBit(RichTextFormatBit.bold);
      ctrl.toggleBit(RichTextFormatBit.italic);

      // Type extra text inside collapsed bold+italic mask
      ctrl.value = const TextEditingValue(
        text: 'Dear sweetheart!',
        selection: TextSelection.collapsed(offset: 16),
      );

      ctrl.insertBulletLine();
      ctrl.insertNumberedLine();

      final doc = RichLetterDocument(
        text: ctrl.text,
        spans: ctrl.exportSpans(),
        align: RichLetterDocument.alignToString(TextAlign.center),
        fontFamily: 'Georgia',
        fontSize: 18.0,
        images: const [
          RichLetterImage(url: 'https://cdn.example/photo.jpg', style: 'rounded'),
        ],
      );

      final parsed = RichLetterDocument.parse(doc.encode());
      expect(parsed.text, ctrl.text);
      expect(parsed.text.contains('**'), isFalse);
      expect(parsed.textAlign, TextAlign.center);
      expect(parsed.fontSize, 18.0);
      expect(parsed.images.single.style, 'rounded');
      expect(parsed.spans, isNotEmpty);
      expect(
        parsed.spans.first.mask,
        RichTextFormatBit.bold | RichTextFormatBit.italic,
      );

      final item = LetterItem(
        id: 'l1',
        title: 'Night',
        body: doc.encode(),
        author: 'u1',
        authorName: 'Me',
        isMine: true,
        createdAt: '2026-12-10T10:00:00Z',
        writtenDate: '2026-12-10T10:00:00Z',
      );
      expect(item.plainBody, ctrl.text);
    });
  });

  group('MemoryItem voice cover parsing', () {
    test('resolves custom coverUrl and playable voiceUrl for audio memories', () {
      final audioWithCover = MemoryItem.fromJson(
        {
          'id': 'm_audio_1',
          'title': 'Goodnight',
          'caption': 'Listen before sleep',
          'media_url': 'https://cdn.example/audio/voice_1.m4a',
          'thumbnail_url': 'https://cdn.example/memories_covers/cover_1.jpg',
          'author': 'u1',
          'created_at': '2026-12-10T21:00:00Z',
          'is_mine': true,
        },
        currentUserId: 'u1',
      );
      expect(audioWithCover.mediaType, 'audio');
      expect(audioWithCover.coverUrl, 'https://cdn.example/memories_covers/cover_1.jpg');
      expect(audioWithCover.voiceUrl, 'https://cdn.example/audio/voice_1.m4a');

      final legacyAudio = MemoryItem.fromJson(
        {
          'id': 'm_audio_2',
          'title': 'Whisper',
          'media_url': '',
          'thumbnail_url': 'https://cdn.example/audio/voice_2.m4a',
          'author': 'u1',
          'created_at': '2026-12-10T21:00:00Z',
          'is_mine': true,
        },
        currentUserId: 'u1',
      );
      expect(legacyAudio.mediaType, 'audio');
      expect(legacyAudio.coverUrl, isNull);
      expect(legacyAudio.voiceUrl, 'https://cdn.example/audio/voice_2.m4a');
    });

    test('parses and serializes multi-photo JSON arrays cleanly', () {
      final album = MemoryItem.fromJson(
        {
          'id': 'm_album_1',
          'title': 'Weekend Walk',
          'caption': 'Three frames from today',
          'media_url':
              '["https://cdn.example/p1.jpg","https://cdn.example/p2.jpg","https://cdn.example/p3.jpg"]',
          'author': 'u1',
          'created_at': '2026-12-15T21:00:00Z',
          'is_mine': true,
        },
        currentUserId: 'u1',
      );
      expect(album.mediaType, 'photo');
      expect(album.mediaUrl, 'https://cdn.example/p1.jpg');
      expect(album.mediaParts.length, 3);
      expect(album.toJson(spaceId: 's1')['media_url'], album.rawMediaField);
    });
  });
}
