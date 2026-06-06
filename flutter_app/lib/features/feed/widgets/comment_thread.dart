import "package:flutter/material.dart";

import "../../../core/models/feed_comment.dart";
import "../faithlink_palette.dart";
import "feed_rich_text.dart";

/// Hierarchical comment thread with indented replies.
class CommentThreadList extends StatefulWidget {
  const CommentThreadList({
    super.key,
    required this.comments,
    this.onReply,
    this.onLike,
    this.onMentionTap,
    this.onVerseTap,
    this.maxPreviewRoots = 2,
    this.showAll = false,
  });

  final List<FeedComment> comments;
  final void Function(FeedComment comment)? onReply;
  final void Function(FeedComment comment)? onLike;
  final void Function(String mention)? onMentionTap;
  final void Function(String verseRef)? onVerseTap;
  final int maxPreviewRoots;
  final bool showAll;

  @override
  State<CommentThreadList> createState() => _CommentThreadListState();
}

class _CommentThreadListState extends State<CommentThreadList> {
  final Set<String> _expandedReplies = {};

  @override
  Widget build(BuildContext context) {
    if (widget.comments.isEmpty) return const SizedBox.shrink();

    final tree = buildCommentTree(widget.comments);
    final visible = widget.showAll ? tree : tree.take(widget.maxPreviewRoots).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final node in visible) _CommentNodeTile(
          node: node,
          depth: 0,
          expandedReplies: _expandedReplies,
          onToggleReplies: (id) => setState(() {
            if (_expandedReplies.contains(id)) {
              _expandedReplies.remove(id);
            } else {
              _expandedReplies.add(id);
            }
          }),
          onReply: widget.onReply,
          onLike: widget.onLike,
          onMentionTap: widget.onMentionTap,
          onVerseTap: widget.onVerseTap,
        ),
      ],
    );
  }
}

class _CommentNodeTile extends StatelessWidget {
  const _CommentNodeTile({
    required this.node,
    required this.depth,
    required this.expandedReplies,
    required this.onToggleReplies,
    this.onReply,
    this.onLike,
    this.onMentionTap,
    this.onVerseTap,
  });

  final CommentNode node;
  final int depth;
  final Set<String> expandedReplies;
  final void Function(String commentId) onToggleReplies;
  final void Function(FeedComment comment)? onReply;
  final void Function(FeedComment comment)? onLike;
  final void Function(String mention)? onMentionTap;
  final void Function(String verseRef)? onVerseTap;

  @override
  Widget build(BuildContext context) {
    final c = node.comment;
    final hasReplies = node.replies.isNotEmpty;
    final showReplies = expandedReplies.contains(c.id) || depth > 0;
    final hiddenReplyCount = node.replies.length;

    return Padding(
      padding: EdgeInsets.only(left: depth * 20.0, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CommentBubble(
            comment: c,
            onReply: onReply,
            onLike: onLike,
            onMentionTap: onMentionTap,
            onVerseTap: onVerseTap,
          ),
          if (hasReplies && depth == 0 && !showReplies)
            GestureDetector(
              onTap: () => onToggleReplies(c.id),
              child: Padding(
                padding: const EdgeInsets.only(left: 36, top: 2, bottom: 4),
                child: Text(
                  'View $hiddenReplyCount ${hiddenReplyCount == 1 ? 'reply' : 'replies'}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: FaithlinkPalette.greenLight,
                  ),
                ),
              ),
            ),
          if (hasReplies && (depth > 0 || showReplies))
            ...node.replies.map(
              (r) => _CommentNodeTile(
                node: r,
                depth: depth + 1,
                expandedReplies: expandedReplies,
                onToggleReplies: onToggleReplies,
                onReply: onReply,
                onLike: onLike,
                onMentionTap: onMentionTap,
                onVerseTap: onVerseTap,
              ),
            ),
        ],
      ),
    );
  }
}

class _CommentBubble extends StatefulWidget {
  const _CommentBubble({
    required this.comment,
    this.onReply,
    this.onLike,
    this.onMentionTap,
    this.onVerseTap,
  });

  final FeedComment comment;
  final void Function(FeedComment comment)? onReply;
  final void Function(FeedComment comment)? onLike;
  final void Function(String mention)? onMentionTap;
  final void Function(String verseRef)? onVerseTap;

  @override
  State<_CommentBubble> createState() => _CommentBubbleState();
}

class _CommentBubbleState extends State<_CommentBubble> with SingleTickerProviderStateMixin {
  late AnimationController _highlightCtrl;
  late Animation<Color?> _colorAnim;

  @override
  void initState() {
    super.initState();
    _highlightCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
    _colorAnim = ColorTween(
      begin: FaithlinkPalette.greenPale.withValues(alpha: 0.9),
      end: FaithlinkPalette.bg,
    ).animate(CurvedAnimation(parent: _highlightCtrl, curve: Curves.easeOut));
    if (widget.comment.isHighlighted) {
      _highlightCtrl.forward();
    }
  }

  @override
  void didUpdateWidget(_CommentBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.comment.isHighlighted && !oldWidget.comment.isHighlighted) {
      _highlightCtrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _highlightCtrl.dispose();
    super.dispose();
  }

  String _formatTime(DateTime t) {
    final d = DateTime.now().difference(t);
    if (widget.comment.isPending) return 'Sending…';
    if (d.inMinutes < 1) return 'Just now';
    if (d.inHours < 1) return '${d.inMinutes}m';
    if (d.inDays < 1) return '${d.inHours}h';
    return '${d.inDays}d';
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.comment;
    final initial = c.authorName.isNotEmpty ? c.authorName[0].toUpperCase() : '?';

    return AnimatedBuilder(
      animation: _colorAnim,
      builder: (context, child) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 15,
              backgroundColor: FaithlinkPalette.greenLight,
              child: Text(initial, style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                decoration: BoxDecoration(
                  color: c.isPending ? FaithlinkPalette.bg : (_colorAnim.value ?? FaithlinkPalette.bg),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: c.isHighlighted ? FaithlinkPalette.greenBorder : FaithlinkPalette.border.withValues(alpha: 0.6),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.authorName,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: FaithlinkPalette.text),
                          ),
                        ),
                        if (c.isPending)
                          const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(strokeWidth: 1.5, color: FaithlinkPalette.greenLight),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    FeedRichText(
                      text: c.content,
                      style: TextStyle(fontSize: 13, height: 1.4, color: FaithlinkPalette.text.withValues(alpha: c.isPending ? 0.6 : 1)),
                      onMentionTap: widget.onMentionTap,
                      onVerseTap: widget.onVerseTap,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (widget.onLike != null && !c.isPending)
                          GestureDetector(
                            onTap: () => widget.onLike!(c),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.volunteer_activism,
                                  size: 14,
                                  color: c.likedByMe ? FaithlinkPalette.greenLight : FaithlinkPalette.text3,
                                ),
                                if (c.amens > 0) ...[
                                  const SizedBox(width: 3),
                                  Text(
                                    '${c.amens}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: c.likedByMe ? FaithlinkPalette.greenLight : FaithlinkPalette.text3,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        if (widget.onLike != null && !c.isPending) const SizedBox(width: 10),
                        if (widget.onReply != null && !c.isPending)
                          GestureDetector(
                            onTap: () => widget.onReply!(c),
                            child: const Text('Reply', style: TextStyle(fontSize: 11, color: FaithlinkPalette.text3, fontWeight: FontWeight.w500)),
                          ),
                        const Spacer(),
                        Text(_formatTime(c.createdAt), style: const TextStyle(fontSize: 11, color: FaithlinkPalette.text3)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
