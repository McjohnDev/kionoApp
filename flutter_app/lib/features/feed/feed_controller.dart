import 'package:flutter/foundation.dart';
import 'package:riverpod/riverpod.dart';

import '../../core/models/post.dart';
import '../../core/models/feed_comment.dart';
import '../../core/network/feed_api.dart';
import '../../core/state/app_session.dart';
import 'notifications_controller.dart';

class PostCommentsState {
  const PostCommentsState({
    this.comments = const [],
    this.isLoading = false,
    this.isSubmitting = false,
    this.loaded = false,
    this.highlightCommentId,
  });

  final List<FeedComment> comments;
  final bool isLoading;
  final bool isSubmitting;
  final bool loaded;
  final String? highlightCommentId;

  PostCommentsState copyWith({
    List<FeedComment>? comments,
    bool? isLoading,
    bool? isSubmitting,
    bool? loaded,
    String? highlightCommentId,
    bool clearHighlight = false,
  }) {
    return PostCommentsState(
      comments: comments ?? this.comments,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      loaded: loaded ?? this.loaded,
      highlightCommentId: clearHighlight ? null : (highlightCommentId ?? this.highlightCommentId),
    );
  }
}

class FeedState {
  FeedState({
    required this.posts,
    this.isLoading = false,
    this.errorMessage,
    this.hasMore = true,
    this.offset = 0,
    this.commentsByPostId = const {},
  });

  final List<Post> posts;
  final bool isLoading;
  final String? errorMessage;
  final bool hasMore;
  final int offset;
  final Map<String, PostCommentsState> commentsByPostId;

  FeedState copyWith({
    List<Post>? posts,
    bool? isLoading,
    String? errorMessage,
    bool? hasMore,
    int? offset,
    Map<String, PostCommentsState>? commentsByPostId,
  }) {
    return FeedState(
      posts: posts ?? this.posts,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      hasMore: hasMore ?? this.hasMore,
      offset: offset ?? this.offset,
      commentsByPostId: commentsByPostId ?? this.commentsByPostId,
    );
  }
}

class FeedController extends StateNotifier<FeedState> {
  FeedController(this._ref) : super(FeedState(posts: [])) {
    loadInitial();
  }

  final Ref _ref;
  String? _lastType;
  String? _lastSearch;
  String? _lastFeed;
  String? _lastMode;

  void _refreshNotifications() {
    _ref.read(notificationsControllerProvider.notifier).refresh(incremental: true);
  }

  Future<void> loadInitial({String? type, String? search, String? feed, String? mode}) async {
    _lastType = type;
    _lastSearch = search;
    _lastFeed = feed;
    _lastMode = mode;
    state = state.copyWith(isLoading: true, offset: 0, hasMore: true, errorMessage: null);
    try {
      final api = _ref.read(feedApiProvider);
      final posts = await api.listPosts(type: type, search: search, offset: 0, feed: feed, mode: mode);
      state = state.copyWith(
        posts: posts,
        isLoading: false,
        errorMessage: null,
        offset: posts.length,
        hasMore: posts.length >= 50,
      );
    } catch (e) {
      if (kDebugMode) {
        // Debug-only offline demo when backend is unreachable
        List<Post> seeds = _seedPosts();
        if (type != null) {
          seeds = seeds.where((p) => p.postType == type).toList();
        }
        if (search != null && search.isNotEmpty) {
          final q = search.toLowerCase();
          seeds = seeds.where((p) =>
            p.content.toLowerCase().contains(q) ||
            p.authorName.toLowerCase().contains(q)
          ).toList();
        }
        state = state.copyWith(
          posts: seeds,
          isLoading: false,
          offset: seeds.length,
          hasMore: false,
          errorMessage: null,
        );
      } else {
        state = state.copyWith(
          posts: [],
          isLoading: false,
          hasMore: false,
          errorMessage: 'Could not load feed. Pull to refresh.',
        );
      }
    }
  }

