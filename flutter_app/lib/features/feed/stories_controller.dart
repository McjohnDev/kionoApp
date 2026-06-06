import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/stories_api.dart';

class StoriesState {
  const StoriesState({
    this.authors = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  final List<StoryAuthorRing> authors;
  final bool isLoading;
  final String? errorMessage;

  StoriesState copyWith({
    List<StoryAuthorRing>? authors,
    bool? isLoading,
    String? errorMessage,
  }) {
    return StoriesState(
      authors: authors ?? this.authors,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

class StoriesController extends StateNotifier<StoriesState> {
  StoriesController(this._api) : super(const StoriesState());

  final StoriesApi _api;

  Future<void> refresh() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final authors = await _api.listStories();
      state = StoriesState(authors: authors);
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: 'Could not load stories');
    }
  }

  Future<void> createStory({required String mediaUrl, required String mediaType}) async {
    await _api.createStory(mediaUrl: mediaUrl, mediaType: mediaType);
    await refresh();
  }

  Future<void> markViewed(String storyId) async {
    try {
      await _api.markViewed(storyId);
    } catch (_) {}
  }
}

final storiesControllerProvider =
    StateNotifierProvider<StoriesController, StoriesState>((ref) {
  return StoriesController(ref.read(storiesApiProvider));
});
