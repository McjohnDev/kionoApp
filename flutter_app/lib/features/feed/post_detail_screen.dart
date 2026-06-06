import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:share_plus/share_plus.dart";

import "../../core/models/feed_comment.dart";
import "../../core/models/post.dart";
import "../../core/network/feed_api.dart";
import "../../core/network/social_api.dart";
import "../../core/state/app_session.dart";
import "../messages/start_chat.dart";
import "faithlink_palette.dart";
import "feed_controller.dart";
import "widgets/comment_thread.dart";
import "widgets/koino_post_card.dart";

class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.postId});

  final String postId;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  Post? _post;
  List<FeedComment> _comments = [];
  bool _loading = true;
  bool _loadError = false;
  bool _loadingMoreComments = false;
  bool _hasMoreComments = false;
  int _commentOffset = 0;
  int _commentTotal = 0;
  bool _commentOpen = false;
  bool _submitting = false;
  bool _isFollowingAuthor = false;
  FeedComment? _replyingTo;
  final _commentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = false;
      _commentOffset = 0;
    });
    try {
      final api = ref.read(feedApiProvider);
      final post = await api.getPost(widget.postId);
      final page = await api.listComments(widget.postId, offset: 0, limit: 20);
      var following = false;
      final selfId = ref.read(appSessionProvider).user?.id;
      if (selfId != null && post.authorId != selfId) {
        try {
          following = await ref.read(socialApiProvider).isFollowing(post.authorId);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _post = post;
        _comments = page.comments.map((c) => c.toFeedComment()).toList();
        _commentOffset = page.comments.length;
        _hasMoreComments = page.hasMore;
        _commentTotal = page.total;
        _isFollowingAuthor = following;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = true;
      });
    }
  }

  Future<void> _loadMoreComments() async {
    if (_loadingMoreComments || !_hasMoreComments) return;
    setState(() => _loadingMoreComments = true);
    try {
      final page = await ref.read(feedApiProvider).listComments(
        widget.postId,
        offset: _commentOffset,
        limit: 20,
      );
      if (!mounted) return;
      setState(() {
        _comments = [
          ..._comments,
          ...page.comments.map((c) => c.toFeedComment()),
        ];
        _commentOffset += page.comments.length;
        _hasMoreComments = page.hasMore;
        _commentTotal = page.total;
        _loadingMoreComments = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMoreComments = false);
    }
  }

  Future<void> _react(String reactionType) async {
    if (_post == null) return;
    try {
      final updated = await ref.read(feedApiProvider).reactPost(_post!.id, reactionType: reactionType);
      setState(() => _post = updated);
      ref.read(feedControllerProvider.notifier).refresh();
    } catch (_) {}
  }

  Future<void> _likeComment(FeedComment comment) async {
    if (comment.id.startsWith('pending-') || comment.id.startsWith('preview-')) return;
    final idx = _comments.indexWhere((c) => c.id == comment.id);
    if (idx < 0) return;
    final was = comment.likedByMe;
    setState(() {
      _comments[idx] = comment.copyWith(
        likedByMe: !was,
        amens: (comment.amens + (was ? -1 : 1)).clamp(0, 999999),
      );
    });
    try {
      final result = await ref.read(feedApiProvider).likeComment(comment.id);
      if (!mounted) return;
      setState(() {
        _comments[idx] = _comments[idx].copyWith(
          amens: result.likeCount,
          likedByMe: result.likedByMe,
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _comments[idx] = comment);
    }
  }

  Future<void> _joinPrayer() async {
    if (_post == null) return;
    try {
      final updated = await ref.read(feedApiProvider).joinPrayer(_post!.id);
      setState(() => _post = updated);
    } catch (_) {}
  }

  Future<void> _submitComment(String text) async {
    if (_post == null || text.trim().isEmpty || _submitting) return;
    final trimmed = text.trim();
    final session = ref.read(appSessionProvider).user;
    final pendingId = 'pending-${DateTime.now().millisecondsSinceEpoch}';
    final pending = FeedComment(
      id: pendingId,
      postId: _post!.id,
      authorId: session?.id ?? 'me',
      authorName: session?.displayName ?? 'You',
      content: trimmed,
      createdAt: DateTime.now(),
      parentId: _replyingTo?.id,
      isPending: true,
    );

    setState(() {
      _submitting = true;
      _comments = [..._comments, pending];
      _commentController.clear();
      _replyingTo = null;
      _commentOpen = false;
      _commentTotal += 1;
    });

    try {
      final parentId = pending.parentId;
      final server = await ref.read(feedApiProvider).addComment(
        _post!.id,
        trimmed,
        parentId: parentId != null && !parentId.startsWith('pending-') ? parentId : null,
      );
      final confirmed = server.toFeedComment().copyWith(isHighlighted: true);
      setState(() {
        _comments = _comments.map((c) => c.id == pendingId ? confirmed : c).toList();
        _submitting = false;
        _post = _post!.copyWith(commentCount: _post!.commentCount + 1);
      });
      Future.delayed(const Duration(seconds: 2), () {
        if (!mounted) return;
        setState(() {
          _comments = _comments.map((c) => c.copyWith(isHighlighted: false)).toList();
        });
      });
    } catch (_) {
      setState(() {
        _comments = _comments.where((c) => c.id != pendingId).toList();
        _submitting = false;
        _commentTotal -= 1;
      });
    }
  }

  Future<void> _toggleFollow() async {
    if (_post == null) return;
    final api = ref.read(socialApiProvider);
    final was = _isFollowingAuthor;
    setState(() => _isFollowingAuthor = !was);
    try {
      if (was) {
        await api.unfollowUser(_post!.authorId);
      } else {
        await api.followUser(_post!.authorId);
      }
    } catch (_) {
      setState(() => _isFollowingAuthor = was);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: FaithlinkPalette.greenLight)),
      );
    }
    if (_loadError || _post == null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Post")),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("Couldn't load this post", textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(onPressed: _load, child: const Text("Retry")),
              ],
            ),
          ),
        ),
      );
    }

    final post = _post!;
    final selfId = ref.read(appSessionProvider).user?.id;
    final totalComments = _commentTotal > 0 ? _commentTotal : post.commentCount;

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        title: const Text("Post"),
        leading: BackButton(onPressed: () => context.pop()),
        backgroundColor: Colors.white,
        foregroundColor: FaithlinkPalette.text,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          KoinoPostCard(
            post: post,
            comments: _comments,
            totalCommentCount: totalComments,
            userInitial: ref.read(appSessionProvider).user?.displayName.isNotEmpty == true
                ? ref.read(appSessionProvider).user!.displayName[0].toUpperCase()
                : 'Y',
            onLike: () => _react('amen'),
            onPray: () => _react('praying'),
            onReact: _react,
            onJoinPrayer: _joinPrayer,
            onComment: () => setState(() => _commentOpen = !_commentOpen),
            onShare: () async {
              final deepLink = 'koino://post/${post.id}';
              final shareText = post.content.isNotEmpty
                  ? '${post.content}\n\n$deepLink'
                  : 'Check out this post on KoinoApp: $deepLink';
              try {
                await Share.share(shareText, subject: 'KoinoApp • ${post.authorName}');
              } catch (_) {}
            },
            onAuthorTap: () => context.push('/user/${post.authorId}'),
            isFollowingAuthor: _isFollowingAuthor,
            onFollowAuthor: post.authorId != selfId ? _toggleFollow : null,
            onMessageAuthor: post.authorId != selfId
                ? () => startDirectChat(context, ref, participantUserId: post.authorId, displayName: post.authorName)
                : null,
            showCommentInput: _commentOpen,
            isSubmittingComment: _submitting,
            commentController: _commentController,
            replyingTo: _replyingTo,
            onClearReply: () => setState(() => _replyingTo = null),
            onSubmitComment: _submitComment,
            onReply: (c) {
              setState(() {
                _commentOpen = true;
                _replyingTo = c;
              });
              final name = c.authorName.trim();
              if (name.isNotEmpty && !_commentController.text.startsWith('@$name')) {
                _commentController.text = '@$name ';
              }
            },
            showViewAllCommentsLink: false,
          ),
          if (_comments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: CommentThreadList(
                comments: _comments,
                showAll: true,
                onLike: _likeComment,
                onReply: (c) {
                  setState(() {
                    _commentOpen = true;
                    _replyingTo = c;
                  });
                },
              ),
            ),
          if (_hasMoreComments)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Center(
                child: _loadingMoreComments
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2, color: FaithlinkPalette.greenLight),
                      )
                    : TextButton(
                        onPressed: _loadMoreComments,
                        child: Text('Load more comments (${_comments.length} of $totalComments)'),
                      ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }
}