  static List<Post> _seedPosts() {
    final now = DateTime.now();
    // Rich mock data modeled directly after the faithlink_fellowship_feed.html reference for exact UI match.
    // Using local generated assets for images. Extra fields enable special renders (live, grids, scripture details, prayer wall, comment previews, badges).
    return [
      // 1. Sarah Mitchell - text + full image, Leader badge, reactions, comment preview
      Post(
        id: 'p1',
        authorId: 'u2',
        authorName: 'Sarah Mitchell',
        badge: 'Leader',
        content: 'Beautiful morning reflection at the community park today. Finding peace in the quiet moments. 🌅 #MorningDevotional #FaithWalk',
        createdAt: now.subtract(const Duration(hours: 2)),
        likeCount: 124,
        isLikedByMe: false,
        postType: 'text',
        prayerCount: 89,
        imageUrl: 'assets/images/feed/feed_meditate_sunrise.jpg',
        authorAvatarUrl: 'assets/images/avatars/avatar_woman.jpg',
        previewComments: [
          {'name': 'Grace K.', 'text': 'This is so beautiful! God\'s creation never ceases to amaze me. 🙌', 'amens': 12, 'time': '3h', 'aviInit': 'GK'},
        ],
        extraMediaCount: 0,
      ),
      // 2. Pastor David Chen - LIVE video
      Post(
        id: 'p2',
        authorId: 'u3',
        authorName: 'Pastor David Chen',
        badge: 'Pastor',
        content: '"Sunday Morning Service — Walking in Faith" Join us live for worship and the Word! 🙏 #SundayService #Sermon',
        createdAt: now.subtract(const Duration(minutes: 5)),
        likeCount: 387,
        isLikedByMe: false,
        postType: 'text',
        prayerCount: 210,
        imageUrl: 'assets/images/feed/feed_worship_group.jpg', // used as live thumb
        authorAvatarUrl: 'assets/images/avatars/avatar_man.jpg',
        isLive: true,
        watchingCount: 1200,
        previewComments: [],
      ),
      // 3. Pastor David Chen - Scripture block (Psalm 23)
      Post(
        id: 'p3',
        authorId: 'u3',
        authorName: 'Pastor David Chen',
        content: 'Daily reminder from the Word — may this verse fill your morning with peace and purpose.',
        createdAt: now.subtract(const Duration(hours: 5)),
        likeCount: 158,
        isLikedByMe: true,
        postType: 'scripture',
        prayerCount: 210,
        authorAvatarUrl: 'assets/images/avatars/avatar_man.jpg',
        scriptureRef: 'Psalm 23:1–3 · NIV',
        previewComments: [
          {'name': 'Joy Okafor', 'text': 'I needed this today! The Lord is faithful. Thank you Pastor 🙏✨', 'amens': 34, 'time': '4h', 'aviInit': 'JO'},
        ],
      ),
      // 4. Marcus Williams - image grid +4 , worship night
      Post(
        id: 'p4',
        authorId: 'u7',
        authorName: 'Marcus Williams',
        content: 'Worship night recap — God showed up powerfully! Here\'s a glimpse of what He did among us. 🔥 @GraceFellowship #WorshipNight',
        createdAt: now.subtract(const Duration(days: 1)),
        likeCount: 45,
        isLikedByMe: false,
        postType: 'text',
        prayerCount: 88,
        imageUrl: 'assets/images/feed/feed_cross_field.jpg',
        authorAvatarUrl: 'assets/images/avatars/avatar_man.jpg',
        mediaUrls: [
          'assets/images/feed/feed_worship_group.jpg',
          'assets/images/feed/feed_stained_glass.jpg',
        ],
        extraMediaCount: 4,
        previewComments: [
          {'name': 'Elena M.', 'text': 'Amazing night of worship! The presence was so strong.', 'amens': 22, 'time': '20h', 'aviInit': 'EM'},
        ],
      ),
      // 5. Joy Okafor - special Prayer Wall card (grandmother)
      Post(
        id: 'p5',
        authorId: 'u8',
        authorName: 'Joy Okafor',
        badge: 'Prayer Request',
        content: 'Please pray for my grandmother recovering from surgery. We are trusting in God\'s healing hand and strength for our family during this time. 🙏',
        createdAt: now.subtract(const Duration(hours: 2)),
        likeCount: 0,
        isLikedByMe: false,
        postType: 'prayer_request',
        prayerCount: 0,
        authorAvatarUrl: 'assets/images/avatars/avatar_woman.jpg',
        isPrayerWall: true,
        prayingCount: 88,
        previewComments: [],
      ),
      // 6. Grace Fellowship - Church video + scripture (Ephesians)
      Post(
        id: 'p6',
        authorId: 'u6',
        authorName: 'Grace Fellowship',
        badge: 'Church',
        content: 'This week\'s message on Ephesians 6 — full sermon now available to watch.',
        createdAt: now.subtract(const Duration(hours: 3)),
        likeCount: 207,
        isLikedByMe: false,
        postType: 'text',
        prayerCount: 312,
        imageUrl: 'assets/images/feed/feed_bible_sunlight.jpg',
        authorAvatarUrl: 'assets/images/avatars/avatar_man.jpg',
        scriptureRef: 'Ephesians 6:11 · ESV',
        previewComments: [
          {'name': 'Sarah Mitchell', 'text': 'Powerful word today, thank you church family!', 'amens': 45, 'time': '2h', 'aviInit': 'SM'},
        ],
      ),
    ];
  }

