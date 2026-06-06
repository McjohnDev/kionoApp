import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/fellowship/fellowship_terminology.dart';
import '../../../core/models/feed_comment.dart';
import '../../../core/models/post.dart';
import '../faithlink_palette.dart';
import 'comment_thread.dart';
import 'feed_rich_text.dart';
import 'post_image.dart';
import 'reaction_picker_sheet.dart';

/// Facebook-style post card: full-width white block on gray feed, edge-to-edge media.
class KoinoPostCard extends StatelessWidget {
  const KoinoPostCard({
    super.key,
    required this.post,
    required this.totalCommentCount,
    required this.onLike,
    required this.onComment,
    required this.onShare,
    this.onReact,
    this.onPray,
    this.onJoinPrayer,
    this.showCommentInput = false,
    this.isSubmittingComment = false,
    this.commentController,
    this.replyingTo,
    this.onSubmitComment,
    this.onClearReply,
    this.onReport,
    this.onMessageAuthor,
    this.onAuthorTap,
    this.onFollowAuthor,
    this.isFollowingAuthor = false,
    this.userInitial = 'Y',
    this.onReply,
    this.onCommentLike,
    this.onMentionTap,
    this.onVerseTap,
    this.comments = const [],
    this.showViewAllCommentsLink = true,
  });

  final Post post;
  final List<FeedComment> comments;
  final int totalCommentCount;
  final VoidCallback onLike;
  final void Function(String reactionType)? onReact;
  final VoidCallback? onPray;
  final VoidCallback onComment;
  final VoidCallback onShare;
  final VoidCallback? onJoinPrayer;
  final bool showCommentInput;
  final bool isSubmittingComment;
  final TextEditingController? commentController;
  final FeedComment? replyingTo;
  final void Function(String text)? onSubmitComment;
  final void Function(FeedComment comment)? onReply;
  final void Function(FeedComment comment)? onCommentLike;
  final void Function(String mention)? onMentionTap;
  final void Function(String verseRef)? onVerseTap;
  final VoidCallback? onClearReply;
  final void Function(String reason)? onReport;
  final VoidCallback? onMessageAuthor;
  final VoidCallback? onAuthorTap;
  final VoidCallback? onFollowAuthor;
  final bool isFollowingAuthor;
  final String userInitial;
  final bool showViewAllCommentsLink;

  static const _fbTextSecondary = Color(0xFF65676B);
  static const _fbDivider = Color(0xFFCED0D4);

