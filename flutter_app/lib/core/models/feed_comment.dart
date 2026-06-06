/// Feed comment with threading, pending, and highlight states.
class FeedComment {
  FeedComment({
    required this.id,
    required this.postId,
    required this.authorId,
    required this.authorName,
    required this.content,
    required this.createdAt,
    this.parentId,
    this.isPending = false,
    this.isHighlighted = false,
    this.amens = 0,
    this.likedByMe = false,
  });

  final String id;
  final String postId;
  final String authorId;
  final String authorName;
  final String content;
  final DateTime createdAt;
  final String? parentId;
  final bool isPending;
  final bool isHighlighted;
  final int amens;
  final bool likedByMe;

  FeedComment copyWith({
    String? id,
    bool? isPending,
    bool? isHighlighted,
    int? amens,
    bool? likedByMe,
  }) {
    return FeedComment(
      id: id ?? this.id,
      postId: postId,
      authorId: authorId,
      authorName: authorName,
      content: content,
      createdAt: createdAt,
      parentId: parentId,
      isPending: isPending ?? this.isPending,
      isHighlighted: isHighlighted ?? this.isHighlighted,
      amens: amens ?? this.amens,
      likedByMe: likedByMe ?? this.likedByMe,
    );
  }

  static FeedComment fromJson(Map<String, dynamic> j) {
    return FeedComment(
      id: j['id'] as String,
      postId: j['postId'] as String,
      authorId: j['authorId'] as String,
      authorName: j['authorName'] as String,
      content: j['content'] as String,
      createdAt: DateTime.parse(j['createdAt'] as String),
      parentId: j['parentId'] as String?,
      amens: (j['likeCount'] as num?)?.toInt() ?? 0,
      likedByMe: j['likedByMe'] as bool? ?? false,
    );
  }

  static FeedComment fromPreview(Map<String, dynamic> c, String postId) {
    return FeedComment(
      id: 'preview-${c['name']}-${c['text']}',
      postId: postId,
      authorId: 'seed',
      authorName: c['name'] as String? ?? 'Member',
      content: c['text'] as String? ?? '',
      createdAt: DateTime.now().subtract(const Duration(hours: 1)),
      amens: (c['amens'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Builds a tree of top-level comments with nested replies.
class CommentNode {
  CommentNode({required this.comment, this.replies = const []});

  final FeedComment comment;
  final List<CommentNode> replies;
}

List<CommentNode> buildCommentTree(List<FeedComment> flat) {
  final childrenMap = <String, List<FeedComment>>{};
  final roots = <FeedComment>[];

  for (final c in flat) {
    if (c.parentId == null || !flat.any((x) => x.id == c.parentId)) {
      roots.add(c);
    } else {
      childrenMap.putIfAbsent(c.parentId!, () => []).add(c);
    }
  }

  CommentNode build(FeedComment c) {
    final kids = childrenMap[c.id] ?? [];
    return CommentNode(comment: c, replies: kids.map(build).toList());
  }

  return roots.map(build).toList();
}