  Future<void> createPost(
    String content, {
    String postType = 'text',
    String? imageUrl,
    String visibility = 'public',
    String? scriptureRef,
    String? groupId,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;

    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final api = _ref.read(feedApiProvider);
      final newPost = await api.createPost(
        trimmed,
        postType: postType,
        imageUrl: imageUrl,
        visibility: visibility,
        scriptureRef: scriptureRef,
        groupId: groupId,
      );
      // If image was attached locally in composer, attach to the returned post for UI
      final toAdd = (imageUrl != null && newPost.imageUrl == null)
          ? newPost.copyWith(imageUrl: imageUrl)
          : newPost;
      state = state.copyWith(
        posts: [toAdd, ...state.posts],
        isLoading: false,
      );
      _refreshNotifications();
    } catch (e) {
      // optimistic local create on failure (dev) with type
      final sessionUser = _ref.read(appSessionProvider).user;
      final authorName = sessionUser?.displayName ?? 'You';
      final authorId = sessionUser?.id ?? 'current-user';
      final authorAvatar = sessionUser?.avatarUrl;
      final newPost = Post(
        id: 'local-${DateTime.now().millisecondsSinceEpoch}',
        authorId: authorId,
        authorName: authorName,
        content: trimmed,
        createdAt: DateTime.now(),
        likeCount: 0,
        isLikedByMe: false,
        postType: postType,
        prayerCount: postType == 'prayer_request' ? 0 : 0,
        imageUrl: imageUrl,
        visibility: visibility,
        authorAvatarUrl: authorAvatar,
      );
      state = state.copyWith(
        posts: [newPost, ...state.posts],
        isLoading: false,
        errorMessage: 'Posted locally (backend unavailable)',
      );
    }
  }

