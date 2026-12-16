import 'package:flutter_test/flutter_test.dart';
import 'package:pages_of_us/core/services/youtube_music_service.dart';
import 'package:pages_of_us/features/watch_together/models/watch_room_model.dart';
import 'package:pages_of_us/features/watch_together/services/watch_video_service.dart';

void main() {
  group('WatchPlayback - Sync Model & Sequence Ordering', () {
    test('serializes and parses actionSeq and playback fields cleanly', () {
      const pb = WatchPlayback(
        isPlaying: true,
        positionMs: 81400,
        updatedAt: 1700000123456,
        updatedBy: 'uid_partner',
        speed: 1.0,
        buffering: false,
        actionSeq: 12,
      );

      final parsed = WatchPlayback.fromMap(pb.toMap());
      expect(parsed.isPlaying, isTrue);
      expect(parsed.positionMs, 81400);
      expect(parsed.updatedBy, 'uid_partner');
      expect(parsed.actionSeq, 12);
    });
  });

  group('WatchVideoService - HD Stream Quality Ordering', () {
    test('extractSelectableQualities prioritizes HD variants ahead of SD/360p', () {
      const sources = [
        WatchStreamSource(
          url: 'https://example.com/360.mp4',
          label: 'vr_mp4_0',
          qualityLabel: '360p',
          resolutionHeight: 360,
        ),
        WatchStreamSource(
          url: 'http://127.0.0.1:9999/stream?key=proxy',
          label: 'vr_proxy_0',
          qualityLabel: '360p',
          resolutionHeight: 360,
        ),
        WatchStreamSource(
          url: 'https://example.com/1080.m3u8',
          label: 'ios_hls_1080p',
          qualityLabel: '1080p',
          resolutionHeight: 1080,
        ),
        WatchStreamSource(
          url: 'https://example.com/720.m3u8',
          label: 'ios_hls_720p',
          qualityLabel: '720p',
          resolutionHeight: 720,
        ),
      ];

      final selectable = WatchVideoService.instance.extractSelectableQualities(sources);
      expect(selectable.map((s) => s.qualityLabel).toList(), ['1080p', '720p', '360p']);
      expect(selectable.any((s) => s.label.contains('proxy')), isFalse);
    });
  });

  group('YoutubeMusicService - HD Cover Upgrade & Link Parsing', () {
    test('upgrades Google, Saavn, and YouTube thumbnails and extracts video IDs', () {
      expect(
        YoutubeMusicService.upgradeCoverUrl(
          'https://lh3.googleusercontent.com/abc=w120-h120-l90-rj',
        ),
        'https://lh3.googleusercontent.com/abc=w544-h544-l90-rj',
      );
      expect(
        YoutubeMusicService.upgradeCoverUrl('https://c.saavncdn.com/123_150x150.jpg'),
        'https://c.saavncdn.com/123_500x500.jpg',
      );
      expect(
        YoutubeMusicService.extractYoutubeVideoId('https://youtu.be/dQw4w9WgXcQ'),
        'dQw4w9WgXcQ',
      );
      expect(
        YoutubeMusicService.extractYoutubeVideoId(
          'https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=42s',
        ),
        'dQw4w9WgXcQ',
      );
    });

    test('parseInnerTubeSubtitle skips dates/views/types and parses real durations', () {
      final res = YoutubeMusicService.parseInnerTubeSubtitle(
        'Podcast • Sep 1 • Andrew Huberman • 1:42:10',
      );
      expect(res.artist, 'Andrew Huberman');
      expect(res.durationSeconds, 6130);

      final song = YoutubeMusicService.parseInnerTubeSubtitle(
        'Song • Arijit Singh • 4:28',
      );
      expect(song.artist, 'Arijit Singh');
      expect(song.durationSeconds, 268);
    });

    test('rankSearchResults puts exact multi-term matches ahead of partial matches', () {
      final tracks = [
        YoutubeTrack(
          id: 'saavn_1',
          title: "Andrew's Arrival",
          artist: 'Ravi Basrur',
          durationSeconds: 81,
          thumbnailUrl: '',
        ),
        YoutubeTrack(
          id: 'yt_1',
          title: 'Andrew Huberman Podcast: Sleep & Focus',
          artist: 'Huberman Lab',
          durationSeconds: 3600,
          thumbnailUrl: '',
        ),
      ];
      final ranked = YoutubeMusicService.rankSearchResults(
        tracks,
        'Andrew Huberman podcast',
      );
      expect(ranked.first.id, 'yt_1');
    });
  });
}