  @override
  Widget build(BuildContext context) {
    final timeAgo = _formatTime(post.createdAt);
    final isScripture = post.postType == 'scripture' || post.scriptureRef != null;
    final mediaUrl = post.imageUrl;
    final hasGrid = (post.mediaUrls != null && post.mediaUrls!.isNotEmpty);
    final amenCount = (post.reactionCounts?['amen'] ?? 0) + (post.reactionCounts?['like'] ?? 0);
    final displayAmen = amenCount > 0 ? amenCount : post.likeCount;
    final prayingCount = post.reactionCounts?['praying'] ?? post.prayingCount ?? 0;
    final isPrayerPost = post.isPrayerPost;
    final prayerJoinCount = isPrayerPost ? post.prayerCount : 0;
    final amenActive = post.myReaction == 'amen' || post.myReaction == 'like' || post.isLikedByMe;
    final prayActive = post.myReaction == 'praying';
    final joinPrayerActive = post.joinedPrayerByMe;
    final loveCount = post.reactionCounts?['love'] ?? 0;
    final thankfulCount = post.reactionCounts?['thankful'] ?? 0;
    final carefulCount = post.reactionCounts?['careful'] ?? 0;
    final extraReactionTotal = loveCount + thankfulCount + carefulCount;

    Future<void> openReactionPicker() async {
      if (onReact == null) return;
      final picked = await showReactionPicker(context, current: post.myReaction);
      if (picked != null) onReact!(picked);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // --- Header (Facebook layout) ---
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: onAuthorTap,
                  child: CircleAvatar(
                    radius: 20,
                    backgroundColor: FaithlinkPalette.greenPale,
                    backgroundImage: avatarImageProvider(post.authorAvatarUrl),
                    child: post.authorAvatarUrl == null
                        ? Text(
                            post.authorName.isNotEmpty ? post.authorName[0].toUpperCase() : '?',
                            style: const TextStyle(color: FaithlinkPalette.green, fontWeight: FontWeight.w700),
                          )
                        : null,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: onAuthorTap,
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              post.authorName,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Colors.black,
                                height: 1.2,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (post.groupName != null && post.groupName!.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            _RoleBadge(label: post.groupName!),
                          ] else if (post.badge != null && post.badge!.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            _RoleBadge(label: post.badge!),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(timeAgo, style: const TextStyle(fontSize: 13, color: _fbTextSecondary)),
                          const Text(' · ', style: TextStyle(fontSize: 13, color: _fbTextSecondary)),
                          Icon(
                            post.visibility == 'public' ? Icons.public : Icons.people_outline,
                            size: 12,
                            color: _fbTextSecondary,
                          ),
                        ],
                      ),
                    ],
                  ),
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_horiz, color: _fbTextSecondary),
                  onSelected: (v) {
                    if (v == 'message') onMessageAuthor?.call();
                    if (v == 'follow') onFollowAuthor?.call();
                    if (v == 'report') onReport?.call('other');
                  },
                  itemBuilder: (_) => [
                    if (onFollowAuthor != null)
                      PopupMenuItem(
                        value: 'follow',
                        child: Text(
                          isFollowingAuthor
                              ? FellowshipTerminology.unfollowLabel(post.authorGender)
                              : FellowshipTerminology.followActionLabel(
                                  isFollowing: false,
                                  targetGender: post.authorGender,
                                ),
                        ),
                      ),
                    if (onMessageAuthor != null) const PopupMenuItem(value: 'message', child: Text('Message')),
                    const PopupMenuItem(value: 'report', child: Text('Report post')),
                  ],
                ),
              ],
            ),
          ),

          // --- Body text ---
          if (post.content.isNotEmpty && !isScripture)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: FeedRichText(
                text: post.content,
                style: const TextStyle(fontSize: 15, height: 1.35, color: Colors.black87),
                onMentionTap: onMentionTap,
                onVerseTap: onVerseTap,
              ),
            ),

          // --- Scripture quote block (Koino mock style) ---
          if (isScripture)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: _ScriptureQuote(post: post),
            ),

          // --- Full-bleed image (Facebook: no side padding) ---
          if (mediaUrl != null && !hasGrid)
            FeedPostImage(url: mediaUrl),

          if (hasGrid) _ImageGrid(post: post, primaryUrl: mediaUrl),

          // --- Reaction summary (Amen · Pray · comments) ---
          if (displayAmen > 0 || totalCommentCount > 0 || prayingCount > 0 || prayerJoinCount > 0 || extraReactionTotal > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
              child: Row(
                children: [
                  if (isPrayerPost && prayerJoinCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: FaithlinkPalette.greenPale,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.bolt, size: 14, color: FaithlinkPalette.greenLight),
                          const SizedBox(width: 4),
                          Text(
                            '$prayerJoinCount ${prayerJoinCount == 1 ? 'Prayer' : 'Prayers'}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: FaithlinkPalette.green),
                          ),
                        ],
                      ),
                    ),
                  const Spacer(),
                  if (displayAmen > 0) ...[
                    Icon(
                      Icons.volunteer_activism,
                      size: 16,
                      color: amenActive ? FaithlinkPalette.greenLight : _fbTextSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text('$displayAmen', style: const TextStyle(fontSize: 13, color: _fbTextSecondary)),
                    const SizedBox(width: 10),
                  ],
                  if (!isPrayerPost && prayingCount > 0) ...[
                    const Icon(Icons.local_fire_department_outlined, size: 16, color: FaithlinkPalette.gold),
                    const SizedBox(width: 4),
                    Text('$prayingCount', style: const TextStyle(fontSize: 13, color: _fbTextSecondary)),
                    const SizedBox(width: 10),
                  ],
                  if (extraReactionTotal > 0) ...[
                    const Icon(Icons.add_reaction_outlined, size: 16, color: _fbTextSecondary),
                    const SizedBox(width: 4),
                    Text('$extraReactionTotal', style: const TextStyle(fontSize: 13, color: _fbTextSecondary)),
                    const SizedBox(width: 10),
                  ],
                  if (totalCommentCount > 0)
                    GestureDetector(
                      onTap: () => context.push('/post/${post.id}'),
                      child: Text(
                        '$totalCommentCount ${totalCommentCount == 1 ? 'comment' : 'comments'}',
                        style: const TextStyle(fontSize: 13, color: _fbTextSecondary),
                      ),
                    ),
                ],
              ),
            ),

          const Divider(height: 1, thickness: 0.5, color: _fbDivider),

          // --- Action bar: Amen / Join in Prayer · Pray · Comment · Share ---
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                if (isPrayerPost) ...[
                  Expanded(
                    flex: 2,
                    child: _FbAction(
                      icon: Icons.volunteer_activism_outlined,
                      activeIcon: Icons.volunteer_activism,
                      label: joinPrayerActive ? 'Praying with you' : 'Join in Prayer',
                      active: joinPrayerActive,
                      activeColor: FaithlinkPalette.greenLight,
                      onTap: onJoinPrayer ?? () {},
                    ),
                  ),
                  _FbAction(
                    icon: Icons.wb_twilight_outlined,
                    activeIcon: Icons.wb_twilight,
                    label: 'Pray',
                    active: prayActive,
                    activeColor: FaithlinkPalette.gold,
                    onTap: onPray ?? () {},
                  ),
                ] else ...[
                  _FbAction(
                    icon: Icons.volunteer_activism_outlined,
                    activeIcon: Icons.volunteer_activism,
                    label: 'Amen',
                    active: amenActive,
                    activeColor: FaithlinkPalette.greenLight,
                    onTap: onLike,
                    onLongPress: onReact != null ? openReactionPicker : null,
                  ),
                  _FbAction(
                    icon: Icons.wb_twilight_outlined,
                    activeIcon: Icons.wb_twilight,
                    label: 'Pray',
                    active: prayActive,
                    activeColor: FaithlinkPalette.gold,
                    onTap: onPray ?? () {},
                  ),
                ],
                if (onReact != null)
                  IconButton(
                    icon: const Icon(Icons.add_reaction_outlined, size: 20, color: _fbTextSecondary),
                    onPressed: openReactionPicker,
                    visualDensity: VisualDensity.compact,
                    tooltip: 'More reactions',
                  ),
                _FbAction(icon: Icons.chat_bubble_outline, label: 'Comment', onTap: onComment),
                _FbAction(icon: Icons.share_outlined, label: 'Share', onTap: onShare),
              ],
            ),
          ),

          // --- View comments link ---
          if (showViewAllCommentsLink && totalCommentCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: GestureDetector(
                onTap: () => context.push('/post/${post.id}'),
                child: Text(
                  'View all $totalCommentCount comments',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _fbTextSecondary),
                ),
              ),
            ),

          // --- Inline comment composer (when Comment tapped) ---
          if (showCommentInput && commentController != null)
            _InlineComposer(
              controller: commentController!,
              userInitial: userInitial,
              replyingTo: replyingTo,
              isSubmitting: isSubmittingComment,
              onClearReply: onClearReply,
              onSubmit: onSubmitComment,
            ),

          if (showCommentInput && comments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: CommentThreadList(
                comments: comments.take(5).toList(),
                onLike: onCommentLike,
                onReply: onReply,
                onMentionTap: onMentionTap,
                onVerseTap: onVerseTap,
              ),
            ),
        ],
      ),
    );
  }

  static String _formatTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${diff.inDays}d';
  }
}