  /// Load comments from API (called when user opens comment composer).
  Future<void> ensureCommentsLoaded(String postId) async {
    final existing = state.commentsByPostId[postId];
    if (existing?.loaded == true || existing?.isLoading == true) return;

    final nextMap = Map<String, PostCommentsState>.from(state.commentsByPostId);
    nextMap[postId] = (existing ?? const PostCommentsState()).copyWith(isLoading: true);
    state = state.copyWith(commentsByPostId: nextMap);

    try {
      final api = _ref.read(feedApiProvider);
      final page = await api.listComments(postId, limit: 10);
      final serverComments = page.comments;
      final post = state.posts.firstWhere((p) => p.id == postId, orElse: () => state.posts.first);
      final seedComments = kDebugMode
          ? (post.previewComments ?? [])
              .map((c) => FeedComment.fromPreview(c, postId))
              .where((c) => !serverComments.any((s) => s.id == c.id))
              .toList()
          : <FeedComment>[];
      final merged = [
        ...seedComments,
        ...serverComments.map((c) => c.toFeedComment()),
      ];
      nextMap[postId] = PostCommentsState(comments: merged, loaded: true);
      state = state.copyWith(commentsByPostId: nextMap);
    } catch (_) {
      final postMatch = state.posts.where((p) => p.id == postId);
      final post = postMatch.isEmpty ? null : postMatch.first;
      final seedOnly = kDebugMode
          ? (post?.previewComments ?? [])
              .map((c) => FeedComment.fromPreview(c, postId))
              .toList()
          : <FeedComment>[];
      nextMap[postId] = PostCommentsState(comments: seedOnly, loaded: true);
      state = state.copyWith(commentsByPostId: nextMap);
    }
  }

  /// Submit comment with optimistic pending state; replaces with server comment on success.
  Future<void> submitComment(String postId, String text, {String? parentId}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final session = _ref.read(appSessionProvider).user;
    final authorName = session?.displayName ?? 'You';
    final authorId = session?.id ?? 'current-user';
    final pendingId = 'pending-${DateTime.now().millisecondsSinceEpoch}';

    final nextMap = Map<String, PostCommentsState>.from(state.commentsByPostId);
    final current = nextMap[postId] ?? const PostCommentsState();
    final pending = FeedComment(
      id: pendingId,
      postId: postId,
      authorId: authorId,
      authorName: authorName,
      content: trimmed,
      createdAt: DateTime.now(),
      parentId: parentId,
      isPending: true,
    );
    nextMap[postId] = current.copyWith(
      comments: [...current.comments, pending],
      isSubmitting: true,
      loaded: true,
    );
    state = state.copyWith(
      commentsByPostId: nextMap,
      posts: state.posts.map((p) {
        if (p.id != postId) return p;
        return p.copyWith(commentCount: p.commentCount + 1);
      }).toList(),
    );

    try {
      final api = _ref.read(feedApiProvider);
      final server = await api.addComment(postId, trimmed, parentId: parentId);
      final confirmed = server.toFeedComment().copyWith(isHighlighted: true);
      final updated = Map<String, PostCommentsState>.from(state.commentsByPostId);
      final cs = updated[postId] ?? const PostCommentsState();
      updated[postId] = cs.copyWith(
        comments: cs.comments.map((c) => c.id == pendingId ? confirmed : c).toList(),
        isSubmitting: false,
        highlightCommentId: confirmed.id,
      );
      state = state.copyWith(commentsByPostId: updated);
      _refreshNotifications();

      // Clear highlight after animation
      Future.delayed(const Duration(seconds: 2), () {
        if (!mounted) return;
        final m = Map<String, PostCommentsState>.from(state.commentsByPostId);
        final s = m[postId];
        if (s == null) return;
        m[postId] = s.copyWith(
          comments: s.comments.map((c) => c.copyWith(isHighlighted: false)).toList(),
          clearHighlight: true,
        );
        state = state.copyWith(commentsByPostId: m);
      });
    } catch (_) {
      final updated = Map<String, PostCommentsState>.from(state.commentsByPostId);
      final cs = updated[postId] ?? const PostCommentsState();
      updated[postId] = cs.copyWith(
        comments: cs.comments.where((c) => c.id != pendingId).toList(),
        isSubmitting: false,
      );
      state = state.copyWith(
        commentsByPostId: updated,
        posts: state.posts.map((p) {
          if (p.id != postId) return p;
          return p.copyWith(commentCount: (p.commentCount - 1).clamp(0, 999999));
        }).toList(),
      );
    }
  }

