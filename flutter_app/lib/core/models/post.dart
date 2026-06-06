class Post {
  Post({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.content,
    required this.createdAt,
    this.likeCount = 0,
    this.isLikedByMe = false,
    this.myReaction,
    this.reactionCounts,
    this.postType = 'text',
    this.prayerCount = 0,
    this.imageUrl,
    this.visibility = 'public',
    this.authorAvatarUrl,
    // Demo / mock fields to match the detailed FaithLink feed HTML mockup (used for rich UI in Feed tab)
    this.badge,
    this.isLive = false,
    this.watchingCount,
    this.scriptureRef,
    this.mediaUrls,
    this.extraMediaCount,
    this.previewComments,
    this.isPrayerWall = false,
    this.prayingCount,
    this.joinedPrayerByMe = false,
    this.groupId,
    this.groupName,
    this.commentCount = 0,
    this.authorGender,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String content;
  final DateTime createdAt;
  final int likeCount;
  final bool isLikedByMe;
  final String? myReaction; // amen | praying | like | love | thankful | careful
  final Map<String, int>? reactionCounts;
  final String postType; // 'text' | 'scripture' | 'prayer_request' | 'testimony'
  final int prayerCount;
  final String? imageUrl;
  final String visibility; // 'public' | 'friends' | 'private'
  final String? authorAvatarUrl;

  // Additional for matching the provided fellowship feed HTML mock (badges, live, scripture details, grids, prayer wall, comment previews)
  final String? badge; // 'Leader', 'Pastor', 'PRO', 'Church', 'Prayer Request'
  final bool isLive;
  final int? watchingCount;
  final String? scriptureRef; // e.g. "Psalm 23:1–3 · NIV"
  final List<String>? mediaUrls; // for multi image grid
  final int? extraMediaCount;
  final List<Map<String, dynamic>>? previewComments; // [{ 'name': , 'text': , 'amens': , 'time': , 'aviInit': }]
  final bool isPrayerWall;
  final int? prayingCount;
  final bool joinedPrayerByMe;
  final String? groupId;
  final String? groupName;
  final int commentCount;
  final String? authorGender; // male | female

  Post copyWith({
    int? likeCount,
    bool? isLikedByMe,
    String? myReaction,
    Map<String, int>? reactionCounts,
    int? prayerCount,
    String? imageUrl,
    String? visibility,
    String? authorAvatarUrl,
    String? badge,
    bool? isLive,
    int? watchingCount,
    String? scriptureRef,
    List<String>? mediaUrls,
    int? extraMediaCount,
    List<Map<String, dynamic>>? previewComments,
    bool? isPrayerWall,
    int? prayingCount,
    bool? joinedPrayerByMe,
    String? groupId,
    String? groupName,
    int? commentCount,
    String? authorGender,
  }) {
    return Post(
      id: id,
      authorId: authorId,
      authorName: authorName,
      content: content,
      createdAt: createdAt,
      likeCount: likeCount ?? this.likeCount,
      isLikedByMe: isLikedByMe ?? this.isLikedByMe,
      myReaction: myReaction ?? this.myReaction,
      reactionCounts: reactionCounts ?? this.reactionCounts,
      postType: postType,
      prayerCount: prayerCount ?? this.prayerCount,
      imageUrl: imageUrl ?? this.imageUrl,
      visibility: visibility ?? this.visibility,
      authorAvatarUrl: authorAvatarUrl ?? this.authorAvatarUrl,
      badge: badge ?? this.badge,
      isLive: isLive ?? this.isLive,
      watchingCount: watchingCount ?? this.watchingCount,
      scriptureRef: scriptureRef ?? this.scriptureRef,
      mediaUrls: mediaUrls ?? this.mediaUrls,
      extraMediaCount: extraMediaCount ?? this.extraMediaCount,
      previewComments: previewComments ?? this.previewComments,
      isPrayerWall: isPrayerWall ?? this.isPrayerWall,
      prayingCount: prayingCount ?? this.prayingCount,
      joinedPrayerByMe: joinedPrayerByMe ?? this.joinedPrayerByMe,
      groupId: groupId ?? this.groupId,
      groupName: groupName ?? this.groupName,
      commentCount: commentCount ?? this.commentCount,
      authorGender: authorGender ?? this.authorGender,
    );
  }

  bool get isPrayerPost => isPrayerWall || postType == 'prayer_request';
}