class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: FaithlinkPalette.greenPale,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: FaithlinkPalette.green)),
    );
  }
}

class _ScriptureQuote extends StatelessWidget {
  const _ScriptureQuote({required this.post});
  final Post post;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: FaithlinkPalette.greenPale.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          const Icon(Icons.format_quote, size: 32, color: FaithlinkPalette.greenLight),
          const SizedBox(height: 8),
          Text(
            post.content,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              fontStyle: FontStyle.italic,
              height: 1.5,
              color: FaithlinkPalette.greenDark,
            ),
          ),
          if (post.scriptureRef != null) ...[
            const SizedBox(height: 10),
            Text(
              post.scriptureRef!.toUpperCase(),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: FaithlinkPalette.greenLight, letterSpacing: 0.5),
            ),
          ],
        ],
      ),
    );
  }
}

class _ImageGrid extends StatelessWidget {
  const _ImageGrid({required this.post, this.primaryUrl});
  final Post post;
  final String? primaryUrl;

  @override
  Widget build(BuildContext context) {
    final urls = post.mediaUrls ?? [];
    if (urls.isEmpty && primaryUrl != null) {
      return FeedPostImage(url: primaryUrl!);
    }
    if (urls.length == 1) return FeedPostImage(url: urls[0]);
    return SizedBox(
      height: 200,
      child: Row(
        children: [
          Expanded(child: FeedPostImage(url: urls[0], aspectRatio: 1, maxHeight: 200)),
          const SizedBox(width: 2),
          Expanded(
            child: urls.length > 1
                ? FeedPostImage(url: urls[1], aspectRatio: 1, maxHeight: 200)
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _FbAction extends StatelessWidget {
  const _FbAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.onLongPress,
    this.activeIcon,
    this.active = false,
    this.activeColor = FaithlinkPalette.greenLight,
  });

  final IconData icon;
  final IconData? activeIcon;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool active;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    final color = active ? activeColor : KoinoPostCard._fbTextSecondary;
    final showIcon = active && activeIcon != null ? activeIcon! : icon;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(showIcon, size: 20, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineComposer extends StatelessWidget {
  const _InlineComposer({
    required this.controller,
    required this.userInitial,
    this.replyingTo,
    this.isSubmitting = false,
    this.onClearReply,
    this.onSubmit,
  });

  final TextEditingController controller;
  final FeedComment? replyingTo;
  final bool isSubmitting;
  final String userInitial;
  final VoidCallback? onClearReply;
  final void Function(String text)? onSubmit;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF0F2F5),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (replyingTo != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Text('Replying to ${replyingTo!.authorName}', style: const TextStyle(fontSize: 12, color: FaithlinkPalette.greenLight)),
                  const Spacer(),
                  GestureDetector(onTap: onClearReply, child: const Icon(Icons.close, size: 16)),
                ],
              ),
            ),
          const FeedComposerHints(),
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: FaithlinkPalette.greenLight,
                child: Text(userInitial, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: !isSubmitting,
                  decoration: InputDecoration(
                    hintText: 'Write a comment…',
                    filled: true,
                    fillColor: Colors.white,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                  ),
                  onSubmitted: (t) {
                    if (t.trim().isNotEmpty) onSubmit?.call(t.trim());
                  },
                ),
              ),
              IconButton(
                icon: isSubmitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send, color: FaithlinkPalette.greenLight, size: 20),
                onPressed: isSubmitting
                    ? null
                    : () {
                        final t = controller.text.trim();
                        if (t.isNotEmpty) onSubmit?.call(t);
                      },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