  List<FeedComment> commentsForPost(String postId, Post post) {
    final cs = state.commentsByPostId[postId];
    if (cs != null && cs.comments.isNotEmpty) {
      return cs.comments.map((c) {
        if (c.id == cs.highlightCommentId) return c.copyWith(isHighlighted: true);
        return c;
      }).toList();
    }
    return (post.previewComments ?? []).map((c) => FeedComment.fromPreview(c, postId)).toList();
  }

  int totalCommentCount(String postId, Post post) {
    final cs = state.commentsByPostId[postId];
    if (cs != null && cs.loaded) return cs.comments.length;
    final preview = post.previewComments?.length ?? 0;
    return post.commentCount > preview ? post.commentCount : preview;
  }

  bool isSubmittingComment(String postId) =>
      state.commentsByPostId[postId]?.isSubmitting ?? false;

  /// @deprecated — use submitComment
  void addLocalComment(String postId, Map<String, dynamic> comment) {
    submitComment(postId, comment['text'] as String? ?? '');
  }

  Future<void> reactToPost(String postId, String reactionType) async {
    final prev = state.posts;
    final updated = state.posts.map((post) {
      if (post.id != postId) return post;
      final counts = Map<String, int>.from(post.reactionCounts ?? {});
      final was = post.myReaction;
      var nextReaction = reactionType;
      if (was == reactionType) nextReaction = '';
      counts[reactionType] = (counts[reactionType] ?? 0) + (was == reactionType ? -1 : was == null || was.isEmpty ? 1 : 0);
      if (was != null && was.isNotEmpty && was != reactionType) {
        counts[was] = (counts[was] ?? 1) - 1;
        counts[reactionType] = (counts[reactionType] ?? 0) + 1;
      }
      final amen = (counts['amen'] ?? 0) + (counts['like'] ?? 0);
      return post.copyWith(
        myReaction: nextReaction.isEmpty ? null : nextReaction,
        reactionCounts: counts,
        likeCount: amen,
        isLikedByMe: nextReaction == 'amen' || nextReaction == 'like',
        prayingCount: counts['praying'],
      );
    }).toList();
    state = state.copyWith(posts: updated);

    try {
      final serverPost = await _ref.read(feedApiProvider).reactPost(postId, reactionType: reactionType);
      final newList = state.posts.map((p) => p.id == postId ? serverPost : p).toList();
      state = state.copyWith(posts: newList);
      _refreshNotifications();
    } catch (_) {
      state = state.copyWith(posts: prev);
    }
  }

  Future<void> likeComment(String postId, String commentId) async {
    final cs = state.commentsByPostId[postId];
    if (cs == null) return;
    final prev = cs.comments;
    final nextMap = Map<String, PostCommentsState>.from(state.commentsByPostId);
    nextMap[postId] = cs.copyWith(
      comments: cs.comments.map((c) {
        if (c.id != commentId) return c;
        final liked = !c.likedByMe;
        return c.copyWith(
          likedByMe: liked,
          amens: (c.amens + (liked ? 1 : -1)).clamp(0, 999999),
        );
      }).toList(),
    );
    state = state.copyWith(commentsByPostId: nextMap);
    try {
      final result = await _ref.read(feedApiProvider).likeComment(commentId);
      final updated = Map<String, PostCommentsState>.from(state.commentsByPostId);
      final current = updated[postId];
      if (current != null) {
        updated[postId] = current.copyWith(
          comments: current.comments.map((c) {
            if (c.id != commentId) return c;
            return c.copyWith(amens: result.likeCount, likedByMe: result.likedByMe);
          }).toList(),
        );
        state = state.copyWith(commentsByPostId: updated);
      }
    } catch (_) {
      nextMap[postId] = cs.copyWith(comments: prev);
      state = state.copyWith(commentsByPostId: nextMap);
    }
  }

