import 'package:flutter_test/flutter_test.dart';
import 'package:pages_of_us/core/services/local_cache_service.dart';
import 'package:pages_of_us/core/services/music_taste_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalCacheService.init();
  });

  test('saves, resumes, and clears podcast timestamps for >= 10 min tracks', () {
    expect(MusicTasteStore.getSavedPodcastPositionSec('short_1', 240), 0);

    MusicTasteStore.savePodcastPosition('pod_1', 645);
    expect(MusicTasteStore.getSavedPodcastPositionSec('pod_1', 3600), 645);

    MusicTasteStore.clearPodcastPosition('pod_1');
    expect(MusicTasteStore.getSavedPodcastPositionSec('pod_1', 3600), 0);
  });

  test('tracks artist taste scores and ignores generic YouTube labels', () {
    MusicTasteStore.recordArtistTaste('YouTube Music', 5);
    expect(MusicTasteStore.topTasteArtist(), isNull);

    MusicTasteStore.recordArtistTaste('Arijit Singh, Pritam', 4);
    MusicTasteStore.recordArtistTaste('Atif Aslam', 2);
    expect(MusicTasteStore.topTasteArtist(), 'Arijit Singh');

    MusicTasteStore.recordArtistTaste('Arijit Singh', -3);
    expect(MusicTasteStore.topTasteArtist(), 'Atif Aslam');
  });
}