  Future<void> toggleLike(String postId) async {
    // Optimistic UI
    final prev = state.posts;
    final updated = state.posts.map((post) {
      if (post.id == postId) {
        final newLiked = !post.isLikedByMe;
        return post.copyWith(
          likeCount: newLiked ? post.likeCount + 1 : post.likeCount - 1,
          isLikedByMe: newLiked,
        );
      }
      return post;
    }).toList();
    state = state.copyWith(posts: updated);

    try {
      final api = _ref.read(feedApiProvider);
      final serverPost = await api.likePost(postId);
      final newList = state.posts.map((p) => p.id == postId ? serverPost : p).toList();
      state = state.copyWith(posts: newList);
    } catch (_) {
      // revert on error
      state = state.copyWith(posts: prev);
    }
  }

  Future<void> joinPrayer(String postId) async {
    final prev = state.posts;
    final updated = state.posts.map((post) {
      if (post.id != postId) return post;
      final joining = !post.joinedPrayerByMe;
      return post.copyWith(
        joinedPrayerByMe: joining,
        prayerCount: (post.prayerCount + (joining ? 1 : -1)).clamp(0, 999999),
        isPrayerWall: post.isPrayerPost,
      );
    }).toList();
    state = state.copyWith(posts: updated);

    try {
      final api = _ref.read(feedApiProvider);
      final serverPost = await api.joinPrayer(postId);
      // Live count from server (replace matching post; keeps other local flags)
      final newList = state.posts.map((p) => p.id == postId ? serverPost : p).toList();
      state = state.copyWith(posts: newList);
      _refreshNotifications();
    } catch (_) {
      state = state.copyWith(posts: prev);
    }
  }

  Future<void> reportPost(String postId, {String reason = 'other'}) async {
    try {
      await _ref.read(feedApiProvider).reportPost(postId, reason: reason);
      // No UI state change needed; backend stores + event. Caller shows success snack.
    } catch (_) {
      // swallow; UI layer can fallback to demo message
    }
  }

  Future<void> refresh({String? type, String? search, String? feed, String? mode}) async {
    await loadInitial(
      type: type ?? _lastType,
      search: search ?? _lastSearch,
      feed: feed ?? _lastFeed,
      mode: mode ?? _lastMode,
    );
  }

  Future<void> loadMore({String? type, String? search, String? feed, String? mode}) async {
    if (!state.hasMore || state.isLoading) return;
    state = state.copyWith(isLoading: true);
    try {
      final api = _ref.read(feedApiProvider);
      final more = await api.listPosts(
        type: type ?? _lastType,
        search: search ?? _lastSearch,
        offset: state.offset,
        feed: feed ?? _lastFeed,
        mode: mode ?? _lastMode,
      );
      // Dedup in case of overlap (defensive for offset-based infinite)
      final existingIds = state.posts.map((p) => p.id).toSet();
      final newOnes = more.where((p) => !existingIds.contains(p.id)).toList();
      final combined = [...state.posts, ...newOnes];
      state = state.copyWith(
        posts: combined,
        isLoading: false,
        offset: state.offset + newOnes.length,
        hasMore: more.length >= 50,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, hasMore: false);
    }
  }

  Future<List<Post>> loadMyPosts() async {
    try {
      final api = _ref.read(feedApiProvider);
      return await api.getMyPosts();
    } catch (_) {
      // fallback: use current session user id or displayName (username preferred)
      final current = _ref.read(appSessionProvider).user;
      if (current == null) return [];
      return state.posts.where((p) => p.authorId == current.id || p.authorName == current.displayName).toList();
    }
  }
}

final feedControllerProvider = StateNotifierProvider<FeedController, FeedState>((ref) {
  return FeedController(ref);
});